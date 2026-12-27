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

## HTTP API (headless server / web UI)

Base URL default `http://127.0.0.1:8080`. JSON bodies, `Content-Type:
application/json`. If `web.token` is set, requests to `/api/*` need
`Authorization: Bearer <token>` (the web UI adds it from its own session;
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
| GET | `/` and `/assets/*` | — | Web UI (HTML/CSS/JS) |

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

## Web UI

Screens (routes in the single-page app, hash routes):

- `#/dashboard` — stat cards: Engine (status + aria2 version), Speed limit,
  Upload, Download, Active tasks (downloading/waiting/seeding counts),
  Transfer (today's total), and recent activity.
- `#/downloads` — title `Downloads` with status dropdown (All, Active,
  Completed, Error), search field, add button, task rows with name, size,
  progress bar, remaining, status, actions (pause/resume/remove/retry/open
  detail), bulk selection toolbar, empty state.
- `#/trackers` — tracker list with add/remove and a "Sync list" button that
  fetches the default tracker list.
- `#/settings` — sections General, Appearance, Downloads, BitTorrent,
  Network, Advanced with the keys from 04-data-and-formats; save/reset.
- `#/notifications` — list of in-app notifications with mark-all-read.
- Add-task dialog (global `+`): textarea for URLs (one per line), torrent
  file picker (in the desktop native UI), save directory, pause-on-add,
  advanced options (referer, user-agent, headers).
- Task detail drawer: files, URIs, peers/connections, speed, error.
- Light and dark themes; sidebar with Dashboard, Downloads, Trackers,
  Notifications, Settings; bottom status bar with aggregate speeds and
  engine status; responsive down to ~640 px.

Screenshots for comparison live in `spec/assets/screenshots/` (upstream
Motrix light and dark: dashboard, downloads, settings).

## Native UI (`pkg/ui`)

One window (1024×720 default), same left sidebar and three primary screens
(Dashboard, Downloads, Settings), add-task dialog, per-row pause/resume/remove
buttons, engine-status footer. It runs the same `motrix-core` in-process.

## Exit statuses and signals

- `SIGINT`/`SIGTERM` in `serve`/`ui`: stop the engine gracefully (save
  session), close DB, exit 0.
- Bounded shutdown: if aria2 does not exit within 5 s, send SIGKILL.
