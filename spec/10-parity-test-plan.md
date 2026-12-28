# 10 — Parity test plan

Each check names the feature IDs from [02-features.md](02-features.md).
Unless stated, tests use a temporary `MOTRIX_HOME` and a local fixture HTTP
server on `127.0.0.1` so no external network is required.

## A. Unit tests (`blood test`)

| # | Check | Features | Acceptance |
|---|---|---|---|
| A1 | Settings defaults | F28-F31 | `Settings.defaults()` equals the values in 04-data-and-formats; `rpcSecret` generated non-empty 32 hex. |
| A2 | Settings validation | F33 | Out-of-range port / concurrency / seed ratio rejected; unknown key rejected. |
| A3 | Settings persistence | F33 | save → load round-trips; corrupt file falls back to defaults and keeps `.bak`. |
| A4 | URI validation | F1, F7 | accepted schemes pass; `file://`, `javascript:`, empty, >8192 chars rejected with `TASK_SOURCE_INVALID`. |
| A5 | Multiline input parsing | F1 | newline/whitespace splitting, `#` comments skipped. |
| A6 | Task model mapping | F17 | aria2 status → task status table; progress/ETA math; name derivation (BT info name, file basename, URL last segment, host). |
| A7 | SQLite store | F8, F33 | insert/update/list/filter/clear; WAL; reopen preserves rows. |
| A8 | Tracker list parsing | F26 | comma/whitespace lists dedupe and validate schemes. |
| A9 | Speed formatting | F22 | binary units (1024 → 1.0 KiB); decimal option. |
| A10 | Error mapping | — | API error codes and HTTP statuses from 04-data-and-formats. |

## B. Engine integration (real `aria2c`, loopback)

| # | Check | Features | Acceptance |
|---|---|---|---|
| B1 | Engine start | F1 | `aria2c` spawned with RPC secret; `getVersion` returns version; `engine status` = ready. |
| B2 | HTTP download | F1 | Serve a 2 MiB fixture file; `POST /api/tasks`; task reaches `completed` in < 15 s; file bytes match SHA-256; progress reaches 100; speeds/ETA observed > 0. |
| B3 | Pause / resume | F9, F10 | Pause during download → `paused`, speed 0; resume → completes with matching bytes. |
| B4 | Remove + deleteFiles | F11 | Remove active task with `deleteFiles: true` removes row and file; without deleteFiles file stays. |
| B5 | Queue | F19 | `maxConcurrentDownloads=1`; add two downloads; second is `queued` until first completes. |
| B6 | Speed limits | F20 | Set `maxOverallDownloadLimit` to 256 KiB/s; download speed stays under ~400 KiB/s (with tolerance). |
| B7 | Restart restore | F13, U8 | Start download, kill engine process, supervisor restarts; task resumes and completes. Also restart the CLI server process with same MOTRIX_HOME and task continues. |
| B8 | Magnet / BT | F2, F24 | Generate a tiny torrent locally with aria2 (`--bt-seed-*` on a local seeder) or use a small local torrent fixture; add magnet; resolves metadata; downloads. If local BT seeding is unavailable in CI, mark partial and cover via code-path test. |
| B9 | Torrent file add | F3 | Build a tiny `.torrent` for a fixture directory; `POST /api/tasks` with base64; task completes with correct file. |
| B10 | Retry | F13 | Force an error (404 URL with maxTries=1), status `error`, retry with fixed URL/options re-queues. |

## C. HTTP API contract

| # | Check | Features | Acceptance |
|---|---|---|---|
| C1 | Health | F35 | `GET /api/health` → 200 `{"ok":true,...}`. |
| C2 | Task CRUD | F35 | POST creates (201), GET list/detail, pause/resume/remove status transitions; unknown id → 404. |
| C3 | Bulk routes | F12 | `pause-all` / `resume-all` / `DELETE /api/tasks/completed` behave as specified. |
| C4 | Settings API | F33 | `PATCH` valid, invalid (400), masked secrets, `restartRequired`. |
| C5 | RPC | F36 | `POST /rpc` listTasks/createTask/unknown method (-32601). |
| C6 | Events | F37 | SSE `/api/events` yields `tasks` events with the current task list. |
| C7 | Auth | F40 | With token set, missing/wrong Bearer → 401; correct → 200. |
| C8 | Native UI views | F38 | Headless BloodUI render test: all five views render expected text and hitboxes; click handlers route through the app global. |

## D. UI parity (BloodUI native)

Run the BloodUI views headlessly (`blood test`, `motrix.ui` tests) against
the seeded fixture state and compare with `spec/assets/screenshots/`:

| # | Screen | Checks |
|---|---|---|
| D1 | Dashboard (empty) | Sidebar items, 4 stat cards, Active tasks card, Transfer card; engine ready pill; theme toggle takes effect. |
| D2 | Downloads (empty) | `No downloads yet`, `Press + to add one`, empty-state artwork area; Add button opens dialog. |
| D3 | Downloads (active) | Two seeded tasks (one downloading, one completed) show name, progress bar, size, remaining, status pill, row actions. |
| D4 | Settings | Six sections visible; change theme; change default save dir persists after reload. |
| D5 | Add task | Paste URL, submit, dialog closes and new task appears in list. |
| D6 | Dark theme | Toggle to dark; colors match the dark reference screenshots (backgrounds, text contrast, card borders). |
| D7 | Responsive | 390 px viewport: sidebar collapses, tasks remain usable. |

## F. Gap-closure checks

| # | Check | Acceptance |
|---|---|---|
| F1 | Torrent creator | `motrix torrent-create DIR --announce URL` writes a bencoded `.torrent`; `aria2c --show-files` reads it; info hash matches. |
| F2 | Legacy import | `motrix legacy import --root DIR` imports an aria2 `download.session` and tasks appear in `motrix list`. |
| F3 | GeoIP | `motrix geoip update` downloads an MMDB (redirects followed); `motrix geoip lookup 8.8.8.8` returns a country code. |
| F4 | Media | `motrix media tools` reports yt-dlp/ffmpeg presence; resolve returns a direct URL when yt-dlp is installed. |
| F5 | Plugins | `motrix plugins install manifest.json`; `onAdded`/`onCompleted` hooks run with `MOTRIX_*` env; enable/disable works. |
| F6 | Update | Local manifest served over HTTP; `motrix update check` reports an available version; `update download` writes the file + verifies SHA-256. |
| F7 | Pairing | `motrix pair code` → approve → token; `/api/pair/*` works and bearer token verifies. |
| F8 | Bridge | `POST /api/bridge/sniff` stores a detected URL; `GET /api/bridge/detected` returns it. |
| F9 | Desktop | `motrix desktop autostart on` creates the XDG autostart file; `register-handler` writes the magnet handler entry; `uris` extracts magnet/Motrix links. |
| F10 | i18n | All 20 locales load; `motrix i18n get ja nav.dashboard` returns a translated label; `/api/i18n/zh-CN` returns valid JSON. |
| F11 | Packaging | `packaging/build-packages.sh` produces `.tar.gz` and `.deb` with both binaries and desktop entries. |

## E. CLI parity

| # | Check | Acceptance |
|---|---|---|
| E1 | `motrix add` | Prints 16-hex id; task visible in `motrix list`. |
| E2 | `motrix list --json` | Valid JSON array with expected keys. |
| E3 | `motrix pause/resume/remove` | Status changes reflected in following list. |
| E4 | `motrix watch --json` | NDJSON lines once per second; exits when done. |
| E5 | `motrix settings get/set` | Dotted key read/write; invalid key exits non-zero with message. |
| E6 | `motrix serve` + `motrix list` | Server running and CLI see the same tasks. |

## F. Packaging / legacy scan

| # | Check | Acceptance |
|---|---|---|
| F1 | `scripts/scan_legacy_sources.py blood --language typescript` | Reports no TypeScript/JavaScript sources in the deliverable workspace. |
| F2 | Fresh sandbox build | Documented steps from 09-build-and-install succeed in a clean sandbox. |
| F3 | `PARITY.md` | Every feature row has Port/Difference/Gap plus evidence; all gaps listed in README. |

## Known non-comparable items

Plugin sandbox, browser extension bridge, NAT, GeoIP, media/ffmpeg/yt-dlp,
legacy migration, torrent creator, auto-update and OS packaging have no port
and are marked Gap in `PARITY.md`; they are not part of the parity score for
this rewrite.


## G. Integration suite

`tests/integration.sh` covers:

| Group | Checks |
|---|---|
| 1 | CLI HTTP download with the Blood `aria2c` engine, SHA-256 match |
| 2 | CLI pause/resume/remove |
| 3 | aria2 JSON-RPC method conformance (`getUris`, `getServers`, `getPeers`, `changeUri`, `purgeDownloadResult`, `system.multicall`, checksum error 32) |
| 4 | Torrent creator (btorrent, hybrid) |
| 5 | BitTorrent transfer: local btorrent seeder → `motrix-bt` worker, SHA-256 match |
| 6 | HTTP API endpoints all return 200 |
| 7 | aria2 cookies (`--load-cookies`) and conditional-get marker |
| 8 | FTP download through the Blood aria2 engine (local Python FTP server, SHA-256 match) |
| 9 | XML-RPC `aria2.getVersion` and `aria2.addUri` over `POST /rpc` |
| 10 | Metalink via JSON-RPC `aria2.addMetalink` and `metalink:` URI (SHA-256 match) |
| 11 | Plugin hook env, permissions gate, log capture and `plugins test` |
| 12 | aria2 `--daemon` RPC server and `--lowest-speed-limit` failure (error 5) |
| 13 | HLS (master + media playlist) and DASH SegmentList muxing output match |
| 14 | WebSocket `/ws` JSON-RPC handshake + `aria2.getVersion` |
