#!/usr/bin/env bash
# Build release artefacts for the Blood Blotrix port: binaries + .tar.gz + .deb.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
BLOOD="$ROOT/blood"
DIST="$ROOT/dist"
VERSION="${VERSION:-0.1.4}"
ARCH="${ARCH:-amd64}"
mkdir -p "$DIST"

export PATH="$HOME/.blood/bin:$PATH"
(cd "$BLOOD" && blood build --release blotrix.cli.main -o "$DIST/blotrix" && blood build --release blotrix.cli.bt.main -o "$DIST/blotrix-bt" && blood build --release aria2.cli.main -o "$DIST/aria2c" && blood build --release blotrix.ui.main -o "$DIST/blotrix-ui")

# Portable tarball
STAGE="$DIST/blotrix-${VERSION}-linux-${ARCH}"
rm -rf "$STAGE"
mkdir -p "$STAGE/usr/bin" "$STAGE/usr/share/applications" "$STAGE/usr/lib/systemd/user"
cp "$DIST/blotrix" "$DIST/blotrix-ui" "$DIST/blotrix-bt" "$DIST/aria2c" "$STAGE/usr/bin/"
cp "$ROOT/packaging/blotrix.desktop" "$STAGE/usr/share/applications/blotrix.desktop"
cp "$ROOT/packaging/blotrix-server.service" "$STAGE/usr/lib/systemd/user/"
cp "$ROOT/LICENSE" "$ROOT/README.md" "$STAGE/"
tar -C "$DIST" -czf "$DIST/blotrix-${VERSION}-linux-${ARCH}.tar.gz" "blotrix-${VERSION}-linux-${ARCH}"

# Debian package (built with ar + tar; no external packaging tools needed)
DEB="$DIST/deb-root"
rm -rf "$DEB"
mkdir -p "$DEB/DEBIAN" "$DEB/usr/bin" "$DEB/usr/share/applications" "$DEB/usr/lib/systemd/user"
cp "$DIST/blotrix" "$DIST/blotrix-ui" "$DIST/blotrix-bt" "$DIST/aria2c" "$DEB/usr/bin/"
cp "$ROOT/packaging/blotrix.desktop" "$DEB/usr/share/applications/blotrix.desktop"
cp "$ROOT/packaging/blotrix-server.service" "$DEB/usr/lib/systemd/user/"
cat > "$DEB/DEBIAN/control" <<CONTROL
Package: blotrix
Version: ${VERSION}
Section: net
Priority: optional
Architecture: ${ARCH}
Maintainer: Coobyk <mail@coobyk.com>
Description: Blotrix download manager (Blood rewrite)
HTTP/FTP/BitTorrent download manager with a native desktop UI.
CONTROL
(cd "$DEB" && tar -czf ../control.tar.gz --owner=0 --group=0 DEBIAN && mkdir -p ../data && cp -r DEBIAN usr ../data/ && cd ../data && tar -czf ../data.tar.gz --owner=0 --group=0 usr)
(cd "$DIST" && printf '2.0\n' > debian-binary && ar r "$DIST/blotrix_${VERSION}_${ARCH}.deb" debian-binary control.tar.gz data.tar.gz >/dev/null)
echo "built: $DIST/blotrix-${VERSION}-linux-${ARCH}.tar.gz"
echo "built: $DIST/blotrix_${VERSION}_${ARCH}.deb"
