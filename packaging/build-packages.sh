#!/usr/bin/env bash
# Build release artefacts for the Blood Motrix port: binaries + .tar.gz + .deb.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
BLOOD="$ROOT/blood"
DIST="$ROOT/dist"
VERSION="${VERSION:-0.1.0}"
ARCH="${ARCH:-amd64}"
mkdir -p "$DIST"

export PATH="$HOME/.blood/bin:$PATH"
(cd "$BLOOD" && blood build motrix.cli.main -o "$DIST/motrix" && blood build motrix.cli.bt.main -o "$DIST/motrix-bt" && blood build aria2.cli.main -o "$DIST/aria2c" && blood build motrix.ui.main -o "$DIST/motrix-ui")

# Portable tarball
STAGE="$DIST/motrix-${VERSION}-linux-${ARCH}"
rm -rf "$STAGE"
mkdir -p "$STAGE/usr/bin" "$STAGE/usr/share/applications" "$STAGE/usr/lib/systemd/user"
cp "$DIST/motrix" "$DIST/motrix-ui" "$DIST/motrix-bt" "$DIST/aria2c" "$STAGE/usr/bin/"
cp "$ROOT/packaging/motrix.desktop" "$STAGE/usr/share/applications/motrix.desktop"
cp "$ROOT/packaging/motrix-server.service" "$STAGE/usr/lib/systemd/user/"
cp "$ROOT/LICENSE" "$ROOT/README.md" "$STAGE/"
tar -C "$DIST" -czf "$DIST/motrix-${VERSION}-linux-${ARCH}.tar.gz" "motrix-${VERSION}-linux-${ARCH}"

# Debian package (built with ar + tar; no external packaging tools needed)
DEB="$DIST/deb-root"
rm -rf "$DEB"
mkdir -p "$DEB/DEBIAN" "$DEB/usr/bin" "$DEB/usr/share/applications" "$DEB/usr/lib/systemd/user"
cp "$DIST/motrix" "$DIST/motrix-ui" "$DIST/motrix-bt" "$DIST/aria2c" "$DEB/usr/bin/"
cp "$ROOT/packaging/motrix.desktop" "$DEB/usr/share/applications/motrix.desktop"
cp "$ROOT/packaging/motrix-server.service" "$DEB/usr/lib/systemd/user/"
cat > "$DEB/DEBIAN/control" <<CONTROL
Package: motrix
Version: ${VERSION}
Section: net
Priority: optional
Architecture: ${ARCH}
Maintainer: Coobyk <mail@coobyk.com>
Description: Motrix download manager (Blood rewrite)
HTTP/FTP/BitTorrent download manager with a native desktop UI.
CONTROL
(cd "$DEB" && tar -czf ../control.tar.gz --owner=0 --group=0 DEBIAN && mkdir -p ../data && cp -r DEBIAN usr ../data/ && cd ../data && tar -czf ../data.tar.gz --owner=0 --group=0 usr)
(cd "$DIST" && printf '2.0\n' > debian-binary && ar r "$DIST/motrix_${VERSION}_${ARCH}.deb" debian-binary control.tar.gz data.tar.gz >/dev/null)
echo "built: $DIST/motrix-${VERSION}-linux-${ARCH}.tar.gz"
echo "built: $DIST/motrix_${VERSION}_${ARCH}.deb"
