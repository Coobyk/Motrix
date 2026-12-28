#!/usr/bin/env bash
# Builds a Linux AppImage for the Motrix Blood port (requires appimagetool on PATH or
# APPIMAGETOOL=/path/to/appimagetool).
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BLOOD="$ROOT/blood"
DIST="$ROOT/dist"
VERSION="${VERSION:-0.1.0}"
ARCH="${ARCH:-x86_64}"
APPDIR="$DIST/Motrix.AppDir"
TOOL="${APPIMAGETOOL:-appimagetool}"

export PATH="$HOME/.blood/bin:$PATH"
(cd "$BLOOD" && \
  blood build motrix.cli.main -o "$DIST/motrix" && \
  blood build motrix.ui.main -o "$DIST/motrix-ui" && \
  blood build aria2.cli.main -o "$DIST/aria2c" && \
  blood build motrix.cli.bt.main -o "$DIST/motrix-bt")

rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/bin"
cp "$DIST/motrix" "$DIST/motrix-ui" "$DIST/aria2c" "$DIST/motrix-bt" "$APPDIR/usr/bin/"
cp "$ROOT/packaging/motrix.desktop" "$APPDIR/motrix.desktop"
cat > "$APPDIR/AppRun" <<'APPRUN'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/bin/motrix-ui" "$@"
APPRUN
chmod +x "$APPDIR/AppRun"

if command -v "$TOOL" >/dev/null 2>&1; then
  (cd "$DIST" && "$TOOL" "$APPDIR" "Motrix-${VERSION}-linux-${ARCH}.AppImage")
  echo "built: $DIST/Motrix-${VERSION}-linux-${ARCH}.AppImage"
else
  echo "AppDir ready at $APPDIR (appimagetool not found; set APPIMAGETOOL to produce the AppImage)"
fi
