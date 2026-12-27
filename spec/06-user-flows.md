# 06 — User flows

Screenshots referenced below are the upstream Motrix 2.7.2 captures in
`spec/assets/screenshots/` (EN, light; matching dark files exist).

## U1 — First launch

1. App creates `MOTRIX_HOME` (`settings.json` with defaults, fresh
   `rpcSecret`), opens SQLite, starts `aria2c`, waits for RPC readiness.
2. Window/UI shows the **Dashboard**; status bar shows `Engine ready` and
   `aria2 v1.37.0` (or an error banner if aria2 is missing).
3. Empty state on Downloads: "No downloads yet / Press + to add one".

Reference: `motrix-dashboard-en-light.webp`, `motrix-downloads-en-light.webp`.

## U2 — Add a URL

1. User clicks `+` (or CLI `motrix add URL`).
2. Dialog asks for URLs (one per line), optional save dir, options.
3. Submit → `POST /api/tasks` → task appears at top of Downloads with
   `queued` → `downloading`; progress, size, speed, remaining update at 1 Hz.
4. When complete: status `Completed`, in-app notification created, speed
   stops, task remains in list (All/Completed).
5. File lands at `<saveDir>/<name>`; if a file already exists aria2 resumes
   or renames as configured.

## U3 — Pause / resume / remove

1. Row action **Pause** → status `Paused`, speed 0, progress kept.
2. Row action **Resume** → `downloading` again (aria2 unpause); task resumes
   from the partial file.
3. Row action **Remove** → confirm; task leaves the list; `deleteFiles`
   optionally deletes the partial/finished file. If the task is active it is
   force-removed from aria2 first.

## U4 — Burst / bulk actions

1. Select multiple rows (checkbox) → toolbar: Pause, Resume, Remove.
2. Pause All / Resume All from the toolbar menu map to aria2
   `pauseAll`/`unpauseAll`.
3. Clear Completed removes completed rows from history (files untouched).

## U5 — Magnet link

1. Paste a magnet URI in the add dialog (or `motrix add 'magnet:?...'`).
2. Task status `fetching_metadata`, name placeholder = truncated magnet.
3. aria2 resolves metadata; task name becomes the torrent name; status
   `downloading` (or `metadata_ready` when file selection is enabled).
4. When BT file selection is enabled, the task detail shows the files and
   lets the user select; confirming applies `select-file`.

## U6 — Settings

1. Sidebar → Settings → General (save dir, theme, language, notifications).
2. Change `defaultSaveDir`; subsequent downloads use it. Change `Theme` →
   UI switches immediately.
3. Settings → Downloads: concurrency, per-server connections, split, timeouts,
   allocation, performance profile; Save applies live where possible and
   reports "Restart required" for engine ports/secret.
4. Settings → BitTorrent: listen/DHT ports, DHT toggle, seed ratio/time,
   peer limit, tracker list.
5. Settings → Advanced: rpc port/secret, proxy, web bind/token.

Reference: `motrix-settings-en-light.webp`.

## U7 — Tracker list

1. Sidebar → Trackers shows the active list and source.
2. "Update list" fetches the default tracker list (bundled/remote), saves it
   in settings and applies `--bt-tracker` to new downloads / live option.
3. Add a custom tracker URL; remove entries.

## U8 — Restart restore

1. Quit the app while a download is active (or kill it).
2. Restart: aria2 loads `aria2.session`; tasks with active/paused/queued
   status are re-bound to their GIDs; progress continues from the partial
   file.
3. Completed/error history is still present in the list.

## U9 — Server mode

1. `motrix serve` starts the HTTP API on `127.0.0.1:8080` plus the engine (no browser UI).
2. Browse to the UI: the same Dashboard/Downloads/Settings screens operate
   through the HTTP API.
3. `MOTRIX_HOME` is preserved across restarts; downloads continue.

## U10 — CLI watch

1. `motrix watch --json` prints one JSON object per second per active task.
2. Exits when no active tasks remain (unless `--follow`).
3. `motrix add URL && motrix list` works without the UI open.
