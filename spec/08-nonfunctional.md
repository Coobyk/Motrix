# 08 — Non-functional requirements

## Performance

- Task list API response under 50 ms for 1,000 tasks (SQLite indexed).
- UI update cost: one poll/second; DOM diff updates only changed rows.
- Memory: < 50 MB for the Blood process (excluding aria2) with 1,000 tasks.
- Engine start: aria2 ready within 2 s on a local SSD; the UI shows a
  "starting" state meanwhile.
- `motrix list` CLI completes in < 200 ms when the engine is already running.

## Reliability

- Atomic settings writes; SQLite WAL with busy timeout; the db survives a
  kill -9.
- Session saved every `sessionSaveInterval` seconds and on shutdown.
- Engine supervisor restarts crashed aria2 with bounded backoff.
- All API errors are structured JSON; no stack traces in responses.

## Security

- aria2 RPC binds to `127.0.0.1` and requires the generated `rpcSecret`
  (`--rpc-secret`); the secret is passed as an RPC token on every call.
- The web server binds `127.0.0.1` by default. Setting a non-loopback bind
  requires a non-empty `web.token`; otherwise startup refuses with a warning.
- `POST /api/tasks` never accepts local `file://` URIs. Torrent uploads are
  size-limited (16 MiB).
- JSON escaping in API responses and HTML escaping in any rendered text; no `innerHTML` with
  untrusted data.
- No secrets (tokens, rpcSecret) are written to logs; settings API masks
  `rpcSecret` and `web.token`.

## Accessibility

- Keyboard: focus ring on all controls; Enter submits dialogs; Escape closes
  them; sidebar links reachable by Tab.
- Contrast: WCAG AA for text in both themes.
- Buttons/links have `aria-label`s; status pills include a text label (not
  colour only).

## Platforms

- **Primary target:** Linux x86_64 (developed and verified in this port).
- Paths use XDG (`$XDG_CONFIG_HOME/Motrix`), and `MOTRIX_HOME` overrides.
- Windows/macOS builds are not produced by this port; the Blood code avoids
  platform-specific shell commands except `aria2c` resolution on PATH and
  `rm` for delete-files fallback (with std Fs removal where possible).

## Offline behaviour

- With no network, the app still starts; existing tasks error with aria2's
  message; the UI shows the error state; settings still work.
- Tracker list update failure keeps the previous list and reports the error.

## Internationalisation

- Embedded strings support `en` and `zh-CN` for the primary UI labels.
  The server returns `Accept-Language`-independent data; the UI picks the
  language from settings.

## Logging

- Engine supervision events and errors go to stderr (and `logs/engine.log`
  when enabled). Task transitions are recorded in the DB (`updated_at`).
