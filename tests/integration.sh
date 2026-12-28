#!/usr/bin/env bash
# End-to-end integration checks for the Motrix Blood port.
# Requires: blood (0.0.24), clang/lld, python3, curl.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BLOOD_DIR="$ROOT/blood"
DIST="${DIST:-$ROOT/build}"
HTTP_PORT="${HTTP_PORT:-18290}"
RPC_PORT="${RPC_PORT:-18291}"
API_PORT="${API_PORT:-18292}"
COOKIE_PORT="${COOKIE_PORT:-18293}"
FTP_PORT="${FTP_PORT:-18294}"
DAEMON_PORT="${DAEMON_PORT:-18295}"

if [ "${SKIP_BUILD:-0}" != "1" ]; then
  mkdir -p "$DIST"
  (cd "$BLOOD_DIR" && \
    blood build aria2.cli.main -o "$DIST/aria2c" && \
    blood build motrix.cli.main -o "$DIST/motrix" && \
    blood build motrix.cli.bt.main -o "$DIST/motrix-bt" && \
    blood build motrix.cli.bt_seed.main -o "$DIST/motrix-bt-seed")
fi

TMP="$(mktemp -d)"
kill_stale() {
  python3 - "$DIST" <<'KPY' 2>/dev/null || true
import os, signal, subprocess, sys
prefix = sys.argv[1]
out = subprocess.run(["ps", "-eo", "pid,args"], capture_output=True, text=True).stdout
for line in out.splitlines():
    parts = line.strip().split(None, 1)
    if len(parts) != 2:
        continue
    pid, args = parts
    if args.startswith(prefix) and ("aria2c" in args or "motrix-bt" in args):
        try:
            os.kill(int(pid), signal.SIGKILL)
        except Exception:
            pass
KPY
}
cleanup() {
  set +e
  for pid in "${SEED_PID:-}" "${ARIA_PID:-}" "${HTTP_PID:-}" "${API_PID:-}" "${COOKIE_PID:-}" "${FTP_PID:-}"; do
    if [ -n "$pid" ]; then kill "$pid" 2>/dev/null; fi
  done
  kill_stale
  rm -rf "$TMP"
}
trap cleanup EXIT

kill_stale

export MOTRIX_HOME="$TMP/home"
mkdir -p "$TMP/www" "$TMP/dl" "$TMP/rpc" "$TMP/seed" "$TMP/btout"
head -c 1048576 /dev/urandom > "$TMP/www/data.bin"
sha_src=$(sha256sum "$TMP/www/data.bin" | awk '{print $1}')

(cd "$TMP/www" && exec python3 -m http.server "$HTTP_PORT" >/dev/null 2>&1) &
HTTP_PID=$!
sleep 0.5
URL="http://127.0.0.1:$HTTP_PORT/data.bin"

wait_task_status() {
  local name="$1"
  for _ in $(seq 1 80); do
    "$DIST/motrix" list --json > "$TMP/list.json"
    st=$(python3 - "$TMP/list.json" "$name" <<'PY'
import json,sys
data=json.load(open(sys.argv[1]))
for t in data:
    if t["name"] == sys.argv[2]:
        print(t["status"]); sys.exit(0)
print("missing")
PY
)
    if [ "$st" = "completed" ] || [ "$st" = "error" ]; then echo "$st"; return 0; fi
    sleep 0.4
  done
  echo "timeout"
}

echo "[1] CLI HTTP download via the Blood aria2c engine"
"$DIST/motrix" add "$URL" --dir "$TMP/dl" >/dev/null
st=$(wait_task_status "data.bin")
[ "$st" = "completed" ] || { echo "download failed: $st"; exit 1; }
sha_dl=$(sha256sum "$TMP/dl/data.bin" | awk '{print $1}')
[ "$sha_src" = "$sha_dl" ] || { echo "checksum mismatch"; exit 1; }
engine=$(ps -eo args | grep '/aria2c ' | grep -v grep | head -1 || true)
echo "  ok (engine: $(echo "$engine" | awk '{print $1}'))"

echo "[2] CLI task actions (pause / resume / remove)"
"$DIST/motrix" add "$URL" --dir "$TMP/dl2" --pause >/dev/null
id=$("$DIST/motrix" list --json | python3 -c 'import sys,json; d=json.load(sys.stdin); print([t["id"] for t in d if t["status"]=="paused"][0])')
"$DIST/motrix" resume "$id" >/dev/null
"$DIST/motrix" remove "$id" >/dev/null
"$DIST/motrix" list --json | python3 -c 'import sys,json; d=json.load(sys.stdin); assert not any(t["id"]=="'"$id"'" for t in d)'
echo "  ok"

echo "[3] aria2 JSON-RPC protocol conformance"
"$DIST/aria2c" --enable-rpc --rpc-listen-port="$RPC_PORT" --rpc-secret=secret --quiet >"$TMP/aria2.log" 2>&1 &
ARIA_PID=$!
sleep 0.8
rpc() {
  local method="$1"
  local params="${2:-}"
  if [ -z "$params" ]; then
    curl -s -X POST "http://127.0.0.1:$RPC_PORT/jsonrpc" -H 'content-type: application/json' \
      -d "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"$method\",\"params\":[\"token:secret\"]}"
  else
    curl -s -X POST "http://127.0.0.1:$RPC_PORT/jsonrpc" -H 'content-type: application/json' \
      -d "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"$method\",\"params\":[\"token:secret\", $params]}"
  fi
}
rpc "system.listMethods" "" | grep -q '"aria2.getUris"' || { echo "listMethods missing getUris"; exit 1; }
gid=$(rpc "aria2.addUri" "[\"$URL\"], {\"dir\":\"$TMP/rpc\"}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"])')
for _ in $(seq 1 80); do
  st=$(rpc "aria2.tellStatus" "\"$gid\"" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"]["status"])')
  [ "$st" = "complete" ] && break
  sleep 0.3
done
[ "$st" = "complete" ] || { echo "rpc download failed: $st"; exit 1; }
rpc "aria2.getFiles" "\"$gid\"" | grep -q 'completedLength' || { echo "getFiles failed"; exit 1; }
rpc "aria2.getUris" "\"$gid\"" | grep -q 'used' || { echo "getUris failed"; exit 1; }
rpc "aria2.getServers" "\"$gid\"" | grep -q 'currentUri' || { echo "getServers failed"; exit 1; }
rpc "aria2.getPeers" "\"$gid\"" | grep -q '\[\]' || { echo "getPeers failed"; exit 1; }
rpc "aria2.getOption" "\"$gid\"" | grep -q 'dir' || { echo "getOption failed"; exit 1; }
rpc "aria2.getGlobalOption" "" | grep -q 'max-concurrent-downloads' || { echo "getGlobalOption failed"; exit 1; }
rpc "aria2.getGlobalStat" "" | grep -q 'numActive' || { echo "getGlobalStat failed"; exit 1; }
rpc "aria2.getVersion" "" | grep -q '1.37.0' || { echo "getVersion failed"; exit 1; }
rpc "aria2.getSessionInfo" "" | grep -q 'sessionId' || { echo "getSessionInfo failed"; exit 1; }
rpc "aria2.saveSession" "" | grep -q 'OK' || { echo "saveSession failed"; exit 1; }
rpc "aria2.changeGlobalOption" "[{\"max-overall-download-limit\":\"0\"}]" | grep -q 'OK' || { echo "changeGlobalOption failed"; exit 1; }
rpc "system.multicall" "[{\"methodName\":\"aria2.getVersion\",\"params\":[]}]" | grep -q '1.37.0' || { echo "multicall failed"; exit 1; }

gid2=$(rpc "aria2.addUri" "[\"$URL\"], {\"dir\":\"$TMP/rpc2\", \"checksum\":\"sha-256=0000000000000000000000000000000000000000000000000000000000000000\"}" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"])')
for _ in $(seq 1 80); do
  st2=$(rpc "aria2.tellStatus" "\"$gid2\"" | python3 -c 'import sys,json; d=json.load(sys.stdin)["result"]; print(d["status"]+":"+d.get("errorCode","0"))')
  case "$st2" in error:32) break;; esac
  sleep 0.3
done
[ "$st2" = "error:32" ] || { echo "checksum verification failed: $st2"; exit 1; }
echo "  ok"

echo "[4] torrent creator (btorrent)"
mkdir -p "$TMP/src/sub"
echo hello > "$TMP/src/a.txt"
echo world > "$TMP/src/sub/b.txt"
"$DIST/motrix" torrent-create "$TMP/src" --output "$TMP/src.torrent" --announce udp://tracker.example:80/announce >/dev/null
python3 - "$TMP/src.torrent" <<'PY'
import sys
data=open(sys.argv[1],'rb').read()
assert data.startswith(b'd') and b'4:info' in data and b'8:announce' in data and b'4:name' in data
print('  torrent bytes:', len(data))
PY

echo "[5] BitTorrent transfer (btorrent seeder -> motrix-bt worker)"
"$DIST/motrix-bt-seed" "$TMP/www/data.bin" "$TMP/seed" "$TMP/seed.torrent" > "$TMP/seed.log" 2>&1 &
SEED_PID=$!
for _ in $(seq 1 60); do grep -q '^PORT ' "$TMP/seed.log" 2>/dev/null && break; sleep 0.25; done
btport=$(grep '^PORT ' "$TMP/seed.log" | awk '{print $2}')
[ -n "$btport" ] || { echo "seeder did not start"; cat "$TMP/seed.log"; exit 1; }
MOTRIX_BT_PEERS="127.0.0.1:$btport" "$DIST/motrix" add --torrent "$TMP/seed.torrent" --dir "$TMP/btout" >/dev/null
bt_status=""
for _ in $(seq 1 100); do
  "$DIST/motrix" list --json > "$TMP/btlist.json"
  bt_status=$(python3 -c 'import json; d=json.load(open("'"$TMP/btlist.json"'")); print([t["status"] for t in d if t["kind"]=="bt"][0] if any(t["kind"]=="bt" for t in d) else "missing")')
  [ "$bt_status" = "completed" ] && break
  [ "$bt_status" = "error" ] && break
  sleep 0.4
done
if [ "$bt_status" != "completed" ]; then
  echo "bt transfer failed: $bt_status"
  tail -5 "$TMP/home/logs"/bt-*.log 2>/dev/null || true
  exit 1
fi
sha_bt=$(sha256sum "$TMP/btout/data.bin" | awk '{print $1}')
[ "$sha_src" = "$sha_bt" ] || { echo "bt checksum mismatch"; exit 1; }
echo "  ok"

echo "[7] aria2 cookies + conditional-get"
cat > "$TMP/cookie_server.py" <<'PYS'
import http.server, sys

class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass
    def do_HEAD(self):
        self.route(True)
    def do_GET(self):
        self.route(False)
    def route(self, head):
        if self.path.startswith("/cookie.bin"):
            if "session=ok" not in self.headers.get("Cookie", ""):
                self.send_response(401)
                self.end_headers()
                return
            body = b"cookie-ok"
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Content-Disposition", 'attachment; filename="cookie.bin"')
            self.end_headers()
            if not head:
                self.wfile.write(body)
        elif self.path.startswith("/cond.bin"):
            body = b"conditional-body"
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Last-Modified", "Wed, 21 Oct 2025 07:28:00 GMT")
            self.send_header("Content-Disposition", 'attachment; filename="cond.bin"')
            self.end_headers()
            if not head:
                self.wfile.write(body)
        else:
            self.send_response(404)
            self.end_headers()

http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Handler).serve_forever()
PYS
python3 "$TMP/cookie_server.py" "$COOKIE_PORT" >/dev/null 2>&1 &
COOKIE_PID=$!
sleep 0.5
printf '127.0.0.1\tFALSE\t/\tFALSE\t0\tsession\tok\n' > "$TMP/cookies.txt"
"$DIST/aria2c" --dir "$TMP/cookie-dl" --load-cookies "$TMP/cookies.txt" "http://127.0.0.1:$COOKIE_PORT/cookie.bin" >/dev/null
[ -f "$TMP/cookie-dl/cookie.bin" ] || { echo "cookie download failed"; exit 1; }
"$DIST/aria2c" --dir "$TMP/cond" --conditional-get "http://127.0.0.1:$COOKIE_PORT/cond.bin" >/dev/null
[ -f "$TMP/cond/cond.bin" ] || { echo "conditional-get download failed"; exit 1; }
[ -f "$TMP/cond/cond.bin.lastmod" ] || { echo "conditional-get marker missing"; exit 1; }
"$DIST/aria2c" --dir "$TMP/cond" --conditional-get "http://127.0.0.1:$COOKIE_PORT/cond.bin" >/dev/null || { echo "conditional-get second run failed"; exit 1; }
kill "$COOKIE_PID" 2>/dev/null || true
echo "  ok"

echo "[8] FTP download via the Blood aria2c engine"
cat > "$TMP/ftp_server.py" <<'FPS'
import os, socket, sys, threading

ROOT = sys.argv[1]
PORT = int(sys.argv[2])

def handle(conn):
    conn.sendall(b"220 test ftp\r\n")
    data_listener = None
    f = conn.makefile("rb")
    def send(s):
        conn.sendall(s.encode() + b"\r\n")
    while True:
        line = f.readline()
        if not line:
            break
        parts = line.decode(errors="replace").strip().split()
        if not parts:
            continue
        cmd = parts[0].upper()
        if cmd == "USER":
            send("331 Password required")
        elif cmd == "PASS":
            send("230 Logged in")
        elif cmd in ("TYPE", "MODE"):
            send("200 OK")
        elif cmd == "SYST":
            send("215 UNIX Type: L8")
        elif cmd == "EPSV":
            data_listener = socket.socket()
            data_listener.bind(("127.0.0.1", 0))
            data_listener.listen(1)
            p = data_listener.getsockname()[1]
            send("229 Entering Extended Passive Mode (|||%d|)" % p)
        elif cmd == "PASV":
            data_listener = socket.socket()
            data_listener.bind(("127.0.0.1", 0))
            data_listener.listen(1)
            p = data_listener.getsockname()[1]
            send("227 Entering Passive Mode (127,0,0,1,%d,%d)" % (p >> 8, p & 255))
        elif cmd == "SIZE":
            path = os.path.join(ROOT, parts[1].lstrip("/"))
            try:
                send("213 %d" % os.path.getsize(path))
            except Exception:
                send("550 not found")
        elif cmd == "RETR":
            path = os.path.join(ROOT, parts[1].lstrip("/"))
            try:
                data = open(path, "rb").read()
            except Exception:
                send("550 not found")
                continue
            send("150 Opening data connection")
            dconn, _ = data_listener.accept()
            dconn.sendall(data)
            dconn.close()
            data_listener.close()
            data_listener = None
            send("226 Transfer complete")
        elif cmd == "QUIT":
            send("221 Bye")
            break
        else:
            send("200 OK")
    conn.close()

srv = socket.socket()
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(("127.0.0.1", PORT))
srv.listen(5)
while True:
    c, _ = srv.accept()
    threading.Thread(target=handle, args=(c,), daemon=True).start()
FPS
python3 "$TMP/ftp_server.py" "$TMP/www" "$FTP_PORT" >/dev/null 2>&1 &
FTP_PID=$!
sleep 0.5
cp "$TMP/www/data.bin" "$TMP/www/ftp.bin"
"$DIST/motrix" add "ftp://127.0.0.1:$FTP_PORT/ftp.bin" --dir "$TMP/ftp-dl" >/dev/null
st=$(wait_task_status "ftp.bin")
[ "$st" = "completed" ] || { echo "ftp download failed: $st"; exit 1; }
sha_ftp=$(sha256sum "$TMP/ftp-dl/ftp.bin" | awk '{print $1}')
[ "$sha_src" = "$sha_ftp" ] || { echo "ftp checksum mismatch"; exit 1; }
kill "$FTP_PID" 2>/dev/null || true
echo "  ok"

echo "[9] aria2 XML-RPC"
xml1=$(curl -s -X POST "http://127.0.0.1:$RPC_PORT/rpc" -H 'content-type: text/xml' --data-binary '<?xml version="1.0"?><methodCall><methodName>aria2.getVersion</methodName><params><param><value><string>token:secret</string></value></param></params></methodCall>')
echo "$xml1" | grep -q '1.37.0' || { echo "xmlrpc getVersion failed: $xml1"; exit 1; }
xml2=$(curl -s -X POST "http://127.0.0.1:$RPC_PORT/rpc" -H 'content-type: text/xml' --data-binary '<?xml version="1.0"?><methodCall><methodName>aria2.addUri</methodName><params><param><value><string>token:secret</string></value></param><param><value><array><data><value><string>http://127.0.0.1:18290/data.bin</string></value></data></array></value></param><param><value><struct><member><name>dir</name><value><string>/tmp/xmlrpc-dl</string></value></member></struct></value></param></params></methodCall>')
echo "$xml2" | grep -q '<string>' || { echo "xmlrpc addUri failed: $xml2"; exit 1; }
echo "  ok"

echo "[10] aria2 Metalink (RPC + metalink: URI)"
ML_XML='<?xml version="1.0" encoding="utf-8"?><metalink xmlns="urn:ietf:params:xml:ns:metalink"><file name="mlfile.bin"><size>1048576</size><url priority="1">http://127.0.0.1:18290/data.bin</url></file></metalink>'
ML_B64=$(printf '%s' "$ML_XML" | base64 -w0)
gids=$(rpc "aria2.addMetalink" "\"$ML_B64\", {\"dir\":\"$TMP/metalink\"}")
gidm=$(echo "$gids" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"][0])')
for _ in $(seq 1 80); do
  stm=$(rpc "aria2.tellStatus" "\"$gidm\"" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"]["status"])')
  [ "$stm" = "complete" ] && break
  sleep 0.3
done
[ "$stm" = "complete" ] || { echo "metalink download failed: $stm"; exit 1; }
[ -f "$TMP/metalink/mlfile.bin" ] || { echo "metalink output missing"; exit 1; }
sha_ml=$(sha256sum "$TMP/metalink/mlfile.bin" | awk '{print $1}')
[ "$sha_src" = "$sha_ml" ] || { echo "metalink checksum mismatch"; exit 1; }
cp "$TMP/www/data.bin" "$TMP/www/m2.bin"
cat > "$TMP/www/ml.xml" <<'MLX'
<?xml version="1.0" encoding="utf-8"?>
<metalink xmlns="urn:ietf:params:xml:ns:metalink">
  <file name="m2.bin">
    <size>1048576</size>
    <url priority="1">http://127.0.0.1:18290/m2.bin</url>
  </file>
</metalink>
MLX
"$DIST/motrix" add "metalink:http://127.0.0.1:18290/ml.xml" --dir "$TMP/metalink-dl" >/dev/null
stm2=$(wait_task_status "m2.bin")
[ "$stm2" = "completed" ] || { echo "motrix metalink: URI failed: $stm2"; exit 1; }
[ -f "$TMP/metalink-dl/m2.bin" ] || { echo "motrix metalink output missing"; exit 1; }
echo "  ok"

echo "[11] Plugins: env, permissions, logs, test hook"
mkdir -p "$TMP/plug"
cat > "$TMP/plug/plugin.json" <<'PJ'
{"id":"hook-env","name":"Hook Env","version":"1.0.0","description":"log env","command":"echo hook:$MY_VAR:$MOTRIX_EVENT:$(basename $HOME)","onAdded":true,"onCompleted":true,"onError":false,"enabled":true,"permissions":["shell"],"env":["MY_VAR=hello"],"timeoutSec":5,"sandbox":true}
PJ
"$DIST/motrix" settings set plugins.allowShell true >/dev/null
"$DIST/motrix" plugins install "$TMP/plug/plugin.json" >/dev/null
cp "$TMP/www/data.bin" "$TMP/www/hook.bin"
"$DIST/motrix" add "http://127.0.0.1:18290/hook.bin" --dir "$TMP/hook-dl" >/dev/null
sleep 1
log=$("$DIST/motrix" plugins logs hook-env)
echo "$log" | grep -q 'hook:hello:added:hook-env' || { echo "plugin hook log missing: $log"; exit 1; }
"$DIST/motrix" plugins test >/dev/null
sleep 0.5
"$DIST/motrix" plugins logs hook-env | grep -q 'hook:hello:test:hook-env' || { echo "plugin test hook missing"; exit 1; }
echo "  ok"

echo "[12] aria2 daemon + lowest-speed-limit"
"$DIST/aria2c" --daemon --enable-rpc --rpc-listen-port="$DAEMON_PORT" --rpc-secret=secret --quiet
sleep 0.9
dv=$(curl -s -X POST "http://127.0.0.1:$DAEMON_PORT/jsonrpc" -H 'content-type: application/json' -d '{"jsonrpc":"2.0","id":1,"method":"aria2.getVersion","params":["token:secret"]}')
echo "$dv" | grep -q '1.37.0' || { echo "daemon did not start: $dv"; exit 1; }
curl -s -X POST "http://127.0.0.1:$DAEMON_PORT/jsonrpc" -H 'content-type: application/json' -d '{"jsonrpc":"2.0","id":1,"method":"aria2.shutdown","params":["token:secret"]}' >/dev/null
resp3=$(rpc "aria2.addUri" "[\"$URL\"], {\"dir\":\"$TMP/slow\", \"max-download-limit\":\"1M\", \"lowest-speed-limit\":\"2M\"}")
gid3=$(echo "$resp3" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"])')
st3=""
for _ in $(seq 1 80); do
  st3=$(rpc "aria2.tellStatus" "\"$gid3\"" | python3 -c 'import sys,json; d=json.load(sys.stdin)["result"]; print(d["status"]+":"+str(d.get("errorCode","0")))')
  case "$st3" in error:5) break;; esac
  sleep 0.3
done
[ "$st3" = "error:5" ] || { echo "lowest-speed-limit failed: $st3"; exit 1; }
echo "  ok"

echo "[13] HLS and DASH muxing"
mkdir -p "$TMP/www/hls" "$TMP/www/dash"
printf 'AAAs0' > "$TMP/www/hls/s0.ts"
printf 'BBBs1' > "$TMP/www/hls/s1.ts"
printf 'CCCs2' > "$TMP/www/hls/s2.ts"
cat > "$TMP/www/hls/media.m3u8" <<'M3U'
#EXTM3U
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
s0.ts
#EXTINF:4.0,
s1.ts
#EXTINF:4.0,
s2.ts
#EXT-X-ENDLIST
M3U
cat > "$TMP/www/hls/master.m3u8" <<'M3U'
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=128000
media.m3u8
M3U
"$DIST/motrix" media mux "http://127.0.0.1:18290/hls/master.m3u8" --output "$TMP/hls-out.bin" >/dev/null
[ "$(cat "$TMP/hls-out.bin")" = "AAAs0BBBs1CCCs2" ] || { echo "hls output mismatch"; exit 1; }
printf 'INIT' > "$TMP/www/dash/init.mp4"
printf 'D0' > "$TMP/www/dash/d0.m4s"
printf 'D1' > "$TMP/www/dash/d1.m4s"
cat > "$TMP/www/dash/manifest.mpd" <<'MPD'
<?xml version="1.0"?>
<MPD xmlns="urn:mpeg:dash:schema:mpd:2011" type="static" mediaPresentationDuration="PT12S">
  <Period>
    <AdaptationSet mimeType="video/mp4">
      <Representation id="1" bandwidth="100000">
        <SegmentList>
          <Initialization sourceURL="init.mp4"/>
          <SegmentURL media="d0.m4s"/>
          <SegmentURL media="d1.m4s"/>
        </SegmentList>
      </Representation>
    </AdaptationSet>
  </Period>
</MPD>
MPD
"$DIST/motrix" media mux "http://127.0.0.1:18290/dash/manifest.mpd" --output "$TMP/dash-out.bin" >/dev/null
[ "$(cat "$TMP/dash-out.bin")" = "INITD0D1" ] || { echo "dash output mismatch"; exit 1; }
echo "  ok"

echo "[14] aria2 WebSocket /ws RPC"
WS_RPC_PORT="${WS_RPC_PORT:-18296}"
WS_PORT="${WS_PORT:-18297}"
"$DIST/aria2c" --enable-rpc --rpc-listen-port="$WS_RPC_PORT" --ws-listen-port="$WS_PORT" --rpc-secret=secret --quiet >"$TMP/ws-aria.log" 2>&1 &
WS_PID=$!
sleep 0.8
python3 - "$WS_PORT" <<'WSPY'
import base64, json, os, socket, struct, sys
port = int(sys.argv[1])
s = socket.create_connection(("127.0.0.1", port), timeout=5)
key = base64.b64encode(os.urandom(16)).decode()
req = ("GET /ws HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nUpgrade: websocket\r\n"
       "Connection: Upgrade\r\nSec-WebSocket-Key: %s\r\nSec-WebSocket-Version: 13\r\n\r\n") % (port, key)
s.sendall(req.encode())
head = b""
while b"\r\n\r\n" not in head:
    chunk = s.recv(4096)
    if not chunk:
        raise SystemExit("ws handshake failed")
    head += chunk
if b"101" not in head.split(b"\r\n")[0]:
    raise SystemExit("ws handshake not 101: %r" % head[:80])
payload = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "aria2.getVersion", "params": ["token:secret"]}).encode()
mask = os.urandom(4)
frame = bytes([0x81, 0x80 | len(payload)]) + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
s.sendall(frame)
hdr = s.recv(2)
ln = hdr[1] & 0x7f
if ln == 126:
    ln = struct.unpack(">H", s.recv(2))[0]
body = b""
while len(body) < ln:
    body += s.recv(4096)
if b"1.37.0" not in body:
    raise SystemExit("ws response unexpected: %r" % body[:80])
print("  ws ok")
WSPY
kill "$WS_PID" 2>/dev/null || true
echo "  ok"

echo "[6] HTTP API"
"$DIST/motrix" serve --port "$API_PORT" >"$TMP/serve.log" 2>&1 &
API_PID=$!
sleep 1.2
for path in /api/health /api/stats /api/tasks /api/settings /api/plugins /api/desktop /api/i18n/en; do
  code=$(curl -s -o "$TMP/api.out" -w '%{http_code}' "http://127.0.0.1:$API_PORT$path")
  [ "$code" = "200" ] || { echo "GET $path -> $code"; exit 1; }
done
curl -s "http://127.0.0.1:$API_PORT/api/health" | grep -q '"ok":true' || { echo "health failed"; exit 1; }
kill "$API_PID" 2>/dev/null || true
unset API_PID

echo "integration ok"
