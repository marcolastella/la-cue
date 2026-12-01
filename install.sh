#!/bin/bash
# La Cue — one-line installer
#   curl -fsSL https://lacue.app/install.sh | bash
set -e
URL="https://github.com/marcolastella/la-cue/releases/latest/download/LaCue.dmg"
APP="/Applications/La Cue.app"

echo ""
echo "  La Cue · Ready to Cue"
echo "  ─────────────────────"

if [ "$(uname -m)" != "arm64" ]; then
  echo "  ✗ La Cue needs a Mac with Apple Silicon (M1 or later)."; exit 1
fi
MAJOR=$(sw_vers -productVersion | cut -d. -f1)
if [ "$MAJOR" -lt 13 ]; then
  echo "  ✗ La Cue needs macOS 13 Ventura or later (this Mac has $(sw_vers -productVersion))."; exit 1
fi

TMP=$(mktemp -d)
echo "  ↓ Downloading…"
curl -fL --progress-bar "$URL" -o "$TMP/LaCue.dmg"
hdiutil attach "$TMP/LaCue.dmg" -nobrowse -readonly -quiet -mountpoint "$TMP/mnt"

osascript -e 'quit app "La Cue"' >/dev/null 2>&1 || true
rm -rf "$APP"
echo "  → Installing in Applications…"
ditto "$TMP/mnt/La Cue.app" "$APP"
hdiutil detach "$TMP/mnt" -quiet || true
xattr -cr "$APP" 2>/dev/null || true
rm -rf "$TMP"

echo "  ✓ Done. Opening La Cue."
echo ""
open "$APP"
