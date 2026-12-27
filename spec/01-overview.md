# 01 — Overview

## Problem

Motrix is a full-featured desktop download manager for HTTP, FTP, BitTorrent
and magnet links, built on the aria2 engine. Users want:

1. One place to paste URLs or magnet links and download them reliably.
2. Pause/resume, per-task inspection, queue control and bandwidth limits.
3. BitTorrent support: metadata resolution, per-file selection, seeding.
4. Preferences that persist across restarts, with download history.
5. A headless/server mode (HTTP API on a NAS) with the same core.
6. Scriptable control (CLI + JSON-RPC).

## Target users

- Desktop users downloading large files (ISO images, media, archives).
- Home-server / NAS users running the headless HTTP API.
- Automation users calling the CLI or JSON-RPC API.

## Product model

- **Tasks** have a status: `queued`, `fetching_metadata`, `metadata_ready`,
  `downloading`, `finalizing`, `seeding`, `paused`, `completed`, `error`,
  `removed`.
- **Engine** = supervised `aria2c` with RPC on `127.0.0.1:16800` (configurable).
- **Connections**: HTTP/FTP (possibly multi-source), BitTorrent, magnet,
  metalink.
- **Storage**: settings JSON, SQLite task database, aria2 session file,
  downloaded files in the configured save directory.

## Goals for the Blood port

1. All download-manager behaviour listed in [02-features.md](02-features.md).
2. Same settings semantics and defaults as Motrix 2.7.2.
3. Same download directory / session / restore semantics.
4. A native desktop UI built with BloodUI that matches the Motrix layout and
   interactions on the main screens (Dashboard, Downloads, Trackers,
   Notifications, Settings) in light and dark themes.
5. A headless HTTP API (Motrix Server mode) with the same core; there is no
   browser UI because the BloodUI app is the UI.
6. Scriptable CLI and JSON-RPC API compatible with the documented surfaces.
7. Honest parity report: anything not ported is listed as a gap.

## Non-goals (in this port)

- Electron/Node/React runtime and packaging for macOS/Windows installers.
- QuickJS plugin sandbox, plugin marketplace and built-in plugin bundles.
- Browser extension native messaging / remote extension pairing.
- UPnP/NAT-PMP port mapping, GeoIP peer database, media resolution
  (yt-dlp/ffmpeg merging), legacy v1 profile migration, torrent creator,
  in-app update installer, operator device-code pairing for remote CLI.
- Byte-identical upstream database schema (the port defines its own schema and
  documents the mapping).
