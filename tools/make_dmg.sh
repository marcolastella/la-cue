#!/bin/bash
# La Cue — builds the installer DMG with the branded window
# (La Cue on the left, Applications on the right, La Cue background).
#
# Run it from the project folder after ./make_app.sh:
#   curl -fsSL https://lacue.app/tools/make_dmg.sh | bash
# or pass the app:   ... | bash -s "/path/to/La Cue.app"
set -e

APP="${1:-build/La Cue.app}"
[ -d "$APP" ] || { echo "✗ Can't find \"$APP\" — run ./make_app.sh first (or pass the path to La Cue.app)"; exit 1; }
APP="$(cd "$(dirname "$APP")" && pwd)/$(basename "$APP")"
BUILD=$(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$APP/Contents/Info.plist")
OUTDIR="$(dirname "$APP")"
OUT="$OUTDIR/LaCue-$BUILD.dmg"
VOL="La Cue"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

echo ""
echo "  La Cue · DMG for build $BUILD"
echo "  ─────────────────────────────"

# 1. background (1x + 2x in one Retina TIFF)
BASE="https://lacue.app/tools/dmg"
curl -fsSL "$BASE/background.png" -o "$WORK/bg.png"
curl -fsSL "$BASE/background@2x.png" -o "$WORK/bg@2x.png"
tiffutil -cathidpicheck "$WORK/bg.png" "$WORK/bg@2x.png" -out "$WORK/background.tiff" >/dev/null 2>&1

# 2. contents
SRC="$WORK/src"; mkdir -p "$SRC/.background"
ditto "$APP" "$SRC/La Cue.app"
ln -s /Applications "$SRC/Applications"
cp "$WORK/background.tiff" "$SRC/.background/background.tiff"
[ -f "$APP/Contents/Resources/AppIcon.icns" ] && cp "$APP/Contents/Resources/AppIcon.icns" "$SRC/.VolumeIcon.icns"

# 3. writable image, mounted to arrange the window
for v in "/Volumes/$VOL"*; do [ -d "$v" ] && hdiutil detach "$v" -force >/dev/null 2>&1 || true; done
SIZE=$(( $(du -sm "$SRC" | cut -f1) + 20 ))
hdiutil create -volname "$VOL" -srcfolder "$SRC" -fs HFS+ -format UDRW -size ${SIZE}m "$WORK/rw.dmg" >/dev/null
DEV=$(hdiutil attach -readwrite -noverify -noautoopen "$WORK/rw.dmg" | grep -E '^/dev/' | head -1 | awk '{print $1}')
MNT="/Volumes/$VOL"
command -v SetFile >/dev/null && SetFile -a C "$MNT" 2>/dev/null || true
echo "  → Arranging the window (macOS may ask to let Terminal control Finder: click OK)"
osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$VOL"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 860, 548}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 128
    set text size of opts to 13
    set background picture of opts to file ".background:background.tiff"
    set position of item "La Cue.app" of container window to {165, 215}
    set position of item "Applications" of container window to {495, 215}
    close
    open
    update without registering applications
    delay 2
    close
  end tell
end tell
APPLESCRIPT
chmod -Rf go-w "$MNT" 2>/dev/null || true
sync; sleep 1
hdiutil detach "$DEV" >/dev/null || hdiutil detach "$DEV" -force >/dev/null

# 4. compressed, read-only DMG
rm -f "$OUT"
hdiutil convert "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -o "$OUT" >/dev/null
echo "  ✓ $OUT"
echo "    $(du -h "$OUT" | cut -f1)  ·  sha256 $(shasum -a 256 "$OUT" | cut -d' ' -f1)"
echo "    Now write «pubblica» in the website chat."
echo ""
open -R "$OUT"
