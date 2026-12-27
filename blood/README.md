# motrix — Blood workspace

The Blood implementation of Motrix: a stand-alone workspace that supervises
`aria2c`, manages download tasks in SQLite, and ships a CLI, an HTTP API and a
native desktop UI built with [BloodUI](https://github.com/Mail-0/BloodUI).

## Build and test

```bash
blood pkg lock
./scripts/check.sh          # fetch + check + test + build
# or individually:
blood check
blood test                  # 20 tests (core + headless BloodUI)
blood build motrix.cli.main -o ./build/motrix
blood build motrix.ui.main -o ./build/motrix-ui
./build/motrix version
./build/motrix-ui            # native desktop app
```

Requirements: Blood 0.0.24 (pinned in `workspace.blood`), Clang 16+ / lld, and
`aria2c` on `PATH` (`ARIA2_PATH` overrides the executable name).

## Layout

- `packages/motrix-core/src/`
  - `settings.blood` — settings schema, defaults, validation, dotted keys,
    JSON patch, masking, save/load
  - `paths.blood` — `MOTRIX_HOME` layout, default save dir
  - `db.blood` — SQLite tasks, notifications, kv (WAL)
  - `aria2.blood` — aria2 launch configuration, process start/stop, HTTP
    JSON-RPC client, global option updates, session save
  - `tasks.blood` — task model, create/sync/pause/resume/remove/retry, queue
    actions, files, stats, filtering
  - `trackers.blood` — tracker list parsing, sync, add/remove, apply
  - `util.blood` — ids, JSON helpers, URI validation, byte/speed/ETA formatting
  - `tests.blood` — unit tests
- `packages/motrix-server/src/`
  - `server.blood` — `http.App` layer: REST API, JSON-RPC, auth
- `packages/motrix-ui/` — the native BloodUI desktop app
  - `src/main.blood` — window loop, data refresh, pending command runner
  - `src/state.blood` — UI state, click/key handling, scroll
  - `src/view.blood` — Dashboard, Downloads, Trackers, Notifications, Settings
  - `ui_tests.blood` — headless BloodUI render/interaction tests
- `packages/motrix-cli/src/main.blood` — the `motrix` binary
- `scripts/check.sh` — CI-style gate

## Runtime

State directory: `MOTRIX_HOME` (default `$XDG_CONFIG_HOME/Motrix`) with
`settings.json`, `motrix.db`, `aria2.session`, `aria2.db`, `engine.pid`,
`logs/aria2.log`.

Environment overrides: `MOTRIX_HOME`, `ARIA2_PATH`, `MOTRIX_WEB_BIND`,
`MOTRIX_WEB_TOKEN`.

### Commands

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

`serve` listens on `web.bind` (default `127.0.0.1:8080`), exposes the `/api/*`
+ `/rpc` endpoints, and answers `GET /` with a JSON info message (the UI is the
native BloodUI app, not a web page). A non-loopback bind requires
`web.token` (or `MOTRIX_WEB_TOKEN`) and answers `401` without a matching
`Authorization: Bearer` header.

## HTTP API

| Method | Path | Purpose |
|---|---|---|
| GET | `/api/health` | liveness + engine status |
| GET | `/api/stats` | aggregate counts and speeds |
| GET | `/api/tasks` | list (`?status=`, `?search=`) |
| POST | `/api/tasks` | create (`urls`/`uris`/`torrent`, `dir`, `paused`, options) |
| GET | `/api/tasks/:id` | task + files |
| POST | `/api/tasks/:id/pause` / `resume` / `retry` | actions |
| POST | `/api/tasks/:id/remove` | remove (`deleteFiles`) |
| POST | `/api/tasks/pause-all` / `resume-all` | bulk |
| DELETE | `/api/tasks/completed` | clear history |
| GET/PATCH | `/api/settings` | settings (masked secrets, `restartRequired`) |
| GET | `/api/engine` | engine status/version/port |
| POST | `/api/engine/restart` | restart aria2 |
| GET/POST | `/api/trackers` | list / update / add / remove / set |
| GET | `/api/notifications` | in-app notifications |
| POST | `/api/notifications/read` | mark read (`id` or `all`) |
| GET | `/api/events` | task/stats snapshot |
| POST | `/rpc` | JSON-RPC 2.0 (`query:*` / `command:*`) |

See `../spec/05-interfaces.md` for payloads and error codes.

## Verification

- `blood check` — ok
- `blood test` — 20/20 (core + headless BloodUI views)
- `blood build motrix.cli.main` — `motrix 0.1.0 (Blood rewrite)`
- `blood build motrix.ui.main` — `motrix-ui`
- Sandbox E2E: 2 MiB HTTP download completes with matching SHA-256; API
  `/api/health` + `/api/tasks` return JSON; token auth 401/200.

## Known gaps

See `../PARITY.md`: plugin sandbox, extension bridge, NAT, GeoIP, media
pipeline, legacy migration, torrent creator, auto-update, OS packaging, native
desktop window, remote pairing, dashboard layout customisation, full
localisation, upstream's aria2 fork.
