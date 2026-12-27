# 03 — Architecture

## Upstream (Motrix 2.7.2) at a glance

```
src/
  main/     Electron main process: windows, tray, menus, IPC, CLI service
  preload/  context bridge for the renderer
  renderer/ React UI (routes: dashboard, downloads, settings, trackers,
            plugins, notifications, bt, migration)
  server/   Headless Fastify server (web UI, /rpc/:channel, /mdxp, /api/*)
  core/     Shared logic: engine/aria2 adapter, task lifecycle, session,
            settings, download segmenter, plugin host, media, geoip, nat,
            tracker, proxy, legacy import, notifications, i18n
  shared/   zod schemas, types, protocol constants, locales, lib
```

Key upstream design points that the port preserves:

1. **aria2 is the engine.** The app writes an aria2 config, spawns `aria2c`
   with `--enable-rpc`, and drives it over JSON-RPC 2.0
   (`aria2.addUri`, `aria2.tellActive`, `aria2.pause`, `aria2.changeOption`,
   `aria2.getGlobalStat`, ...).
2. **aria2 state is not the source of truth for task metadata.** Motrix keeps
   its own task records (status, name, type, timestamps, errors) and maps
   aria2 GIDs to them.
3. **Persistent session.** Settings JSON + SQLite task database + aria2
   session file. On restart, unfinished tasks are re-attached/restored and
   completed history is preserved.
4. **One core for desktop and server.** The renderer and web UI are two
   frontends over the same command/query surface; the port has the same
   split (native BloodUI desktop app over `motrix-core`; headless API server).
5. **Settings live in one schema** with defaults and bounds.

## Port architecture (Blood workspace `blood/`)

```
workspace.blood
packages/
  motrix-core/      library, no UI
    settings.blood  settings schema, defaults, validation, save/load
    paths.blood     state directory layout (MOTRIX_HOME)
    db.blood        sqlite: tasks, history, notifications, kv
    aria2.blood     aria2c process supervisor + JSON-RPC client + launch config
    tasks.blood     task model: create/list/pause/resume/remove/retry + sync
    queue.blood     concurrency + ordering + per-task options
    trackers.blood  tracker list load/save/apply
    stats.blood     counters, speed sampling, history
    notify.blood    in-app notification records
    validate.blood  URI / settings / path validation and error codes
    timeutil.blood  timestamps
  motrix-cli/       the `motrix` binary: CLI + `serve`
  motrix-server/    HTTP API, JSON-RPC (headless server mode)
  motrix-ui/        Native desktop UI built with BloodUI (bloodui.GPUI-style)
```

### Data flow

```
CLI / native BloodUI / HTTP API
        |  (direct calls or HTTP)
        v
   motrix-core.tasks  --->  motrix-core.aria2 (JSON-RPC over 127.0.0.1:16800)
        |                        |
        v                        v
   SQLite (tasks/history)     aria2c process
                                 |
                                 v
                       save dir + aria2.session + aria2.db
```

- The **engine supervisor** ensures exactly one aria2c runs per state dir
  (lock file + RPC probe on the configured port), restarts it after a crash
  (bounded backoff), and re-applies global settings on start.
- **Task sync** polls aria2 (`tellActive`, `tellWaiting`, `tellStopped`) every
  second while any client is attached, merges the result into SQLite task
  rows, and computes derived fields (progress, speeds, ETA, status).
- **Server mode** serves the JSON API from one process; the
  native UI runs the same core in-process and starts the engine on demand.
- **Settings changes** that affect the engine (`rpcPort`, limits, ports,
  concurrency, allocation, trackers, proxy) are applied live through
  `aria2.changeGlobalOption`; changes that require a restart are flagged in
  the settings response and applied on the next engine start.
- **Graceful shutdown** saves the aria2 session (`aria2.saveSession`) and
  stops the child.

### Concurrency and ownership

- One process owns the engine at a time (lock in `MOTRIX_HOME/engine.lock`).
  The CLI acquires it for the duration of a command if the server is not
  running; if a server (or desktop app) already owns the engine, the CLI
  talks to the existing RPC endpoint.
- SQLite runs in WAL mode with `busy_timeout`; writes are short transactions.
- Polling is single-flight per process; static reads are served from the last
  snapshot.

### Failure model

| Failure | Behaviour |
|---|---|
| `aria2c` missing on PATH | Engine status `unavailable`; API returns 503 with `ENGINE_UNAVAILABLE`; UI shows an error banner with the aria2 install hint. |
| `aria2c` exits unexpectedly | Supervisor marks `reconnecting`, restarts with backoff (0.5 s → 16 s max), reloads session, resyncs tasks. |
| RPC port busy | Engine start fails with `PORT_CONFLICT`; settings/engine page offers to change `rpcPort` (or auto-increments when the port was not manually configured and prints a warning). |
| Task creation while engine down | API returns 503; CLI waits up to 10 s for the engine, then fails with `ENGINE_UNAVAILABLE`. |
| Corrupt settings JSON | Keep a `.bak` copy, fall back to defaults, re-write on next save. |
| Corrupt SQLite | Move aside with `.corrupt-<ts>` suffix and restore tasks from the aria2 session where possible. |
