# 05 — Interfaces

## CLI (`motrix`)

Exit codes: `0` success, `1` general error, `2` usage error,
`3` engine error, `4` not found.

```
motrix add <url>... [--dir DIR] [--pause] [--header 'K: V'] [--referer URL]
                    [--torrent FILE] [--json]
motrix list [--filter all|active|completed|error] [--search TEXT] [--json]
motrix show <id> [--json]
motrix pause <id> | resume <id> | remove <id> [--delete-files] | retry <id>
motrix pause-all | resume-all | clear
motrix watch [--stats] [--json] [--interval SECONDS]
motrix settings list [--json]
motrix settings get <key>
motrix settings set <key> <value>
motrix engine status | start | stop | restart
motrix trackers list | add <url> | remove <url> | reset
motrix serve [--bind ADDR] [--port N] [--no-engine]
motrix ui
motrix version | --version
```

- IDs are the 16-hex task IDs; a GID prefix of ≥4 hex chars is also accepted.
- `add` prints the new task ID + name to stdout (or JSON with `--json`).
- `list` prints a table: `ID  NAME  STATUS  PROGRESS  SIZE  SPEED  ETA`.
- `watch` prints one line per second (plain) or NDJSON objects with `--json`,
  terminating when all tasks are terminal unless `--follow`.
- `settings set` accepts dotted keys (`engine.rpcPort`, `app.theme`).
- `verity`-style state dir: `MOTRIX_HOME`.
- If a server is running, CLI commands still work against the same state
  (engine is shared via RPC).

## HTTP API (headless server)

Base URL default `http://127.0.0.1:8080`. JSON bodies, `Content-Type:
application/json`. If `web.token` is set, requests to `/api/*` need
`Authorization: Bearer <token>` (a client adds it from its own session;
`GET /` and static assets stay public).

| Method | Path | Body / query | Response |
|---|---|---|---|
| GET | `/api/health` | — | `{"ok":true,"version":"0.1.0","engine":{"status":"ready"}}` |
| GET | `/api/stats` | — | `{"active":0,"waiting":0,"stopped":0,"downloadSpeed":0,"uploadSpeed":0,"totalDownloaded":0,"totalUploaded":0,"downloading":0,"seeding":0,"completed":0,"error":0}` |
| GET | `/api/tasks` | `?status=&search=&sort=created\|name\|progress` | `{"tasks":[Task...]}` |
| POST | `/api/tasks` | `{"uris":["..."],"dir":"...","paused":false,"torrent":"<base64>","options":{"referer":"","headers":[],"downloadLimit":0,"uploadLimit":0}}` | 201 `{"task": Task}` |
| GET | `/api/tasks/:id` | — | `{"task": Task, "files":[File...]}` |
| POST | `/api/tasks/:id/pause` | — | `{"task": Task}` |
| POST | `/api/tasks/:id/resume` | — | `{"task": Task}` |
| POST | `/api/tasks/:id/remove` | `{"deleteFiles":false}` | `{"removed":true}` |
| POST | `/api/tasks/:id/retry` | — | `{"task": Task}` |
| POST | `/api/tasks/pause-all` | — | `{"ok":true}` |
| POST | `/api/tasks/resume-all` | — | `{"ok":true}` |
| DELETE | `/api/tasks/completed` | — | `{"cleared":N}` |
| GET | `/api/settings` | — | `{"settings":{...},"restartRequired":false}` |
| PATCH | `/api/settings` | partial settings JSON | `{"settings":{...},"restartRequired":bool}` |
| GET | `/api/engine` | — | `{"status":"ready\|stopped\|unavailable","version":"1.37.0","rpcPort":16800,"pid":123}` |
| POST | `/api/engine/restart` | — | `{"status":"ready"}` |
| GET | `/api/trackers` | — | `{"trackers":["udp://..."]}` |
| POST | `/api/trackers` | `{"trackers":[...]}` or `{"url":"https://..."}` | `{"trackers":[...]}` |
| GET | `/api/notifications` | `?unread=1` | `{"notifications":[Notification...],"unread":N}` |
| POST | `/api/notifications/read` | `{"id":1}` or `{"all":true}` | `{"unread":N}` |
| GET | `/api/events` | SSE stream | `event: tasks` / `event: stats` every 1 s while connected |
| POST | `/rpc` | JSON-RPC 2.0 request | JSON-RPC response |
| GET | `/` | — | JSON info message pointing at the BloodUI desktop app |

### Task JSON

```json
{
  "id": "a1b2c3d4e5f60718",
  "gid": "a1b2c3d4e5f60718",
  "name": "ubuntu.iso",
  "type": "http",
  "status": "downloading",
  "progress": 42.5,
  "totalBytes": 5800000000,
  "downloadedBytes": 2465000000,
  "downloadSpeed": 10485760,
  "uploadSpeed": 0,
  "etaSeconds": 318,
  "saveDir": "/home/user/Downloads",
  "uris": ["https://example.com/ubuntu.iso"],
  "fileCount": 1,
  "connections": 8,
  "seeds": 0,
  "infoHash": null,
  "errorMessage": null,
  "errorCode": null,
  "createdAt": 1766000000000,
  "updatedAt": 1766000040000,
  "finishedAt": null
}
```

### JSON-RPC methods

`POST /rpc` with `{"jsonrpc":"2.0","id":<any>,"method":"<name>","params":[...]}`:

| Method | Params | Result |
|---|---|---|
| `query:listTasks` | `[]` | `[Task...]` |
| `query:getTask` | `[id]` | `Task` |
| `query:getStats` | `[]` | stats object |
| `query:getEngineStatus` | `[]` | engine object |
| `query:getSettings` | `[]` | settings object |
| `command:createTask` | `[{uris, dir?, paused?}]` | `Task` |
| `command:pauseTask` | `[id]` | `Task` |
| `command:resumeTask` | `[id]` | `Task` |
| `command:removeTask` | `[id, {deleteFiles?}]` | `{"removed":true}` |
| `command:pauseAllTasks` | `[]` | `{"ok":true}` |
| `command:resumeAllTasks` | `[]` | `{"ok":true}` |
| `command:updateSettings` | `[partialSettings]` | `{"settings":...,"restartRequired":bool}` |
| `command:clearCompleted` | `[]` | `{"cleared":N}` |

Errors follow JSON-RPC: `{"error":{"code":-32601,"message":"Method not found"}}`;
application errors map to `-32000` + `data.code`/`data.message`.

## Native desktop UI (`motrix-ui`, BloodUI)

The desktop app is a BloodUI (`bloodui` GPUI-style) native window. It runs the
same `motrix-core` and polls the engine/task/notification data every 400 ms.

Views (enum `motrix.ui.state.View`):

- **Dashboard** (`nav:dashboard`) — cards for Engine (status + aria2 version),
  Download limit, Upload limit, Active tasks, current Download/Upload speed,
  Transfer total, History counts, and the five most recent tasks.
- **Downloads** (`nav:downloads`) — filter tabs All / Active / Completed /
  Error, Pause all, Resume all, Clear completed, and task rows with name,
  progress bar, size, speed, ETA, status pill, and Pause/Resume/Retry/Remove
  actions. Scrolling advances through the list.
- **Trackers** (`nav:trackers`) — tracker count, Add tracker (inline input),
  Sync list (downloads the default list), and a Remove button per tracker.
- **Notifications** (`nav:notifications`) — recent completion/error records
  with an unread badge in the sidebar and Mark all read.
- **Settings** (`nav:settings`) — click a value to edit it; Enter saves (via
  `settings.set_key` + `apply_global_options`), Esc cancels. Covers General,
  Downloads, BitTorrent and Network keys.
- **Add-task dialog** (`+ New Download`, `open-add`) — URL/magnet input,
  save folder (default save dir), Add paused toggle, Cancel / Download.
- Sidebar: Motrix title, navigation with unread badge, engine status line,
  light/dark theme toggle. Theme choice is persisted in `app.theme`.

Element ids (stable for tests and click routing): `nav:*`, `open-add`,
`add-cancel`, `add-submit`, `add-paused`, `filter:*`, `edit:<space>.<key>`,
`act:<verb>:<task id>`, `act:tracker-remove:<url>`, `tracker-open`,
`tracker-submit`, `tracker-cancel`, `act:trackers-update`,
`act:notifications-read`, `act:engine-restart`, `theme-toggle`.

Keyboard: Esc closes the dialog/edit, Enter submits the active input, typing
edits the active field, Backspace deletes.

The UI is tested headlessly with `bloodui.TestAppContext` (render all views,
assert text/hitboxes, simulate navigation clicks). A real window requires a
Blood `ui` build with Wayland/XCB/xkbcommon headers; the prebuilt toolchain
used in CI sandboxes is built without them, so window opening is verified on a
machine with those headers.

Screenshots for comparison live in `spec/assets/screenshots/` (upstream
Motrix light and dark: dashboard, downloads, settings).

## Browser UI — not ported

The upstream React renderer and the embedded web page are intentionally not
ported: the BloodUI desktop app replaces them. `motrix serve` exposes only
the HTTP API and JSON-RPC endpoint (`GET /` returns a JSON info message).

## Additional HTTP API endpoints

| Method | Path | Purpose |
|---|---|---|
| POST | `/api/torrents/create` | `{path, output?, announce?, pieceLength?}` → torrent outcome |
| GET | `/api/legacy` | detect legacy profile; POST `/api/legacy/import` `{root}` imports |
| GET | `/api/media` | yt-dlp/ffmpeg detection; POST `/api/media/resolve` `{url}` |
| GET | `/api/geoip` | `?ip=` → lookup; otherwise DB status; POST `/api/geoip/update` refreshes |
| GET | `/api/nat` | NAT mapping status |
| GET | `/api/update` | update check; POST `/api/update/download` `{url, sha256?, output?}` |
| POST | `/api/pair/start` | `{client}` → `{code, expiresAt}` (public); approve/exchange under `/api/pair/*` |
| GET/POST | `/api/plugins` | list / `{action: install|remove|enable|disable, path?, id?}` |
| GET | `/api/i18n/{lang}` | translations JSON for a locale |
| GET | `/api/desktop` | autostart/handler status; POST `/api/desktop/autostart` `{enabled, binary?}` |
| POST | `/api/bridge/pair` | bridge token; `/sniff` `{url, title}`; GET `/detected`; POST `/poll` |

## Additional CLI commands

```
motrix torrent-create <path> [--output FILE] [--announce URL] [--piece-length BYTES]
motrix legacy detect | import [--root DIR]
motrix media tools | resolve <url> | download <url> [--dir DIR]
motrix geoip status | update | lookup <ip>
motrix nat status
motrix update check | download [--output FILE]
motrix pair code [--client NAME] | list | approve <code> | token <code> | show-token
motrix plugins list | install <plugin.json> | remove <id> | enable <id> | disable <id>
motrix i18n list | get <lang> <key> | json <lang>
motrix desktop status | autostart on|off | register-handler | uris ...
```

## Exit statuses and signals

- `SIGINT`/`SIGTERM` in `serve`/`ui`: stop the engine gracefully (save
  session), close DB, exit 0.
- Bounded shutdown: if aria2 does not exit within 5 s, send SIGKILL.
