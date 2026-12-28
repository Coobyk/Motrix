#!/usr/bin/env bash
# Builds a macOS .app bundle for the Motrix Blood port (run on macOS).
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BLOOD="$ROOT/blood"
DIST="$ROOT/dist"
VERSION="${VERSION:-0.1.0}"
ARCH="${ARCH:-$(uname -m)}"
APP="$DIST/Motrix.app"

export PATH="$HOME/.blood/bin:$PATH"
(cd "$BLOOD" && \
  blood build motrix.cli.main -o "$DIST/motrix" && \
  blood build motrix.ui.main -o "$DIST/motrix-ui" && \
  blood build aria2.cli.main -o "$DIST/aria2c" && \
  blood build motrix.cli.bt.main -o "$DIST/motrix-bt")

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$DIST/motrix" "$DIST/motrix-ui" "$DIST/aria2c" "$DIST/motrix-bt" "$APP/Contents/MacOS/"
cp "$ROOT/packaging/macos/Info.plist" "$APP/Contents/Info.plist"

cat > "$APP/Contents/MacOS/launch" <<'LAUNCH'
#!/bin/sh
DIR="$(cd "$(dirname "$0")" && pwd)"
exec "$DIR/motrix-ui" "$@"
LAUNCH
chmod +x "$APP/Contents/MacOS/launch"

# Optional ad-hoc signature; real distribution should be signed and notarized.
if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true
fi

(cd "$DIST" && rm -f "Motrix-${VERSION}-macos-${ARCH}.zip" && zip -qry "Motrix-${VERSION}-macos-${ARCH}.zip" "Motrix.app")
echo "built: $DIST/Motrix-${VERSION}-macos-${ARCH}.zip"
