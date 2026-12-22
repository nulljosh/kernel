#!/bin/sh
# Regenerate every AppIcon PNG from icon.svg. ALWAYS use this — never export by hand.
# Renders each size natively at full resolution (fixes the recurring "art stuck in
# top-left corner" glitch from intrinsic-size exports) and flattens the rounded corners
# onto the icon's own bg color so each PNG is square-corner, full-bleed, no alpha
# (ASC requirements; iOS and macOS add their own mask).
# All sizes listed in Contents.json are regenerated together — the macOS slots went
# stale for months when only the 1024 was rebuilt.
set -e
cd "$(dirname "$0")/.."
BG="#c97a00"
DIR="ios/Kernel/Assets.xcassets/AppIcon.appiconset"
for SIZE in 1024 512 256 128 64 32 16; do
  DEST="$DIR/icon_$SIZE.png"
  SRC=brand/icon-tile.svg; [ "$SIZE" -le 32 ] && SRC=brand/icon-small.svg   # five thin bars blur this small
  rsvg-convert -w "$SIZE" -h "$SIZE" "$SRC" | magick - -background "$BG" -alpha remove -alpha off "$DEST"
  sips -g pixelWidth -g pixelHeight -g hasAlpha "$DEST" | grep -q 'hasAlpha: no'
  sips -g pixelWidth "$DEST" | grep -q "pixelWidth: $SIZE"
  echo "OK: $DEST"
done

# Everything else that shows the icon. The watch and the Android icon stayed blue for weeks because they were not here.
flat() { rsvg-convert -w "$2" -h "$2" "$1" | magick - -background "$BG" -alpha remove -alpha off "$3"; echo "OK: $3"; }
flat brand/icon-tile.svg 1024 brand/icon-1024.png
flat brand/icon-tile.svg 1024 ios/KernelWatch/Assets.xcassets/AppIcon.appiconset/icon_1024.png
flat brand/icon-tile.svg 512 web/icon-512-maskable.png
flat brand/icon-tile.svg 180 web/apple-touch-icon.png
rsvg-convert -w 192 -h 192 icon.svg -o web/icon-192.png
rsvg-convert -w 512 -h 512 icon.svg -o web/icon-512.png
rsvg-convert -w 32 -h 32 web/favicon.svg -o web/favicon-32.png
sed 's/currentColor/#fff/' brand/mark.svg | rsvg-convert -w 1024 -h 1024 -o ios/Kernel.icon/Assets/glyph.png   # Icon Composer's layer
