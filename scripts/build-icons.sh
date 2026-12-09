#!/usr/bin/env bash
#
# build-icons.sh — Generate circular dark-background favicons/icons into site/
# and standalone circular + transparent PNG logo sizes into dist/logos/
# from logo/logo.png and logo/logo.svg.
#
# Usage:
#   ./scripts/build-icons.sh [source_png] [source_svg]

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_PNG="${1:-$ROOT_DIR/logo/logo.png}"
SRC_SVG="${2:-$ROOT_DIR/logo/logo.svg}"
SITE_DIR="$ROOT_DIR/site"
ICONS_DIR="$SITE_DIR/assets/icons"
LOGOS_OUT="$ROOT_DIR/dist/logos"
BG_COLOR="#0b0e13"
RING_COLOR="#222936"

if command -v magick >/dev/null 2>&1; then
  IM="magick"
elif command -v convert >/dev/null 2>&1; then
  IM="convert"
else
  echo "Error: ImageMagick ('magick' or 'convert') is required." >&2
  exit 1
fi

mkdir -p "$ICONS_DIR" "$LOGOS_OUT"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hypergraph-icons.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

if [[ ! -f "$SRC_PNG" ]]; then
  if [[ ! -f "$SRC_SVG" ]]; then
    echo "Error: neither '$SRC_PNG' nor '$SRC_SVG' exists." >&2
    exit 1
  fi
  SRC_PNG="$TMP_DIR/master-1024.png"
  if command -v rsvg-convert >/dev/null 2>&1; then
    rsvg-convert -w 1024 -h 1024 "$SRC_SVG" -o "$SRC_PNG"
  else
    "$IM" -background none -density 384 "$SRC_SVG" -resize 1024x1024 "$SRC_PNG"
  fi
fi

# Build supersampled 1024x1024 circular dark-background master (r=508 in 1024x1024
# leaves a 4px anti-aliasing margin so circle tangents never clip flat)
CIRCLE_MASTER="$TMP_DIR/circle-master-1024.png"
"$IM" -size 2048x2048 xc:none \
  -fill "$BG_COLOR" -draw "circle 1024,1024 1024,8" \
  -filter Lanczos -resize 1024x1024 \
  "$SRC_PNG" -gravity center -composite \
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
    \( "$SRC_PNG" -background none -filter Lanczos -resize "${logo_size}x${logo_size}" \) \
    -gravity center -composite \
    -strip \
    "PNG24:$dest"
  echo "  -> ${dest#"$ROOT_DIR/"}"
}

# Inject circular dark background right after opening <svg ...> tag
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

# 1. Build circular SVG logo & SVG favicon into site/
if [[ -f "$SRC_SVG" ]]; then
  inject_svg_circle "$SRC_SVG" "$SITE_DIR/assets/logo.svg" \
    "<circle cx=\"512\" cy=\"512\" r=\"502\" fill=\"${BG_COLOR}\" stroke=\"${RING_COLOR}\" stroke-width=\"12\" />"
  inject_svg_circle "$SRC_SVG" "$ICONS_DIR/favicon.svg" \
    "<circle cx=\"512\" cy=\"512\" r=\"508\" fill=\"${BG_COLOR}\" />"
fi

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
#    - android-chrome icons use the circular badge
#    - apple-touch-icon & maskable-icon use full-bleed dark canvas per OS guidelines
render_padded 180 180 140 "$ICONS_DIR/apple-touch-icon.png"
resize_png "$CIRCLE_MASTER" 192 "$ICONS_DIR/android-chrome-192x192.png"
resize_png "$CIRCLE_MASTER" 512 "$ICONS_DIR/android-chrome-512x512.png"
render_padded 512 512 360 "$ICONS_DIR/maskable-icon-512x512.png"
render_padded 1200 630 420 "$ICONS_DIR/og-image.png"

# 4. Standalone PNG logo sizes in dist/logos/ (both circular and transparent)
for size in 16 32 48 64 96 128 256 512 1024; do
  resize_png "$CIRCLE_MASTER" "$size" "$LOGOS_OUT/logo-circle-${size}x${size}.png"
  resize_png "$SRC_PNG" "$size" "$LOGOS_OUT/logo-transparent-${size}x${size}.png"
done

echo "Done."
