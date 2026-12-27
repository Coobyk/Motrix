# 04 — Data, formats and defaults

## State directory

`MOTRIX_HOME` overrides the state directory. Default: `$XDG_CONFIG_HOME/Motrix`
(`~/.config/Motrix`).

| File | Purpose |
|---|---|
| `settings.json` | All settings (schema below). Atomic write (temp file + rename), `.bak` on read failure. |
| `motrix.db` (+ `-wal`, `-shm`) | SQLite task database, history, notifications, key/value store. |
| `aria2.session` | aria2 session (URIs/options of unfinished downloads). |
| `aria2.conf` | aria2 base config, written by the app from settings. |
| `aria2.db` | aria2 SQLite persistence (optional, when the aria2 build supports it). |
| `dht.dat`, `dht6.dat` | DHT state (aria2). |
| `engine.lock` | PID/ownership record for the engine supervisor. |
| `logs/` | Optional engine log. |

Downloaded files go to `app.defaultSaveDir` (default `~/Downloads`) unless the
task specifies a different directory.

## `settings.json`

Defaults and bounds mirror Motrix 2.7.2 (`src/shared/schemas/app-settings.ts`,
`engine-settings.ts`).

```jsonc
{
  "version": 1,
  "app": {
    "defaultSaveDir": "~/Downloads",
    "theme": "system",              // system | light | dark
    "language": "en",               // en | zh-CN | system
    "launchAtStartup": false,
    "minimizeToTray": false,
    "notifyOnComplete": true,
    "notifyOnError": true,
    "autofillClipboardLinks": true,
    "downloadsOpeningView": "all",  // all | active | completed | error
    "fileDeletionMode": "trash",    // trash | permanent
    "byteUnitSystem": "binary"      // binary | decimal
  },
  "engine": {
    "rpcPort": 16800,               // 1024..65535
    "rpcSecret": "<random 32 hex>", // generated on first run
    "listenPort": 21301,            // BT listen port
    "dhtListenPort": 26701,
    "dhtEnabled": true,
    "performanceProfile": "auto",   // auto | balanced | speed | low
    "maxConcurrentDownloads": 10,   // 1..200
    "maxConnectionPerServer": 64,   // 1..64
    "split": 16,                    // 1..128
    "minSplitSize": 1048576,        // 1 MiB..1 GiB
    "userAgent": "Motrix/2.7.2 (Blood)",
    "connectTimeout": 30,           // seconds
    "socketTimeout": 30,
    "maxTries": 5,
    "retryWait": 10,
    "lowestSpeedLimit": 0,
    "btMaxPeers": 128,              // 1..1000
    "seedRatio": 1.0,               // 0..100
    "seedTime": 60,                 // minutes, 0..525600
    "fileAllocation": "none",       // none | prealloc | trunc | falloc
    "remoteTime": false,
    "diskCache": 0,
    "sessionSaveInterval": 15,      // seconds
    "maxOverallDownloadLimit": 0,   // bytes/s, 0 = unlimited
    "maxOverallUploadLimit": 0,
    "proxy": ""                     // aria2 all-proxy value, "" disables
  },
  "web": {
    "bind": "127.0.0.1:8080",
    "token": ""                     // optional bearer token for /api/*
  }
}
```

Rules:

- Unknown keys in a PATCH are rejected with `SETTINGS_INVALID`.
- Numeric bounds are validated; values out of range → 400 `SETTINGS_INVALID`.
- Stock aria2 caps `max-connection-per-server` at 16, so the launch
  configuration clamps the setting's 1–64 range to 16 (upstream's aria2 fork
  allowed 64).
- `rpcSecret` is never returned in full by the API; the settings API returns
  `"••••…"` (masked) unless the caller is local and asks for details.
- Invalid `defaultSaveDir` (not absolute, does not exist / not writable) →
  400.
- Settings that require an engine restart: `rpcPort`, `rpcSecret`,
  `listenPort`, `dhtListenPort`, `dhtEnabled`. The response includes
  `"restartRequired": true` when one of these changed.

## SQLite schema

```sql
CREATE TABLE IF NOT EXISTS tasks (
  id TEXT PRIMARY KEY,             -- 16 hex chars, also the aria2 GID
  gid TEXT,                        -- active aria2 GID (may change on retry)
  name TEXT NOT NULL DEFAULT '',
  type TEXT NOT NULL DEFAULT 'http',      -- http | ftp | bt | magnet | metalink
  status TEXT NOT NULL DEFAULT 'queued',
  progress REAL NOT NULL DEFAULT 0,
  total_bytes INTEGER NOT NULL DEFAULT 0,
  downloaded_bytes INTEGER NOT NULL DEFAULT 0,
  upload_speed INTEGER NOT NULL DEFAULT 0,
  download_speed INTEGER NOT NULL DEFAULT 0,
  eta_seconds INTEGER NOT NULL DEFAULT 0,
  save_dir TEXT NOT NULL DEFAULT '',
  uris TEXT NOT NULL DEFAULT '[]',        -- JSON array
  options TEXT NOT NULL DEFAULT '{}',     -- JSON: referer, userAgent, headers, limits
  file_count INTEGER NOT NULL DEFAULT 0,
  connections INTEGER NOT NULL DEFAULT 0,
  seeds INTEGER NOT NULL DEFAULT 0,
  info_hash TEXT,
  error_message TEXT,
  error_code INTEGER,
  created_at INTEGER NOT NULL,            -- unix ms
  updated_at INTEGER NOT NULL,
  finished_at INTEGER
);
CREATE INDEX IF NOT EXISTS tasks_status ON tasks(status);
CREATE TABLE IF NOT EXISTS notifications (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kind TEXT NOT NULL,              -- completed | error | info
  title TEXT NOT NULL,
  body TEXT NOT NULL DEFAULT '',
  task_id TEXT,
  created_at INTEGER NOT NULL,
  read INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS kv (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);
```

`tasks.uris`, `tasks.options` are JSON-encoded. History is the set of rows
with status `completed`/`error`/`removed`; clearing history removes
`completed` rows.

Session restoration on start:

1. Load tasks with status in (`downloading`, `paused`, `queued`,
   `fetching_metadata`, `seeding`).
2. Probe aria2 for each GID. If aria2 already resumed it from
   `aria2.session`, re-bind the GID.
3. Otherwise re-add the task from the saved URIs/options (paused if it was
   paused) and adopt the new GID.
4. Completed/error tasks stay as history.

## aria2 launch options

Produced from `engine` settings (mirrors `src/core/engine/aria2/aria2-config-builder.ts`):

```
--enable-rpc=true
--rpc-listen-all=false
--rpc-listen-port=<rpcPort>
--rpc-secret=<rpcSecret>
--rpc-allow-origin-all=true
--dir=<defaultSaveDir>
--continue=true
--auto-save-interval=10
--save-session=<home>/aria2.session
--save-session-interval=<sessionSaveInterval>
--max-concurrent-downloads=<n>
--max-connection-per-server=<n>
--split=<n>
--min-split-size=<bytes>
--max-overall-download-limit=<n>
--max-overall-upload-limit=<n>
--max-tries=<n>
--retry-wait=<n>
--connect-timeout=<n>
--timeout=<n>
--lowest-speed-limit=<n>
--user-agent=<str>
--file-allocation=<mode>
--remote-time=<true|false>
--disk-cache=<bytes>
--seed-ratio=<r>
--seed-time=<minutes>
--bt-max-peers=<n>
--enable-dht=<true|false>
--dht-listen-port=<n>
--listen-port=<n>
--check-certificate=true
--allow-piece-length-change=true
--bt-detach-seed-only=true
--bt-hash-check-seed=true
--max-file-not-found=10
--enable-http-keep-alive=true
--content-disposition-default-utf8=true
--summary-interval=0
--console-log-level=notice
--quiet=true
[--input-file=<home>/aria2.session]   (only when the file exists)
[--all-proxy=<proxy>]
[--bt-tracker=<comma-separated list>]
```

## Formatting conventions

- Progress: percentage 0-100, one decimal (e.g. `42.5`).
- Bytes: integer bytes; UI formats with binary units (`1024` → `1.0 KiB`,
  Motrix default; decimal units optional via `byteUnitSystem`).
- Speed: bytes/second.
- ETA: seconds (0 when unknown/complete).
- Timestamps: Unix milliseconds in the API and DB.
- IDs: 16 lowercase hex characters (GID-compatible).
- Task status names are the strings listed in 02-features (F17).

## Error codes

API errors use HTTP status + JSON `{"error": {"code": "...", "message": "..."}}`:

| Code | HTTP | Meaning |
|---|---|---|
| `TASK_SOURCE_INVALID` | 400 | Missing/unsupported/unsafe source URI |
| `TASK_NOT_FOUND` | 404 | Unknown task id |
| `TASK_INVALID_STATE` | 409 | Action not allowed for current status |
| `SETTINGS_INVALID` | 400 | Unknown key or invalid value |
| `ENGINE_UNAVAILABLE` | 503 | aria2 not installed or not running |
| `ENGINE_ERROR` | 502 | aria2 RPC returned an error |
| `PORT_CONFLICT` | 409 | RPC/web port already in use |
| `TORRENT_INVALID` | 400 | Bad torrent upload |
| `UNAUTHORIZED` | 401 | Web token required / wrong |
| `NOT_FOUND` | 404 | Unknown route |


## Feature settings (Blood port)

`settings.json` adds these sections (all defaulted and validated):

```json
{
  "app": { "dashboardTiles": "engine,speed,upload,download,active,transfer" },
  "geoip": { "enabled": true, "source": "loyalsoldier", "customUrl": "", "databasePath": "", "autoUpdate": false },
  "nat": { "enabled": false, "provider": "natpmp", "gateway": "" },
  "media": { "enabled": true, "ytdlpPath": "yt-dlp", "ffmpegPath": "ffmpeg", "preferredFormat": "best" },
  "update": { "enabled": false, "channel": "stable", "manifestUrl": "" },
  "plugins": { "enabled": true, "allowShell": false }
}
```

`app.language` accepts the 20 supported locales (`en`, `zh-CN`, `zh-TW`, `ja`,
`ko`, `de`, `fr`, `es`, `pt-BR`, `ru`, `it`, `nl`, `pl`, `tr`, `uk`, `vi`,
`id`, `th`, `ar`, `fa`) or `system`.

Plugin manifests live in `$MOTRIX_HOME/plugins/<id>.json`:

```json
{ "id": "my-hook", "name": "My Hook", "version": "1.0.0", "description": "",
  "command": "/path/to/hook", "onAdded": false, "onCompleted": true, "onError": true, "enabled": true }
```
