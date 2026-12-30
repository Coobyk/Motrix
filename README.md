# Blotrix — Blood rewrite

[![CI](https://github.com/Coobyk/blotrix/actions/workflows/ci.yml/badge.svg)](https://github.com/Coobyk/blotrix/actions/workflows/ci.yml)

A rewrite of [Motrix](https://github.com/agalwood/Motrix) (v2.7.2, MIT) in
[Blood](https://blood-lang.org). Motrix is a full-featured download manager
for HTTP, FTP, BitTorrent and magnet links; this port replaces Electron, React
and Node with a single Blood workspace. Downloads use our own Blood
[aria2 rewrite](https://github.com/Coobyk/aria2-blood) (vendored under
`blood/packages/aria2`, built as `aria2c` and driven over JSON-RPC exactly as
upstream does), and BitTorrent uses
[nexxeln/btorrent](https://github.com/nexxeln/btorrent) (vendored under
`blood/packages/btorrent`) via the `blotrix-bt` worker.

- **Forked from:** `agalwood/Motrix` @ `c96ed0e` (v2.7.2). The original tree
  and history stay on `main` / the `upstream` remote; this branch is the port.
  The original README is preserved as [README.upstream.md](README.upstream.md).
- **Spec package:** [spec/](spec/README.md) (overview, features, data formats,
  interfaces, flows, edge cases, parity plan, assets).
- **Parity report:** [PARITY.md](PARITY.md).
- **Port workspace:** [blood/](blood/README.md).

## What is implemented

- **aria2 engine life-cycle** — writes the launch configuration from settings,
  starts `aria2c` (system binary) with the generated RPC secret, waits for RPC
  readiness, applies settings live (`changeGlobalOption`), saves the session,
  stops/restarts gracefully.
- **Tasks** — add HTTP/HTTPS/FTP/magnet URLs and `.torrent` files; list, detail,
  files, pause, resume, remove (optionally deleting files), retry, pause-all,
  resume-all, clear completed; live progress, sizes, speeds, ETA, statuses
  (`queued`, `downloading`, `seeding`, `paused`, `completed`, `error`), seed
  counts, connections, info hash.
- **Queue and limits** — `maxConcurrentDownloads`, connections per server
  (clamped to 16 for stock aria2), split count, timeouts, retries, file
  allocation, global + per-task upload/download limits, seeding ratio/time,
  DHT/peer settings, listen/DHT ports.
- **Persistence** — `settings.json` (atomic writes), SQLite task/store
  (`blotrix.db`, WAL), aria2 session file; restart continues downloads.
- **Settings** — the full core setting set (General, Downloads, BitTorrent,
  Network/Advanced) with validation, masking of secrets and a
  `restartRequired` flag; editable from CLI, native UI and API.
- **Tracker list** — sync from the upstream tracker sources
  (`ngosang/trackerslist`, `XIU2/TrackersListCollection`), add/remove, applied
  to aria2.
- **Notifications** — in-app completion/error records (list, unread count,
  mark read).
- **CLI** (`blotrix`) — `add`, `list`, `show`, `pause`, `resume`, `remove`,
  `retry`, `pause-all`, `resume-all`, `clear`, `watch`, `settings`,
  `engine`, `trackers`, `serve`, `status`, `version`.
- **Native desktop UI** (`blotrix-ui`, [BloodUI](https://github.com/Mail-0/BloodUI))
  — a native GPUI-style window with Dashboard, Downloads, Trackers,
  Notifications and Settings views; add-download dialog; task actions
  (pause/resume/retry/remove); tracker add/remove/sync; settings editing;
  engine status; light/dark themes; sidebar navigation; scrollable task list.
- **Headless server** (`blotrix serve`) — the same core over HTTP API + JSON-RPC
  for server/NAS use (no browser UI).
- **FTP downloads** — `ftp://` URLs (anonymous or `user:pass@host`, passive
  mode with `EPSV` and `PASV` fallback, `REST` resume) are handled by the
  Blood aria2 engine. `ftps://` downloads run through `curl` and `sftp://` through
  OpenSSH `sftp` (`BatchMode`, `accept-new` host keys) when those tools are on PATH.
- **aria2 CLI parity** — `--daemon` (background process), `--lowest-speed-limit`
  (error 5), `--max-download-result` pruning, checksum, cookies, conditional-get
  and on-download hooks.
- **XML-RPC** — the Blood aria2 engine also serves aria2's XML-RPC protocol at
  `POST /rpc` (method calls, simple values, arrays, structs, faults).
- **WebSocket RPC** — `--ws-listen-port=PORT` starts a minimal RFC 6455 JSON-RPC
  endpoint (`ws://host:PORT/ws`) alongside the HTTP server (same dispatch, token
  auth, ping/pong, close).
- **Metalink** — `aria2.addMetalink` (base64 metalink over RPC) and `metalink:`
  source URIs parse Metalink 4 files and queue an aria2 task per file with its
  mirror URLs.
- **Checksum verification and download hooks** — the Blood aria2 engine verifies
  `--checksum=sha-256=…`/`sha-1=…` and runs `--on-download-start`,
  `--on-download-complete` and `--on-download-error` shells with aria2's
  `$1/$2/$3` arguments. The engine also supports `--conditional-get`
  (skips a download when the `<name>.lastmod` marker matches the server's
  `Last-Modified`) and `--load-cookies` / `--save-cookies` (Netscape cookie
  files). The JSON-RPC surface also includes `aria2.getUris`,
  `aria2.getServers`, `aria2.getPeers`, `aria2.changeUri`,
  `aria2.purgeDownloadResult` and explicit unsupported errors for
  `aria2.addTorrent`/`aria2.addMetalink`.
- **HTTP API** — `/api/health`, `/api/stats`, `/api/tasks` (list/create/detail/
  pause/resume/remove/retry, bulk), `/api/settings`, `/api/engine`,
  `/api/trackers`, `/api/notifications`, `/api/events` (snapshot).
- **JSON-RPC** — `POST /rpc` with the upstream channel names
  (`query:listTasks`, `query:getTask`, `query:getStats`,
  `query:getEngineStatus`, `query:getSettings`, `command:createTask`,
  `command:pauseTask`, `command:resumeTask`, `command:removeTask`,
  `command:pauseAllTasks`, `command:resumeAllTasks`, `command:clearCompleted`,
  `command:updateSettings`).
- **Token auth** — optional bearer token (`web.token`, `BLOTRIX_WEB_TOKEN`);
  non-loopback binds refuse to start without one. aria2 RPC binds loopback and
  always uses a generated secret.
- **Security / safety** — URL scheme allow-list (no `file://`), bounded input
  sizes, JSON escaping in API responses, generated aria2 RPC secret.
- **Torrent creator** — `nexxeln/btorrent` builds hybrid `.torrent` files for
  files and directories and parses torrent metadata
  (`blotrix torrent-create`, `POST /api/torrents/create`).
- **BitTorrent downloads** — a `blotrix-bt` worker runs `nexxeln/btorrent`
  sessions for `.torrent` and magnet tasks, writing live progress into the
  task store (the Blood aria2 engine is HTTP(S)-only).
- **GeoIP** — MaxMind MMDB reader, database download (`loyalsoldier`,
  `p3terx`, custom URL) and IP lookup (`blotrix geoip`, `GET /api/geoip`).
- **Media pipeline** — `yt-dlp`/`ffmpeg` detection, URL resolution and
  downloads (`blotrix media`, `POST /api/media/resolve`), plus **HLS/DASH
  muxing**: `blotrix media mux <m3u8|mpd> --output FILE` (or
  `POST /api/media/mux`) concatenates HLS segments (master playlist picks the
  highest bandwidth variant, `EXT-X-MAP`) and DASH `SegmentList`/`SegmentTemplate`
  segments into one output file. Encrypted HLS is refused.
- **Legacy import** — imports a v1 Motrix aria2 `download.session` profile
  (`blotrix legacy`, `POST /api/legacy/import`).
## What is not implemented (gaps)

These upstream features are **not** ported (see [PARITY.md](PARITY.md) for the
full table):

- **Browser web UI** — intentionally not ported; the native BloodUI desktop
  app is the UI.
- **OS tray icon / native menus** — Blood's `ui` package has no tray or menu
  API. The BloodUI window has a left icon rail (add, settings, about) and a
  Tasks panel grouped into Downloading / Waiting / Stopped with card-level
  actions instead; autostart, handler registration and URI parsing are
  implemented.
- **Plugin system** — not ported yet (upstream's QuickJS plugin sandbox and
  marketplace are deferred).
- **Native messaging / WebSocket extension protocol** — the bridge is an HTTP
  polling API; upstream media sniffing in the browser is not included.
- **Upstream's aria2 SQLite fork** (blotrixapp/aria2) — the port uses stock
  `aria2c`.
- **Windows/macOS installers** — packaging scripts exist under
  `packaging/macos` and `packaging/windows`, but they are untested and Linux
  is the verified platform.

## Build and run

Requirements: Blood 0.0.24 (pinned) and Clang 16+ (with lld). The engine
(`aria2c`) and torrent worker (`blotrix-bt`) are built from the vendored Blood
packages — no system `aria2c` is needed. Linux x86_64 is the verified platform.

```bash
cd blood
blood pkg lock            # once; packages are pinned in package.lock
blood check
blood test                # 44 tests (core + BloodUI + aria2)
blood build aria2.cli.main -o ./build/aria2c
blood build blotrix.cli.main -o ./build/blotrix
blood build blotrix.cli.bt.main -o ./build/blotrix-bt
blood build blotrix.ui.main -o ./build/blotrix-ui
./build/blotrix version
./build/blotrix-ui         # native desktop app (needs a display)
```

Or run the whole gate (fetch + check + test + build):

```bash
cd blood && ./scripts/check.sh
```

State lives in `$BLOTRIX_HOME` (default `$XDG_CONFIG_HOME/Blotrix`). Downloads go
to `app.defaultSaveDir` (default `~/Downloads`).

### Quick start

```bash
./build/blotrix engine start
./build/blotrix add https://example.com/file.iso
./build/blotrix list
./build/blotrix watch
./build/blotrix show <id>
./build/blotrix pause <id> && ./build/blotrix resume <id>
./build/blotrix serve --bind 127.0.0.1:8080   # HTTP API + engine
./build/blotrix-ui                            # native BloodUI desktop app
```

## CLI summary

```
blotrix add <url>... [--dir DIR] [--pause] [--json] [--referer URL]
                    [--header 'K: V'] [--torrent FILE]
blotrix list [--filter all|active|completed|error] [--search TEXT] [--json]
blotrix show <id> [--json]
blotrix pause <id> | resume <id> | remove <id> [--delete-files] | retry <id>
blotrix pause-all | resume-all | clear
blotrix watch [--json] [--stats] [--follow] [--interval SECONDS]
blotrix settings list | get <key> | set <key> <value>
blotrix engine status | start | stop | restart
blotrix trackers list | add <url> | remove <url> | update | reset
blotrix serve [--bind HOST:PORT] [--port N]
blotrix torrent-create <path> [--output FILE] [--announce URL]
blotrix legacy detect | import [--root DIR]
blotrix media tools | resolve <url> | download <url> [--dir DIR]
blotrix geoip status | update | lookup <ip>
blotrix nat status
blotrix update check | download [--output FILE]
blotrix pair code [--client NAME] | list | approve <code> | token <code> | show-token
blotrix i18n list | get <lang> <key> | json <lang>
blotrix desktop status | autostart on|off | register-handler | uris ...
blotrix status | version
```

## HTTP API

`GET /api/health`, `GET /api/stats`, `GET|POST /api/tasks`,
`GET /api/tasks/:id`, `POST /api/tasks/:id/{pause,resume,remove,retry}`,
`POST /api/tasks/pause-all`, `POST /api/tasks/resume-all`,
`DELETE /api/tasks/completed`, `GET|PATCH /api/settings`, `GET /api/engine`,
`POST /api/engine/restart`, `GET|POST /api/trackers`,
`GET /api/notifications`, `POST /api/notifications/read`,
`GET /api/events`, `POST /rpc`. `GET /` returns a JSON info message because
the UI is the native BloodUI app.

Additional endpoints: `/api/torrents/create`, `/api/legacy`,
`/api/legacy/import`, `/api/media`, `/api/media/resolve`, `/api/geoip`
(`?ip=`), `/api/geoip/update`, `/api/nat`, `/api/update`,
`/api/update/download`, `/api/pair/{start,approve,exchange,pending}`,
`/api/i18n/{lang}`, `/api/desktop`, `/api/desktop/autostart`,
and the extension bridge at `/api/bridge/{pair,sniff,detected,poll}`.

Errors are `{"error":{"code":"...","message":"..."}}` with the codes and
statuses listed in [spec/04-data-and-formats.md](spec/04-data-and-formats.md).

## Layout

```
blood/
  workspace.blood, package.lock
  packages/blotrix-core/     settings, paths, db, aria2, tasks, trackers, util + tests
  packages/blotrix-server/   HTTP API, JSON-RPC
  packages/blotrix-ui/       native BloodUI desktop app (`blotrix-ui`)
  packages/blotrix-cli/      the `blotrix` CLI + `blotrix-bt` worker
  packages/aria2/           vendored Coobyk/aria2-blood (GPL-2.0) → `aria2c`
  packages/btorrent/        vendored nexxeln/btorrent (MIT)
packaging/                  .desktop files, systemd unit, tar.gz/.deb builder
  scripts/check.sh
spec/                       port specification package
PARITY.md                   feature-by-feature port report
README.upstream.md          original Motrix README (v2.7.2)
```

## Integration tests

`tests/integration.sh` builds the binaries and exercises the port end to end
(HTTP fixture server, Blood `aria2c` JSON-RPC conformance, checksum rejection,
cookies + conditional-get, FTP download, torrent creation, a local btorrent
seeder → `blotrix-bt` transfer with SHA-256 check, and the HTTP API):

```bash
blood pkg fetch            # once, inside blood/
SKIP_BUILD=1 tests/integration.sh   # or omit SKIP_BUILD to build first
```

## Verification

Verified in a fresh Heaven sandbox (Ubuntu, aria2 1.37.0, Blood 0.0.24,
Clang 21):

- `blood pkg fetch` — 8 verified dependencies
- `blood check` — ok
- `blood test` — 44/44 passing (core, 9 headless BloodUI, aria2 rewrite)
- `tests/integration.sh` — all 8 groups pass (CLI, RPC protocol, checksum,
  cookies/conditional-get, FTP, torrent creator, BitTorrent transfer, HTTP API)
- `blood build blotrix.cli.main` — builds the `blotrix` binary
- `blood build blotrix.ui.main` — builds the `blotrix-ui` desktop binary
- Real E2E: local fixture server → `blotrix add` → download completes
  (2097152 bytes) with matching SHA-256; `blotrix serve` + `/api/health` +
  `/api/tasks` return JSON.

## License and attribution

MIT — see [LICENSE](LICENSE). Motrix is © 2018-present Dr_rOot and
contributors; this is a derivative work that keeps the original licence and
attribution. Third-party notices from upstream remain in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and
[THIRD_PARTY_LICENSES/](THIRD_PARTY_LICENSES). aria2 is an external dependency
(GPLv2+) and is not bundled.
