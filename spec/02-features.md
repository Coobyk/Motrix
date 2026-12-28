# 02 — Features

Priority: **P0** = core download manager; **P1** = expected parity; **P2** =
nice parity; **Gap** = explicitly not ported.

## Download creation

| ID | Feature | Behaviour | Errors | Prio |
|---|---|---|---|---|
| F1 | Add HTTP/HTTPS/FTP URL | Accepts one or many URLs (one per line / array). Each becomes an aria2 download with `dir = defaultSaveDir` (or task override). Response includes the task. | Invalid URL → `TASK_SOURCE_INVALID` (HTTP 400); empty input → 400; engine down → `ENGINE_ERROR` (503). | P0 |
| F2 | Add magnet link | A magnet URI starts metadata resolution (`fetching_metadata`); when resolved, files are listed and (by default) the download starts. | Malformed magnet → 400; resolution timeout (default 600 s) → `error`. | P0 |
| F3 | Add `.torrent` file | Accept base64 torrent bytes (`torrents` field) or a file path in the native UI. Creates a BT task; supports file selection. | Invalid torrent → 400 `TORRENT_PARSE_FAILED`. | P0 |
| F4 | Add metalink | Accept `.metalink` documents through aria2 `addMetalink`. | Invalid → 400. | P1 |
| F5 | Per-task options | Custom save dir, custom filename, referer/user-agent/header options, per-task download/upload limit, pause-on-add. | Path not writable → error from engine. | P1 |
| F6 | Duplicate detection | A repeated URI for an existing non-completed task returns the existing task or a duplicate warning; configurable. | — | P1 |
| F7 | URL scheme validation | `http`, `https`, `ftp`, `ftps`, `sftp`, `magnet`, `metalink` allowed. Others rejected with 400. Multi-line input splits on whitespace/newlines. | 400 | P0 |

## Task management

| ID | Feature | Behaviour | Prio |
|---|---|---|---|
| F8 | Task list | Lists tasks with: id, gid, name, type, status, progress 0-100, totalBytes, downloadedBytes, downloadSpeed, uploadSpeed, etaSeconds, saveDir, connections, seeds/peers, files count, createdAt, finishedAt, errorMessage, uris. Sorted newest-first by default. | P0 |
| F9 | Pause task | `aria2.pause` (fallback `forcePause`); status becomes `paused`. | P0 |
| F10 | Resume task | `aria2.unpause`; waiting tasks move to active when a slot frees. | P0 |
| F11 | Remove task | Removes from list; option `deleteFiles` deletes downloaded files. Completed entries can be cleared from history. | P0 |
| F12 | Pause all / Resume all | Bulk actions matching `POST /api/tasks/pause-all` and `/resume-all`. | P0 |
| F13 | Retry / re-add | Re-adds a stopped/error task with the same options. | P1 |
| F14 | Task detail | Per-file list (path, length, completed), URIs, connections/peers, pieces for BT. | P1 |
| F15 | Multi-select actions | Select several tasks; pause/resume/remove them in one request. | P1 |
| F16 | Search / filter / sort | Filter by name/URL, tabs `All / Active / Completed / Error`, sort by column. | P1 |
| F17 | Status transitions | queued (waiting) → downloading → completed; paused; error; seeding for BT; removed after delete. | P0 |
| F18 | Change file selection for BT | `select-file` / task files selection before or during download. | P1 |
| F19 | Queue control | `maxConcurrentDownloads` limits active downloads (aria2 enforces). Queued tasks wait. | P0 |

## Speed and transfer

| ID | Feature | Behaviour | Prio |
|---|---|---|---|
| F20 | Global speed limits | `maxOverallDownloadLimit`, `maxOverallUploadLimit` (bytes/s) applied to aria2 global options live. | P0 |
| F21 | Per-task speed limits | `aria2.changeOption` with `max-download-limit` / `max-upload-limit`. | P1 |
| F22 | Live stats | Active/waiting/stopped counts, global download/upload speed, totals, history for the dashboard. | P0 |
| F23 | Speed history / activity | Speed samples per second for graphs (60 s window) and a transfer/activity summary. | P1 |

## BitTorrent

| ID | Feature | Behaviour | Prio |
|---|---|---|---|
| F24 | Seeding limits | `seed-ratio` (default 1.0), `seed-time` (default 60 min). | P1 |
| F25 | DHT | `dhtEnabled` (default true), DHT ports 26701. | P1 |
| F26 | Tracker list | Built-in tracker list applied via `bt-tracker`; list management page. | P1 |
| F27 | Peer limits | `bt-max-peers` default 128, listen port 21301. | P1 |

## Settings

| ID | Setting group | Keys | Prio |
|---|---|---|---|
| F28 | General | defaultSaveDir (`~/Downloads`), theme (`system|light|dark`), language (`en|zh-CN|system`), launchAtStartup, minimizeToTray, notifications. | P0 |
| F29 | Downloads | maxConcurrentDownloads (10), maxConnectionPerServer (64), split (16), minSplitSize (1 MiB), userAgent, connectTimeout (30 s), socketTimeout (30 s), maxTries (5), retryWait (10 s), lowestSpeedLimit (0), fileAllocation (`none|prealloc|trunc|falloc`), remoteTime, diskCache, performanceProfile (`auto|balanced|speed|low`). | P0 |
| F30 | BitTorrent | listenPort (21301), dhtListenPort (26701), dhtEnabled, btMaxPeers (128), seedRatio (1), seedTime (60). | P1 |
| F31 | Network | rpcPort (16800), rpcSecret, proxy (off/HTTP/SOCKS5 as aria2 all-proxy). | P1 |
| F32 | Appearance | theme, reduceMotion; byte units. | P1 |
| F33 | Settings persistence | `settings.json` in the state dir, atomic write, partial settings update, unknown keys rejected. | P0 |

## Interfaces

| ID | Feature | Behaviour | Prio |
|---|---|---|---|
| F34 | CLI | `add`, `list`, `show`, `pause`, `resume`, `remove`, `pause-all`, `resume-all`, `clear`, `watch`, `settings get|set`, `engine status|restart`, `trackers`, `serve`, `ui`, `version`. | P0 |
| F35 | HTTP JSON API | `GET /api/tasks`, `GET /api/tasks/:id`, `POST /api/tasks`, `POST /api/tasks/:id/{pause,resume,remove,retry}`, `POST /api/tasks/pause-all`, `resume-all`, `DELETE /api/tasks/completed`, `GET|PATCH /api/settings`, `GET /api/stats`, `GET /api/engine`, `GET /api/health`. | P0 |
| F36 | JSON-RPC (MDXP subset) | JSON-RPC 2.0 over `POST /rpc/<channel>` with the query/command names from the upstream protocol (`query:listTasks`, `command:createTask`, …). | P1 |
| F37 | Event stream | `GET /api/events` returns a fresh task/stats snapshot; the native UI polls at 0.4 Hz (no long-lived SSE stream). | P1 |
| F38 | Native desktop UI (BloodUI) | Dashboard, Downloads, Trackers, Notifications, Settings views; add-task dialog; settings editing; tracker add/remove/sync; task actions; engine status; light/dark; sidebar navigation. | P0 |
| F39 | Web UI (browser) | Not ported — the native BloodUI app is the UI; `motrix serve` stays API-only. Listed as a gap in `PARITY.md`. | Gap |
| F40 | Auth | Loopback-only by default; optional shared token (`MOTRIX_WEB_TOKEN` / settings) for an exposed HTTP API; RPC secret always generated and required. | P1 |

## Out of scope

Recently closed gaps (implemented in the Blood port, see `PARITY.md`):

- Plugin manifests with `onAdded`/`onCompleted`/`onError` shell hooks,
  install/enable/disable/remove, a BloodUI Plugins view, plus manifest `env`,
  `permissions` (shell gate), `timeoutSec`, captured hook logs, sandbox mode
  (cleared env, per-plugin work dir, ulimit caps) and `motrix plugins logs`/`test`
  (declarative hooks instead of the QuickJS sandbox).
- Browser-extension bridge over HTTP polling (`/api/bridge/*`) plus device-code
  operator pairing (`/api/pair/*`).
- NAT-PMP packet codec and `natpmpc`/`upnpc` status; GeoIP MMDB reader,
  database download and lookup.
- Media pipeline: yt-dlp/ffmpeg detection, URL resolution and downloads; HLS
  (`m3u8`) and DASH (`mpd`) segment muxing into a single file.
- Legacy v1 import from an aria2 `download.session` profile.
- Torrent creator (bencode + SHA-1 for files and directories).
- Update manifest check + checksum-verified download; tar.gz/.deb packaging
  script; XDG autostart and `magnet:`/`motrix:` handler registration.
- Dashboard tile layout (`app.dashboardTiles`), 20-language UI localisation.
- Session restore: unfinished tasks missing from aria2 are re-added.
- aria2 engine extras: `--conditional-get`, `--load-cookies`/`--save-cookies`,
  checksum verification, download hooks, FTP downloads (`ftp://` native, `ftps://`
  via curl, `sftp://` via OpenSSH sftp), XML-RPC at
  `POST /rpc`, Metalink (`aria2.addMetalink`/`metalink:`), `--daemon`, and the
  expanded JSON-RPC method set.
- BloodUI: in-window menu bar, downloads search and sort, task detail panel
  (files, URI count, info hash, open folder), BT file listing, localised labels.

Still out of scope:

- Browser web UI (the native BloodUI app is the UI).
- OS tray icon and native menus (no Blood `ui` API).
- Full QuickJS plugin sandbox / marketplace, native-messaging extension host,
  HLS/DASH segment muxing, Windows/macOS installers, upstream aria2 fork.
