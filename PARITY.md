# Motrix → Blood parity report

- Upstream: `agalwood/Motrix` at `c96ed0e0d2d16d445268cef91838f86d7e0206ef` (v2.7.2),
  MIT licensed. The upstream tree is preserved on `main` / `upstream`; this
  branch is the Blood rewrite.
- Port: the standalone Blood workspace in [`blood/`](blood/README.md).
- Spec: [`spec/`](spec/README.md).
- Verified: fresh Heaven sandbox (Ubuntu, Blood 0.0.24, Clang 21):
  `blood pkg fetch`, `blood check`, `blood test` (44/44), builds of `aria2c`,
  `motrix`, `motrix-bt`, `motrix-bt-seed` and `motrix-ui`, and
  `tests/integration.sh` (CLI download via the Blood aria2c engine, aria2
  JSON-RPC conformance, checksum failure, cookies/conditional-get, FTP
  download, torrent creator, local btorrent seeder → `motrix-bt` transfer with
  matching SHA-256, HTTP API).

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
| Add magnet / torrent | `create-task-handler.ts`, `bt-*` | `tasks.blood` + `motrix-bt` (btorrent) | Port (basic) | worker E2E: torrent task enters downloading |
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
| JSON-RPC (MDXP subset) | `@motrix/mdxp`, `src/server/index.ts` | `server.blood` `/rpc` | Port (subset) | `query:getStats` E2E |
| aria2 JSON-RPC protocol | aria2 `rpc` | `aria2/src/rpc.blood` | Port (HTTP(S) task subset) | `tests/integration.sh` group 3 |
| aria2 checksum / hooks / cookies / conditional-get | `--checksum`, `--on-download-*`, cookies, `--conditional-get` | `aria2/src/engine.blood` | Port | integration groups 3 and 7 |
| aria2 XML-RPC | `POST /rpc` | `aria2/src/xmlrpc.blood` | Port | integration group 9 |
| aria2 WebSocket RPC | `/ws` | `aria2/src/ws.blood` + `--ws-listen-port` | Port (dedicated port) | integration group 14 |
| aria2 Metalink | `aria2.addMetalink`, `metalink:` | `aria2/src/metalink.blood`, `motrix-core/src/metalink.blood` | Port (Metalink 4) | integration group 10 |
| aria2 daemon / lowest-speed-limit / max-download-result | `--daemon`, `--lowest-speed-limit`, `--max-download-result` | `aria2/src/{cli,engine,manager}.blood` | Port | integration group 12 |
| Integration suite | — | `tests/integration.sh` | Port | 14 groups passing in a Heaven sandbox |
| Event stream | `/rpc/events` WS | `/api/events` snapshot | Difference | returns current snapshot; UI polls 1 Hz |
| Native desktop UI (BloodUI) | `src/renderer` (React) | `motrix-ui/src/{main,state,view}.blood` | Port (subset) | 9 headless BloodUI tests (incl. detail panel, search, sort, plugins, tiles); screens in spec |
| Engine restart | `engine-supervisor.ts` | `aria2.blood` `stop_engine`/`ensure_engine` | Port | `POST /api/engine/restart` |
| Web auth token | `operator-auth.ts` | `server.blood` + `serve_run` | Port (simple bearer) | 401/200 E2E |
| Session restore on start | `session-manager.ts` | `aria2.session` + `sync_tasks` (`restore_missing`) | Port | re-adds unfinished non-torrent tasks missing from aria2 |
| App handler / startup / tray | Electron main | `motrix-core/src/desktop.blood`, `packaging/` | Port (no tray) | autostart file, `magnet:` handler desktop entry, URI extraction; tray needs OS API absent in Blood `ui` |
| Browser web UI | `src/renderer` (React) | — | Gap (intentional) | native BloodUI app replaces it |
| Plugin system + marketplace | `core/plugin/*` | `motrix-core/src/plugins.blood`, BloodUI Plugins view | Port (sandboxed shell hooks, not QuickJS) | install/enable/disable/remove; `onAdded`/`onCompleted`/`onError`; env, permissions, timeout, logs, env-cleared sandbox dir; UI tests + CLI + integration group 11 |
| Browser extension bridge / pairing | `core/bridge/*` | `motrix-core/src/{bridge,pairing}.blood`, `/api/bridge/*` | Port (HTTP polling bridge, not WS/native messaging) | pair token, sniffed-link recording, poll snapshot |
| UPnP / NAT-PMP | `core/nat/*` | `motrix-core/src/nat.blood` | Port (status + external `upnpc`/`natpmpc`, packet codec) | protocol encode/decode unit tests; CLI `nat status` |
| GeoIP peer database | `core/geoip/*` | `motrix-core/src/geoip.blood` | Port (MMDB reader, download, lookup) | `/api/geoip`, CLI `geoip`, unit tests |
| Media pipeline | `core/media/*` | `motrix-core/src/{media,hls,dash}.blood` | Port (yt-dlp detect/resolve/download + HLS/DASH mux) | CLI `media`, `/api/media`, integration group 13 |
| Legacy v1 import | `core/legacy-import/*` | `motrix-core/src/legacy.blood` | Port (aria2 `download.session` profile) | CLI `legacy detect|import`, `/api/legacy` |
| Torrent creator | `server/routes/torrent-creator.ts` | `motrix-core/src/torrent.blood` (btorrent) | Port (hybrid v1+v2, file/dir) | CLI `torrent-create`, `/api/torrents/create` |
| App auto-update / OS packaging | `electron-builder`, `app-update-service` | `motrix-core/src/{update,hash}.blood`, `packaging/` | Port (update manifest/download; tar.gz/.deb/AppImage/macOS app/Windows Inno Setup) | CLI `update`; packaging scripts (Linux .deb/tar.gz verified in sandbox) |
| Operator device-code pairing | `operator-admin.ts` | `motrix-core/src/pairing.blood` | Port (code/approve/exchange token) | CLI `pair`, `/api/pair/*` |
| Dashboard tile layout customisation | `dashboard-layout.ts` | `app.dashboardTiles` setting + BloodUI `dashboard_card` | Port | settings + UI render |
| Full localisation | `shared/locales` | `motrix-core/src/i18n.blood` (20 languages) | Port (UI labels) | CLI `i18n`, BloodUI `tr()`; unit test |

## Known differences

1. **Engine.** Upstream bundles a `motrixapp/aria2` fork; the port uses the
   Blood aria2 rewrite (`Coobyk/aria2-blood`, vendored under
   `blood/packages/aria2`, built as `aria2c`) driven over the same JSON-RPC.
   It covers HTTP(S) segmented downloads plus FTP, Metalink, resume, limits
   and the aria2 RPC/XML-RPC surface; BitTorrent is not in it. BitTorrent
   `.torrent` and magnet tasks run through a `motrix-bt` worker built on
   `nexxeln/btorrent` (vendored under `blood/packages/btorrent`).
2. **Transport.** The app talks to aria2 over HTTP JSON-RPC (loopback) rather
   than WebSocket; all needed methods are available. The Blood aria2 engine
   also serves XML-RPC at `POST /rpc`. The browser-extension bridge is an HTTP
   polling API (`/api/bridge/*`) rather than the upstream WebSocket/native-messaging
   protocol.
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
   table re-binds by GID during sync. Unfinished HTTP/magnet tasks in the DB
   but missing from aria2 are re-added automatically; torrent tasks rely on
   aria2's session file (torrent bytes are not persisted).
7. **`/api/events`** returns a JSON snapshot instead of a long-lived SSE
   stream; the native UI polls `tasks`/`stats`/notifications every 400 ms.

## Unported (must be accepted or scheduled)

Remaining gaps: browser web UI (intentional), OS tray icon (no API in Blood
`ui`), and the upstream custom `aria2` fork. The plugin system runs declarative
shell hooks rather than an embedded QuickJS sandbox, and the media pipeline
relies on external `yt-dlp`/`ffmpeg` binaries.

## Legacy scan

`scripts/scan_legacy_sources.py . --language typescript` must report no
TypeScript/JavaScript sources on this branch (the upstream tree remains on
`main` and in git history).
