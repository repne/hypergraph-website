#!/usr/bin/env bash
#
# build-icons.sh — Rasterize canonical vector logo/logo.svg into web
# favicons/icons in site/ and standalone transparent + circular PNGs
# in dist/logos/ for external use.
#
# Usage:
#   ./scripts/build-icons.sh [source_svg]

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_SVG="${1:-$ROOT_DIR/logo/logo.svg}"
SITE_DIR="$ROOT_DIR/site"
ICONS_DIR="$SITE_DIR/assets/icons"
LOGOS_OUT="$ROOT_DIR/dist/logos"
BG_COLOR="#0b0e13"
RING_COLOR="#222936"

if [[ ! -f "$SRC_SVG" ]]; then
  echo "Error: SVG source '$SRC_SVG' not found." >&2
  exit 1
fi

if command -v magick >/dev/null 2>&1; then
  IM="magick"
elif command -v convert >/dev/null 2>&1; then
  IM="convert"
else
  echo "Error: ImageMagick ('magick' or 'convert') is required." >&2
  exit 1
fi

rm -rf "$LOGOS_OUT"
mkdir -p "$ICONS_DIR" "$LOGOS_OUT"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hypergraph-icons.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

# Rasterize 1024x1024 transparent RGBA master directly from vector SVG
TRANSPARENT_MASTER="$TMP_DIR/transparent-master-1024.png"

find_chromium() {
  local bin
  for bin in \
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge" \
    "/Applications/Chromium.app/Contents/MacOS/Chromium" \
    "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" \
    "$(command -v google-chrome 2>/dev/null || true)" \
    "$(command -v chromium 2>/dev/null || true)" \
    "$(command -v chromium-browser 2>/dev/null || true)"; do
    if [[ -n "$bin" && -x "$bin" ]]; then
      printf '%s\n' "$bin"
      return 0
    fi
  done
  return 1
}

if command -v rsvg-convert >/dev/null 2>&1; then
  rsvg-convert -w 1024 -h 1024 "$SRC_SVG" -o "$TRANSPARENT_MASTER"
elif CHROMIUM_BIN="$(find_chromium)"; then
  cat > "$TMP_DIR/render.html" <<HTML
<!DOCTYPE html>
<html><head><meta charset="utf-8"><style>
html,body{margin:0;padding:0;width:1024px;height:1024px;background:transparent;overflow:hidden}
img{display:block;width:1024px;height:1024px}
</style></head><body><img src="file://$SRC_SVG"></body></html>
HTML
  "$CHROMIUM_BIN" \
    --headless=new \
    --disable-gpu \
    --default-background-color=00000000 \
    --window-size=1024,1024 \
    --force-device-scale-factor=1 \
    --screenshot="$TRANSPARENT_MASTER" \
    "file://$TMP_DIR/render.html" >/dev/null 2>&1
else
  "$IM" -background none -density 384 "$SRC_SVG" -resize 1024x1024 "PNG32:$TRANSPARENT_MASTER"
fi

# Build supersampled 1024x1024 circular dark-background master (r=508 leaves a
# 4px anti-aliasing margin so circle tangents never clip flat)
CIRCLE_MASTER="$TMP_DIR/circle-master-1024.png"
"$IM" -size 2048x2048 xc:none \
  -fill "$BG_COLOR" -draw "circle 1024,1024 1024,8" \
  -filter Lanczos -resize 1024x1024 \
  "$TRANSPARENT_MASTER" -gravity center -composite \
  "PNG32:$CIRCLE_MASTER"

resize_png() {
  local src="$1"
  local size="$2"
  local dest="$3"
  "$IM" "$src" \
    -background none \
    -filter Lanczos \
    -resize "${size}x${size}" \
    -strip \
    "PNG32:$dest"
  echo "  -> ${dest#"$ROOT_DIR/"}"
}

render_padded() {
  local canvas_w="$1"
  local canvas_h="$2"
  local logo_size="$3"
  local dest="$4"
  "$IM" -size "${canvas_w}x${canvas_h}" "xc:${BG_COLOR}" \
    \( "$TRANSPARENT_MASTER" -background none -filter Lanczos -resize "${logo_size}x${logo_size}" \) \
    -gravity center -composite \
    -strip \
    "PNG24:$dest"
  echo "  -> ${dest#"$ROOT_DIR/"}"
}

inject_svg_circle() {
  local src_svg="$1"
  local dest_svg="$2"
  local circle_el="$3"
  python3 - "$src_svg" "$dest_svg" "$circle_el" <<'PY'
import re, sys
src, dst, circle = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(src, "r", encoding="utf-8").read()
out, n = re.subn(r"(<svg\b[^>]*>\s*)", r"\1" + circle + "\n", text, count=1)
if n != 1:
    raise SystemExit("Could not locate <svg> root element")
open(dst, "w", encoding="utf-8").write(out)
PY
  echo "  -> ${dest_svg#"$ROOT_DIR/"}"
}

# 1. Circular SVG logo & SVG favicon in site/
inject_svg_circle "$SRC_SVG" "$SITE_DIR/assets/logo.svg" \
  "<circle cx=\"512\" cy=\"512\" r=\"502\" fill=\"${BG_COLOR}\" stroke=\"${RING_COLOR}\" stroke-width=\"12\" />"
inject_svg_circle "$SRC_SVG" "$ICONS_DIR/favicon.svg" \
  "<circle cx=\"512\" cy=\"512\" r=\"508\" fill=\"${BG_COLOR}\" />"

# 2. Circular web favicons + multi-res favicon.ico (16, 32, 48)
resize_png "$CIRCLE_MASTER" 16 "$ICONS_DIR/favicon-16x16.png"
resize_png "$CIRCLE_MASTER" 32 "$ICONS_DIR/favicon-32x32.png"
"$IM" "$CIRCLE_MASTER" -background none -filter Lanczos -resize 48x48 -strip "PNG32:$TMP_DIR/favicon-48x48.png"
"$IM" \
  "$ICONS_DIR/favicon-16x16.png" \
  "$ICONS_DIR/favicon-32x32.png" \
  "$TMP_DIR/favicon-48x48.png" \
  "$SITE_DIR/favicon.ico"
echo "  -> site/favicon.ico"

# 3. Mobile / PWA / Open Graph icons in site/
render_padded 180 180 140 "$ICONS_DIR/apple-touch-icon.png"
resize_png "$CIRCLE_MASTER" 192 "$ICONS_DIR/android-chrome-192x192.png"
resize_png "$CIRCLE_MASTER" 512 "$ICONS_DIR/android-chrome-512x512.png"
render_padded 512 512 360 "$ICONS_DIR/maskable-icon-512x512.png"
render_padded 1200 630 420 "$ICONS_DIR/og-image.png"

# 4. Standalone transparent, circular, and dark-square PNGs for external use
cp "$TRANSPARENT_MASTER" "$LOGOS_OUT/logo-transparent.png"
echo "  -> dist/logos/logo-transparent.png"
cp "$CIRCLE_MASTER" "$LOGOS_OUT/logo-circle.png"
echo "  -> dist/logos/logo-circle.png"
render_padded 1024 1024 840 "$LOGOS_OUT/logo-dark-square.png"

for size in 16 32 48 64 96 128 256 512 1024; do
  resize_png "$TRANSPARENT_MASTER" "$size" "$LOGOS_OUT/logo-transparent-${size}x${size}.png"
  resize_png "$CIRCLE_MASTER" "$size" "$LOGOS_OUT/logo-circle-${size}x${size}.png"
done

echo "Done."
