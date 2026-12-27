# Motrix → Blood parity report

- Upstream: `agalwood/Motrix` at `c96ed0e0d2d16d445268cef91838f86d7e0206ef` (v2.7.2),
  MIT licensed. The upstream tree is preserved on `main` / `upstream`; this
  branch is the Blood rewrite.
- Port: the standalone Blood workspace in [`blood/`](blood/README.md).
- Spec: [`spec/`](spec/README.md).
- Verified: fresh Heaven sandbox (Ubuntu, `aria2c 1.37.0`, Blood 0.0.24,
  Clang 21): `blood pkg fetch`, `blood check`, `blood test` (20/20, including
  7 headless BloodUI tests), `blood build` for `motrix` and `motrix-ui`, plus a
  real 2 MiB HTTP download with matching SHA-256 and the HTTP API responding.

Legend: **Port** — implemented and covered by tests / E2E · **Difference** —
intentional or behaviourally equivalent variation · **Gap** — not ported.

## Feature inventory

| Area | Upstream reference | Blood module | Status | Evidence |
|---|---|---|---|---|
| Settings + defaults + bounds | `src/shared/schemas/*-settings.ts` | `motrix-core/src/settings.blood` | Port | unit tests (`settings defaults…`, `settings patch…`, `dotted key…`); PATCH API E2E |
| Settings persistence (JSON, atomic) | `settings-manager.ts` | `settings.blood`, `paths.blood` | Port | load/save in sandbox E2E; `.bak` not implemented |
| SQLite task store | `src/core/session/*`, `src/server/task-persistence.ts` | `motrix-core/src/db.blood` | Port (own schema) | DB lifecycle tests |
| aria2 process supervision | `aria2-process-manager.ts`, `aria2-config-builder.ts` | `motrix-core/src/aria2.blood` | Port | engine start/status E2E |
| aria2 JSON-RPC client | `aria2-rpc-client.ts` | `aria2.blood` | Port (HTTP transport) | all task operations |
| Add HTTP/HTTPS/FTP URL | `create-task-handler.ts` | `tasks.blood` + `/api/tasks` | Port | sandbox E2E (2 MiB download, checksum) |
| Add magnet / torrent | `create-task-handler.ts`, `bt-*` | `tasks.blood` (`aria2.addUri` / `addTorrent`) | Port (basic) | code path; no local BT fixture in E2E |
| Task list + statuses + progress | `TaskStatus`, `translate.ts` | `tasks.blood` (`apply_status`) | Port | E2E list, unit tests |
| Pause / resume / remove / retry | `task-commands.ts` | `tasks.blood` | Port | API E2E (remove/retry via CLI); pause/resume paths |
| Pause all / resume all / clear completed | `server/routes/tasks-bulk.ts` | `tasks.blood`, `server.blood` | Port | API routes implemented |
| Concurrency queue | aria2 `max-concurrent-downloads` | `aria2.blood` args | Port | settings → engine options |
| Global speed limits | `speed-limit/*` | `aria2.blood` `changeGlobalOption` | Port (base limits) | settings → live option |
| Per-task limits | `create-task-handler.ts` | `tasks.blood` options | Port | code path |
| BitTorrent seeding / DHT / peer limits | `settings/*` | `aria2.blood` args | Port | engine args |
| Tracker list management | `tracker/*` | `motrix-core/src/trackers.blood` | Port (sync + add/remove) | unit tests; API route |
| Dashboard stats | `stats/*` | `tasks.blood` `Stats`, BloodUI Dashboard view | Port | `/api/stats` E2E; UI render test |
| Notifications (in-app) | `notifications/*` | `db.blood` notifications, BloodUI Notifications view | Port (in-app only) | DB tests; UI render test |
| CLI | `@motrix/cli` (separate repo) | `motrix-cli/src/main.blood` | Port (subset) | CLI commands E2E |
| HTTP API | `src/server/http/*`, `routes/*` | `motrix-server/src/server.blood` | Port | curl E2E |
| JSON-RPC (MDXP subset) | `@motrix/mdxp`, `src/server/index.ts` | `server.blood` `/rpc` | Difference (subset) | `query:getStats` E2E |
| Event stream | `/rpc/events` WS | `/api/events` snapshot | Difference | returns current snapshot; UI polls 1 Hz |
| Native desktop UI (BloodUI) | `src/renderer` (React) | `motrix-ui/src/{main,state,view}.blood` | Port (subset) | 7 headless BloodUI tests; screens in spec |
| Engine restart | `engine-supervisor.ts` | `aria2.blood` `stop_engine`/`ensure_engine` | Port | `POST /api/engine/restart` |
| Web auth token | `operator-auth.ts` | `server.blood` + `serve_run` | Port (simple bearer) | 401/200 E2E |
| Session restore on start | `session-manager.ts` | `aria2.session` + `sync_tasks` | Partial | aria2 session load; DB re-bind on poll |
| App icon / default handler / tray / startup | Electron main | — | Gap | desktop-shell features |
| Browser web UI | `src/renderer` (React) | — | Gap (intentional) | native BloodUI app replaces it |
| Plugin sandbox + marketplace | `core/plugin/*` | — | Gap | documented in README |
| Browser extension bridge / pairing | `core/bridge/*` | — | Gap | |
| UPnP / NAT-PMP | `core/nat/*` | — | Gap | |
| GeoIP peer database | `core/geoip/*` | — | Gap | |
| Media pipeline (ffmpeg/yt-dlp/HLS/mux) | `core/media/*`, `ffmpeg/*` | — | Gap | |
| Legacy v1 import / migration | `core/legacy-import/*` | — | Gap | |
| Torrent creator | `server/routes/torrent-creator.ts` | — | Gap | |
| App auto-update / OS packaging | `electron-builder`, `app-update-service` | — | Gap | Linux single binary only |
| Operator device-code pairing for remote CLI | `operator-admin.ts` | — | Gap | local loopback only |
| Dashboard tile layout customisation | `dashboard-layout.ts` | — | Gap | fixed layout |
| Full 20-language localisation | `shared/locales` | — | Gap | en UI; language setting present |

## Known differences

1. **aria2 build.** Upstream bundles a `motrixapp/aria2` fork; the port uses
   the system `aria2c` (verified 1.37.0). Stock aria2 limits
   `--max-connection-per-server` to 1–16, so the port clamps that option to 16
   at launch (the settings schema keeps Motrix's 1–64 range). Upstream's SQLite
   persistence fork and legacy checkpoint features are not used.
2. **Transport.** The app talks to aria2 over HTTP JSON-RPC (loopback) rather
   than WebSocket; all needed methods are available.
3. **UI** is a native BloodUI (`bloodui` GPUI-style) window with Dashboard /
   Downloads / Trackers / Notifications / Settings, add-download dialog,
   light/dark themes, task actions and scrollable lists. It aims for layout
   and interaction parity with the Motrix screens rather than pixel parity.
   There is no browser web UI. The window loop is a manual `NativeWindow`
   `poll_events` + `Window.render` + `compile_frame` + `present` loop; a real
   window requires a Blood `ui` build with Wayland/XCB/xkbcommon headers
   (headless rendering is tested in every sandbox).
4. **MDXP** is a JSON-RPC subset over `POST /rpc` using the upstream
   `query:*` / `command:*` channel names. The separate `@motrix/mdxp` package
   and pairing protocol are not present in the upstream source tree.
5. **State schema.** The port has its own SQLite schema (`tasks`,
   `notifications`, `kv`) and `settings.json`; it does not read an upstream
   Motrix profile.
6. **Session restore.** aria2's `aria2.session` resumes transfers; the task
   table re-binds by GID during sync. Tasks queued/paused in DB but absent from
   aria2 are left as-is (no automatic re-add yet).
7. **`/api/events`** returns a JSON snapshot instead of a long-lived SSE
   stream; the native UI polls `tasks`/`stats`/notifications every 400 ms.

## Unported (must be accepted or scheduled)

The gap rows above: plugin system, browser-extension bridge, NAT/UPnP, GeoIP,
media/ffmpeg/yt-dlp pipeline, legacy migration, torrent creator, auto-update,
OS packaging/tray/startup, remote pairing, dashboard layout, full localisation,
browser web UI.

## Legacy scan

`scripts/scan_legacy_sources.py . --language typescript` must report no
TypeScript/JavaScript sources on this branch (the upstream tree remains on
`main` and in git history).
