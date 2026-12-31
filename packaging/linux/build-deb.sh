#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:?Usage: build-deb.sh <version> <bundle_dir> <out_deb>}"
BUNDLE_DIR="${2:?Usage: build-deb.sh <version> <bundle_dir> <out_deb>}"
OUT_DEB="${3:?Usage: build-deb.sh <version> <bundle_dir> <out_deb>}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
ICON_PATH="$ROOT_DIR/packaging/assets/novel-reader-r.png"

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT

PKG_ROOT="$STAGE_DIR/pkg"
mkdir -p \
  "$PKG_ROOT/DEBIAN" \
  "$PKG_ROOT/opt/novel-reader-r" \
  "$PKG_ROOT/usr/bin" \
  "$PKG_ROOT/usr/share/applications" \
  "$PKG_ROOT/usr/share/icons/hicolor/512x512/apps"

cp -a "$BUNDLE_DIR"/. "$PKG_ROOT/opt/novel-reader-r/"
chmod 0755 "$PKG_ROOT/opt/novel-reader-r/novel_reader_r"

ln -s /opt/novel-reader-r/novel_reader_r "$PKG_ROOT/usr/bin/novel-reader-r"
cp "$ICON_PATH" "$PKG_ROOT/usr/share/icons/hicolor/512x512/apps/novel-reader-r.png"

cat > "$PKG_ROOT/usr/share/applications/novel-reader-r.desktop" <<'EOF'
[Desktop Entry]
Name=NovelReader-R
Comment=Clean-room, offline-first novel, ebook, and read-aloud reader
Exec=/opt/novel-reader-r/novel_reader_r %U
Icon=novel-reader-r
Terminal=false
Type=Application
Categories=Office;Education;Utility;
StartupWMClass=NovelReader-R
EOF

INSTALLED_SIZE="$(du -sk "$PKG_ROOT/opt" "$PKG_ROOT/usr" | awk '{sum += $1} END {print sum}')"
# Debian Version must start with a digit and omit leading 'v'.
DEB_VERSION="${VERSION#v}"

cat > "$PKG_ROOT/DEBIAN/control" <<EOF
Package: novel-reader-r
Version: ${DEB_VERSION}
Section: utils
Priority: optional
Architecture: amd64
Installed-Size: ${INSTALLED_SIZE}
Depends: libgtk-3-0, libglib2.0-0, libcairo2, libpango-1.0-0, libgdk-pixbuf-2.0-0 | libgdk-pixbuf2.0-0
Recommends: zenity
Maintainer: SlimeofEnd <noreply@github.com>
Homepage: https://github.com/SlimeofEnd/NovelReader-R
Description: Clean-room offline novel, ebook, and read-aloud reader
 NovelReader-R is an original, ad-free, telemetry-free Flutter reader
 supporting EPUB, TXT, web novel imports, read-aloud controls,
 annotations, flashcards, spoiler-free recaps, and backup/restore.
EOF

mkdir -p "$(dirname "$OUT_DEB")"
dpkg-deb --root-owner-group --build "$PKG_ROOT" "$OUT_DEB"
echo "Built Debian package: $OUT_DEB"
