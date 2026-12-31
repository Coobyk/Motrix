#!/usr/bin/env bash
# Builds a Linux AppImage for the Blotrix Blood port (requires appimagetool on PATH or
# APPIMAGETOOL=/path/to/appimagetool).
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BLOOD="$ROOT/blood"
DIST="$ROOT/dist"
VERSION="${VERSION:-0.1.4}"
ARCH="${ARCH:-x86_64}"
APPDIR="$DIST/Blotrix.AppDir"
TOOL="${APPIMAGETOOL:-appimagetool}"

export PATH="$HOME/.blood/bin:$PATH"
(cd "$BLOOD" && \
  blood build blotrix.cli.main -o "$DIST/blotrix" && \
  blood build blotrix.ui.main -o "$DIST/blotrix-ui" && \
  blood build aria2.cli.main -o "$DIST/aria2c" && \
  blood build blotrix.cli.bt.main -o "$DIST/blotrix-bt")

rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/bin"
cp "$DIST/blotrix" "$DIST/blotrix-ui" "$DIST/aria2c" "$DIST/blotrix-bt" "$APPDIR/usr/bin/"
cp "$ROOT/packaging/blotrix.desktop" "$APPDIR/blotrix.desktop"
cat > "$APPDIR/AppRun" <<'APPRUN'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/bin/blotrix-ui" "$@"
APPRUN
chmod +x "$APPDIR/AppRun"

if command -v "$TOOL" >/dev/null 2>&1; then
  (cd "$DIST" && "$TOOL" "$APPDIR" "Blotrix-${VERSION}-linux-${ARCH}.AppImage")
  echo "built: $DIST/Blotrix-${VERSION}-linux-${ARCH}.AppImage"
else
  echo "AppDir ready at $APPDIR (appimagetool not found; set APPIMAGETOOL to produce the AppImage)"
fi
