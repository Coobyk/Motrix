# Motrix → Blood port specification

## Source

- Upstream: <https://github.com/agalwood/Motrix> ("Motrix Turbo", Motrix v2)
- Analysed revision: `c96ed0e0d2d16d445268cef91838f86d7e0206ef` (v2.7.2, 2026-12-24)
- Revision is preserved in this repository's history and on the `upstream`
  remote (the initial commit on `main` is the upstream snapshot).
- Local analysis checkout: `/tmp/motrix-src` (not part of the deliverable).

## License classification

**Open source, compatible terms.** `LICENSE` is MIT (`Copyright 2018-present
Dr_rOot`). The repository notes that some bundled third-party assets are not
MIT; see `THIRD_PARTY_NOTICES.md` and `THIRD_PARTY_LICENSES/`. The port keeps
the MIT licence and attribution and does not redistribute non-MIT assets
(see [11-assets.md](11-assets.md)). The original's own product screenshots
(`screenshots/*-en-*.webp`) are used in this spec as UI reference; they are
redistributed only under the MIT project's terms with attribution.

## Scope of the rewrite

Motrix is an Electron desktop app plus a headless Node server, a React
renderer, and a bundled aria2 engine. This port rebuilds it as a single
Blood workspace (`blood/`) that replaces Electron and the React renderer while
keeping the same product model:

- **aria2 remains the download engine.** Like Motrix, the app supervises an
  `aria2c` process over JSON-RPC (HTTP). Blood implements the engine manager,
  task model, queue, persistence, API, CLI and UI.
- **Desktop UI** is a native Blood window (`pkg/ui`); the **headless server**
  ships a browser UI (Motrix Server mode). Both share `motrix-core`.
- **Full user-facing parity is the target** for the download-manager core.
  Features explicitly not ported are listed in
  [02-features.md](02-features.md#out-of-scope) and tracked in `PARITY.md`.

## Document map

| File | Contents |
|---|---|
| [01-overview.md](01-overview.md) | Problem, users, goals, non-goals |
| [02-features.md](02-features.md) | Feature matrix, inputs, outputs, errors, priority |
| [03-architecture.md](03-architecture.md) | Modules, data flow, state, dependencies |
| [04-data-and-formats.md](04-data-and-formats.md) | Settings, database, session, aria2 options, formats |
| [05-interfaces.md](05-interfaces.md) | CLI, HTTP API, JSON-RPC, UI screens |
| [06-user-flows.md](06-user-flows.md) | Step-by-step journeys with screenshot references |
| [07-behavior-and-edge-cases.md](07-behavior-and-edge-cases.md) | Validation, errors, limits, concurrency |
| [08-nonfunctional.md](08-nonfunctional.md) | Performance, security, platforms, accessibility |
| [09-build-and-install.md](09-build-and-install.md) | Original build, Blood build and install |
| [10-parity-test-plan.md](10-parity-test-plan.md) | Concrete verification checks |
| [11-assets.md](11-assets.md) | Asset inventory and redistribution status |

## Glossary

- **Engine** — the bundled `aria2c` daemon controlled over JSON-RPC.
- **Task** — a user-visible download. Each task maps to an aria2 GID.
- **GID** — aria2's 16-hex-character download identifier.
- **MDXP** — Motrix Download eXchange Protocol, JSON-RPC 2.0 between Motrix
  and CLI/extension clients.
- **RPC** — aria2's JSON-RPC interface (`POST /jsonrpc`), protected by
  `--rpc-secret`.
- **BT / magnet** — BitTorrent and magnet-link downloads.
- **Seed** — continuing to upload a completed torrent.

## Open questions and assumptions

- The upstream `@motrix/cli` is a separate repository and is not present in
  this source tree; its command surface is taken from the upstream README
  (`motrix add|list|watch|pair`). The port uses the same words for its own
  CLI.
- The exact MDXP method catalogue lives in the separate `@motrix/mdxp`
  package; the port exposes a compatible subset of the channel names seen in
  `src/shared/protocol/*` and documents it in
  [05-interfaces.md](05-interfaces.md).
- Some feature behaviour is only observable in the Electron runtime (window
  chrome, tray, native menus, extension bridge). These are marked
  **not ported** rather than inferred.
- The upstream repo is 2,400+ source files; this port targets the core
  download-manager product, not the plugin marketplace, media pipeline, NAT
  or extension ecosystem.
