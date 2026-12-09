#!/usr/bin/env bash
#
# build-icons.sh — Generate web favicons/icons into site/ and standalone
# logo sizes into dist/logos/ from logo/logo.png and logo/logo.svg.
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

resize_transparent() {
  local size="$1"
  local dest="$2"
  "$IM" "$SRC_PNG" \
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

# 1. Sync vector logo & SVG favicon into site/
if [[ -f "$SRC_SVG" ]]; then
  cp "$SRC_SVG" "$SITE_DIR/assets/logo.svg"
  cp "$SRC_SVG" "$ICONS_DIR/favicon.svg"
  echo "  -> site/assets/logo.svg"
  echo "  -> site/assets/icons/favicon.svg"
fi

# 2. Web favicons + multi-res favicon.ico (16, 32, 48)
resize_transparent 16 "$ICONS_DIR/favicon-16x16.png"
resize_transparent 32 "$ICONS_DIR/favicon-32x32.png"
"$IM" "$SRC_PNG" -background none -filter Lanczos -resize 48x48 -strip "PNG32:$TMP_DIR/favicon-48x48.png"
"$IM" \
  "$ICONS_DIR/favicon-16x16.png" \
  "$ICONS_DIR/favicon-32x32.png" \
  "$TMP_DIR/favicon-48x48.png" \
  "$SITE_DIR/favicon.ico"
echo "  -> site/favicon.ico"

# 3. Mobile / PWA / Open Graph icons in site/
render_padded 180 180 140 "$ICONS_DIR/apple-touch-icon.png"
resize_transparent 192 "$ICONS_DIR/android-chrome-192x192.png"
resize_transparent 512 "$ICONS_DIR/android-chrome-512x512.png"
render_padded 512 512 360 "$ICONS_DIR/maskable-icon-512x512.png"
render_padded 1200 630 420 "$ICONS_DIR/og-image.png"

# 4. Standalone transparent PNG logo sizes in dist/logos/ (gitignored)
for size in 16 32 48 64 96 128 256 512 1024; do
  resize_transparent "$size" "$LOGOS_OUT/logo-${size}x${size}.png"
done

echo "Done."
