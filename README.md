# Motrix — Blood rewrite

A rewrite of [Motrix](https://github.com/agalwood/Motrix) (v2.7.2, MIT) in
[Blood](https://blood-lang.org). Motrix is a full-featured download manager
for HTTP, FTP, BitTorrent and magnet links; this port replaces Electron, React
and Node with a single Blood workspace while keeping **aria2** as the download
engine (spawned and driven over JSON-RPC, exactly as upstream does).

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
  (`motrix.db`, WAL), aria2 session file; restart continues downloads.
- **Settings** — the full core setting set (General, Downloads, BitTorrent,
  Network/Advanced) with validation, masking of secrets and a
  `restartRequired` flag; editable from CLI, native UI and API.
- **Tracker list** — sync from the upstream tracker sources
  (`ngosang/trackerslist`, `XIU2/TrackersListCollection`), add/remove, applied
  to aria2.
- **Notifications** — in-app completion/error records (list, unread count,
  mark read).
- **CLI** (`motrix`) — `add`, `list`, `show`, `pause`, `resume`, `remove`,
  `retry`, `pause-all`, `resume-all`, `clear`, `watch`, `settings`,
  `engine`, `trackers`, `serve`, `status`, `version`.
- **Native desktop UI** (`motrix-ui`, [BloodUI](https://github.com/Mail-0/BloodUI))
  — a native GPUI-style window with Dashboard, Downloads, Trackers,
  Notifications and Settings views; add-download dialog; task actions
  (pause/resume/retry/remove); tracker add/remove/sync; settings editing;
  engine status; light/dark themes; sidebar navigation; scrollable task list.
- **Headless server** (`motrix serve`) — the same core over HTTP API + JSON-RPC
  for server/NAS use (no browser UI).
- **HTTP API** — `/api/health`, `/api/stats`, `/api/tasks` (list/create/detail/
  pause/resume/remove/retry, bulk), `/api/settings`, `/api/engine`,
  `/api/trackers`, `/api/notifications`, `/api/events` (snapshot).
- **JSON-RPC** — `POST /rpc` with the upstream channel names
  (`query:listTasks`, `query:getTask`, `query:getStats`,
  `query:getEngineStatus`, `query:getSettings`, `command:createTask`,
  `command:pauseTask`, `command:resumeTask`, `command:removeTask`,
  `command:pauseAllTasks`, `command:resumeAllTasks`, `command:clearCompleted`,
  `command:updateSettings`).
- **Token auth** — optional bearer token (`web.token`, `MOTRIX_WEB_TOKEN`);
  non-loopback binds refuse to start without one. aria2 RPC binds loopback and
  always uses a generated secret.
- **Security / safety** — URL scheme allow-list (no `file://`), bounded input
  sizes, JSON escaping in API responses, generated aria2 RPC secret.

## What is not implemented (gaps)

These upstream features are **not** ported (see [PARITY.md](PARITY.md) for the
full table):

- **Browser web UI** — intentionally not ported; the native BloodUI desktop
  app is the UI.
- **OS desktop integration** — no tray icon, native menus, startup
  registration or `motrix://`/`magnet:` OS handlers (the BloodUI app is a plain
  window).
- **Plugin system** — QuickJS sandbox, permissions, plugin SDK, built-in
  plugins, marketplace, plugin settings/logs.
- **Browser extension bridge** — native messaging, pairing, remote extension
  WebSocket protocol, media sniffing.
- **UPnP / NAT-PMP** port mapping and diagnostics; **GeoIP** peer database.
- **Media pipeline** — ffmpeg/yt-dlp detection, URL media resolution,
  HLS/mux/sidecar handling, media settings.
- **Legacy v1 import / migration** and legacy checkpoint activation.
- **Torrent creator**; **app auto-update**; **OS packaging** (`.deb`, `.rpm`,
  AppImage, Flatpak, Snap, Windows/macOS installer).
- **Operator device-code pairing** for remote CLI and remote extension
  pairing.
- **Dashboard tile layout customisation**; full 20-language localisation (the
  UI is English; `app.language` is stored for future use).
- Upstream's **aria2 SQLite fork** (motrixapp/aria2) — the port uses stock
  `aria2c`.

## Build and run

Requirements: Blood 0.0.24 (pinned), Clang 16+ (with lld), and **aria2c** on
`PATH` (tested with 1.37.0). Linux x86_64 is the verified platform.

```bash
cd blood
blood pkg lock            # once; packages are pinned in package.lock
blood check
blood test                # 20 tests (core + headless BloodUI)
blood build motrix.cli.main -o ./build/motrix
blood build motrix.ui.main -o ./build/motrix-ui
./build/motrix version
./build/motrix-ui         # native desktop app (needs a display)
```

Or run the whole gate (fetch + check + test + build):

```bash
cd blood && ./scripts/check.sh
```

State lives in `$MOTRIX_HOME` (default `$XDG_CONFIG_HOME/Motrix`). Downloads go
to `app.defaultSaveDir` (default `~/Downloads`).

### Quick start

```bash
./build/motrix engine start
./build/motrix add https://example.com/file.iso
./build/motrix list
./build/motrix watch
./build/motrix show <id>
./build/motrix pause <id> && ./build/motrix resume <id>
./build/motrix serve --bind 127.0.0.1:8080   # HTTP API + engine
./build/motrix-ui                            # native BloodUI desktop app
```

## CLI summary

```
motrix add <url>... [--dir DIR] [--pause] [--json] [--referer URL]
                    [--header 'K: V'] [--torrent FILE]
motrix list [--filter all|active|completed|error] [--search TEXT] [--json]
motrix show <id> [--json]
motrix pause <id> | resume <id> | remove <id> [--delete-files] | retry <id>
motrix pause-all | resume-all | clear
motrix watch [--json] [--stats] [--follow] [--interval SECONDS]
motrix settings list | get <key> | set <key> <value>
motrix engine status | start | stop | restart
motrix trackers list | add <url> | remove <url> | update | reset
motrix serve [--bind HOST:PORT] [--port N]
motrix status | version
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

Errors are `{"error":{"code":"...","message":"..."}}` with the codes and
statuses listed in [spec/04-data-and-formats.md](spec/04-data-and-formats.md).

## Layout

```
blood/
  workspace.blood, package.lock
  packages/motrix-core/     settings, paths, db, aria2, tasks, trackers, util + tests
  packages/motrix-server/   HTTP API, JSON-RPC
  packages/motrix-ui/       native BloodUI desktop app (`motrix-ui`)
  packages/motrix-cli/      the `motrix` binary
  scripts/check.sh
spec/                       port specification package
PARITY.md                   feature-by-feature port report
README.upstream.md          original Motrix README (v2.7.2)
```

## Verification

Verified in a fresh Heaven sandbox (Ubuntu, aria2 1.37.0, Blood 0.0.24,
Clang 21):

- `blood pkg fetch` — 8 verified dependencies
- `blood check` — ok
- `blood test` — 20/20 passing (13 core + 7 headless BloodUI tests)
- `blood build motrix.cli.main` — builds the `motrix` binary
- `blood build motrix.ui.main` — builds the `motrix-ui` desktop binary
- Real E2E: local fixture server → `motrix add` → download completes
  (2097152 bytes) with matching SHA-256; `motrix serve` + `/api/health` +
  `/api/tasks` return JSON.

## License and attribution

MIT — see [LICENSE](LICENSE). Motrix is © 2018-present Dr_rOot and
contributors; this is a derivative work that keeps the original licence and
attribution. Third-party notices from upstream remain in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and
[THIRD_PARTY_LICENSES/](THIRD_PARTY_LICENSES). aria2 is an external dependency
(GPLv2+) and is not bundled.
