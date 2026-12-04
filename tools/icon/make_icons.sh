#!/bin/sh
# Makes the icon files from icon.png (python3 make_icon.py draws it). Needs macOS
# (sips, iconutil) and ImageMagick.
#   Nova68.icns   the macOS app
#   Nova68.ico    the Windows programs
#   icon256.png   the editor's window
#   icon64.rgba   the machine's window (SDL): 64 × 64, RGBA bytes
set -e
cd "$(dirname "$0")"
rm -rf Nova68.iconset && mkdir Nova68.iconset
for s in 16 32 128 256 512; do
  sips -z $s $s icon.png --out Nova68.iconset/icon_${s}x${s}.png >/dev/null
  d=$((s * 2))
  sips -z $d $d icon.png --out Nova68.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns Nova68.iconset -o Nova68.icns
rm -rf Nova68.iconset
magick icon.png -define icon:auto-resize=256,128,64,48,32,24,16 Nova68.ico
sips -z 256 256 icon.png --out icon256.png >/dev/null
magick icon.png -resize 64x64 -depth 8 rgba:icon64.rgba
echo "Nova68.icns, Nova68.ico, icon256.png and icon64.rgba made"
