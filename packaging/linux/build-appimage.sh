#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:?Usage: build-appimage.sh <version> <bundle_dir> <out_appimage>}"
BUNDLE_DIR="${2:?Usage: build-appimage.sh <version> <bundle_dir> <out_appimage>}"
OUT_APPIMAGE="${3:?Usage: build-appimage.sh <version> <bundle_dir> <out_appimage>}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
ICON_PATH="$ROOT_DIR/packaging/assets/novel-reader-r.png"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

APPDIR="$WORK_DIR/NovelReader-R.AppDir"
mkdir -p \
  "$APPDIR/usr/bin" \
  "$APPDIR/usr/share/applications" \
  "$APPDIR/usr/share/icons/hicolor/512x512/apps"

cp -a "$BUNDLE_DIR"/. "$APPDIR/usr/bin/"
chmod 0755 "$APPDIR/usr/bin/novel_reader_r"

cp "$ICON_PATH" "$APPDIR/novel-reader-r.png"
cp "$ICON_PATH" "$APPDIR/usr/share/icons/hicolor/512x512/apps/novel-reader-r.png"
ln -s novel-reader-r.png "$APPDIR/.DirIcon"

cat > "$APPDIR/novel-reader-r.desktop" <<'EOF'
[Desktop Entry]
Name=NovelReader-R
Comment=Clean-room, offline-first novel, ebook, and read-aloud reader
Exec=novel_reader_r %U
Icon=novel-reader-r
Terminal=false
Type=Application
Categories=Office;Education;Utility;
StartupWMClass=NovelReader-R
EOF
cp "$APPDIR/novel-reader-r.desktop" "$APPDIR/usr/share/applications/novel-reader-r.desktop"

cat > "$APPDIR/AppRun" <<'EOF'
#!/usr/bin/env bash
HERE="$(dirname "$(readlink -f "$0")")"
export LD_LIBRARY_PATH="$HERE/usr/bin/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$HERE/usr/bin/novel_reader_r" "$@"
EOF
chmod 0755 "$APPDIR/AppRun"

APPIMAGETOOL="$WORK_DIR/appimagetool-x86_64.AppImage"
if command -v appimagetool >/dev/null 2>&1; then
  TOOL_CMD="appimagetool"
else
  curl -fsSL \
    "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage" \
    -o "$APPIMAGETOOL"
  chmod +x "$APPIMAGETOOL"
  TOOL_CMD="$APPIMAGETOOL"
fi

mkdir -p "$(dirname "$OUT_APPIMAGE")"
VERSION="${VERSION#v}" ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 \
  "$TOOL_CMD" --no-appstream "$APPDIR" "$OUT_APPIMAGE"
chmod 0755 "$OUT_APPIMAGE"
echo "Built AppImage: $OUT_APPIMAGE"
