# 07 — Behaviour and edge cases

## Input validation

- **URLs**: trim whitespace; skip blank lines; comments (`#...`) accepted in
  multiline input and skipped. Schemes allowed: `http`, `https`, `ftp`, `ftps`,
  `sftp`, `magnet`, `metalink`. Anything else → `TASK_SOURCE_INVALID`
  (HTTP 400) with message `Unsupported source: <uri>`.
- A URI longer than 8192 characters → 400.
- A task needs at least one URI or one torrent; otherwise 400
  `A download needs a URL, magnet link or torrent file`.
- `dir` (save dir) must be an absolute path; created if missing when
  writable; failure → 400 with the OS error.
- Torrent bytes must parse; an invalid torrent → 400 `TORRENT_INVALID`.
- `seedRatio` 0..100, `seedTime` 0..525600 minutes, ports 1024..65535,
  `maxConcurrentDownloads` 1..200.

## Task state machine

```
queued ──start──> downloading ──done──> completed
   │                  │  │
   │                  │  └─(bt)──> seeding ──done──> completed
   │                  ├─pause──> paused ──resume──> queued/downloading
   │                  └─error──> error ──retry──> queued
   └─remove──> (deleted from list)
```

- Invalid transitions return 409 `TASK_INVALID_STATE` (e.g. pausing a
  completed task is a no-op returning the task, not an error).
- "Remove" on an active task force-removes it from aria2 before deleting the
  row. Removing an already removed task → 404.
- Retrying a task re-adds it with the same URIs/options and resets progress,
  keeping the same task id and assigning a new GID.

## Status mapping from aria2

| aria2 status | Task status |
|---|---|
| `active` | `downloading` (BT with 100% and seeding → `seeding`) |
| `waiting` | `queued` |
| `paused` | `paused` |
| `complete` | `completed` (or `seeding` while BT upload continues) |
| `removed` | removed from list |
| `error` | `error` (with `errorCode` / `errorMessage`) |

- Progress = `completedLength / totalLength * 100`; if `totalLength == 0`
  (metadata unknown) progress is 0.
- ETA = remaining bytes / download speed (0 when speed is 0).
- Name: take aria2 `bittorrent.info.name` for BT, otherwise the basename of
  the first file path, otherwise the last URL path segment, otherwise the
  hostname.

## Concurrency

- `maxConcurrentDownloads` is enforced by aria2; the Nth+ task stays
  `queued` (aria2 `waiting`).
- Poller merges by GID; only one poll loop per process.
- `POST /api/tasks` for the same URI (exact match, non-terminal task) returns
  the existing task with status 200 (no duplicate) unless `"force": true`.
- Two processes racing for the engine: lock file ensures one starter; the
  other waits up to 10 s for the RPC port.

## File naming and collisions

- If the target file exists:
  - HTTP with `.aria2` control file present → resume.
  - HTTP without control file → aria2 renames to `name.1.ext` (its default
    auto-rename) unless `allow-overwrite` is set (not exposed by default).
- Paths longer than 4096 bytes → 400 `Path too long`.
- Deleting files on remove uses the task's save dir + file list; failures to
  delete are reported in the response message but do not block removing the
  task from the list.

## Speed limits

- Setting `maxOverallDownloadLimit` / `maxOverallUploadLimit` applies to
  aria2 via `aria2.changeGlobalOption` immediately.
- Setting a limit to 0 means unlimited.
- Per-task limits (`max-download-limit`, `max-upload-limit`) are applied when
  the task is created or via `aria2.changeOption` when changed.

## Engine failures

- aria2 process exits: status `reconnecting`, up to 5 restarts with
  exponential backoff (0.5, 1, 2, 4, 8 s); after that `unavailable` until the
  user clicks Restart or restarts the app.
- RPC call fails with timeout (5 s): one retry, then the same recovery path.
- Port conflict at startup: if the port is busy with a *non-aria2* process,
  fail with `PORT_CONFLICT`; if an aria2 with the expected secret answers,
  adopt it (CLI/server sharing one engine).

## API edge cases

- Unknown JSON body → 400 `Invalid JSON body`.
- Missing path params / unknown id → 404.
- `POST /api/tasks` with `"paused": true` creates the task paused
  (`aria2.addUri(..., {pause:"true"})`).
- `GET /api/tasks?status=active` matches `queued|downloading|seeding`,
  `completed` matches `completed`, `error` matches `error`.
- SSE clients that disconnect are pruned; the poll loop keeps running.
- `PATCH /api/settings` applies only provided fields; a partial object is
  deep-merged.

## UI edge cases

- Empty list: centred "No downloads yet" with background artwork.
- Long names ellipsize with a title tooltip.
- Progress bar is clamped to 0..100; unknown size shows "—".
- Dark theme respects `prefers-color-scheme` when theme is `system`.
- Buttons disable while an action is in flight; errors surface in a toast.
- Mobile/narrow layout: sidebar collapses, columns shrink, add button stays
  reachable (minimum width 360 px).
