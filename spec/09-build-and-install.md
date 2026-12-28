# 09 — Build and install

## Original (Motrix 2.7.2)

Requirements: Node.js 22+, pnpm 12, platform build tools; aria2 is fetched
during install.

```bash
pnpm install
pnpm start            # Electron dev app (Vite HMR)
pnpm test             # Vitest unit tests
pnpm build            # four Vite targets + native host
pnpm build:server     # headless server bundle
pnpm start:server     # node dist/server/index.mjs
```

The headless server listens on port 8080 (HTTP API) and 16801 (MDXP) by
default; the aria2 RPC port is 16800 internal. Data lives in `/data` in the
container image, downloads in `/downloads`.

## Blood port

Requirements:

- Blood toolchain 0.0.24 (pinned in `blood/workspace.blood`), Clang 16+ for
  linking.
- `aria2c` on `PATH` (the engine; version ≥ 1.36, verified with 1.37.0).
- Linux x86_64 (primary). No Node.js, Electron or pnpm at runtime.

```bash
cd blood
blood pkg lock
blood check
blood test
blood build aria2.cli.main -o ./build/aria2c
blood build motrix.cli.main -o ./build/motrix
blood build motrix.cli.bt.main -o ./build/motrix-bt
blood build motrix.ui.main -o ./build/motrix-ui
./build/motrix version
./build/motrix-ui                             # native BloodUI desktop app
./build/motrix serve --bind 127.0.0.1:8080   # HTTP API + engine (no browser UI)
./build/motrix add https://example.com/file.iso
./build/motrix list
```

Environment:

- `MOTRIX_HOME` — state directory (default `$XDG_CONFIG_HOME/Motrix`).
- `ARIA2_PATH` — override the `aria2c` executable name/path.
- `MOTRIX_WEB_BIND`, `MOTRIX_WEB_TOKEN` — override web bind/token.

Clean-install verification (see `PARITY.md`):

1. Fresh Heaven sandbox with `aria2` installed and the Blood toolchain.
2. `blood pkg fetch`, `blood check`, `blood test`, `blood build`.
3. Start `motrix serve`, hit `/api/health`, add a local HTTP fixture download,
   confirm the file downloads and appears in `/api/tasks`.

No installer artefacts (deb/rpm/dmg/AppImage) are produced by this port; the
build output is `motrix` (CLI) and `motrix-ui` (native desktop app, BloodUI).
