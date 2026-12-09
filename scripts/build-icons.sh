#!/usr/bin/env bash
#
# build-icons.sh — Generate favicons, app icons, logo sizes, and OG image
# for Hypergraph Limited from the canonical logo source.
#
# Usage:
#   ./scripts/build-icons.sh [source_png] [source_svg]
#
# Requirements:
#   ImageMagick 7 (`magick`) or ImageMagick 6 (`convert`)
#   Optional: `rsvg-convert` (used if only an SVG source is provided)

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_PNG="${1:-$ROOT_DIR/assets/logo.png}"
SRC_SVG="${2:-$ROOT_DIR/assets/logo.svg}"
OUT_DIR="$ROOT_DIR/assets/icons"
BG_COLOR="#0b0e13"

# Pick ImageMagick command
if command -v magick >/dev/null 2>&1; then
  IM="magick"
elif command -v convert >/dev/null 2>&1; then
  IM="convert"
else
  echo "Error: ImageMagick ('magick' or 'convert') is required." >&2
  exit 1
fi

mkdir -p "$OUT_DIR"

# If PNG master does not exist, rasterize from SVG at 1024x1024
TMP_PNG=""
cleanup() {
  if [[ -n "$TMP_PNG" && -f "$TMP_PNG" ]]; then
    rm -f "$TMP_PNG"
  fi
}
trap cleanup EXIT

if [[ ! -f "$SRC_PNG" ]]; then
  if [[ ! -f "$SRC_SVG" ]]; then
    echo "Error: neither '$SRC_PNG' nor '$SRC_SVG' exists." >&2
    exit 1
  fi
  TMP_PNG="$(mktemp "${TMPDIR:-/tmp}/hypergraph-logo.XXXXXX.png")"
  if command -v rsvg-convert >/dev/null 2>&1; then
    rsvg-convert -w 1024 -h 1024 "$SRC_SVG" -o "$TMP_PNG"
  else
    "$IM" -background none -density 384 "$SRC_SVG" -resize 1024x1024 "$TMP_PNG"
  fi
  SRC_PNG="$TMP_PNG"
fi

echo "Source PNG: $SRC_PNG"
echo "Output dir: $OUT_DIR"

# 1. Copy canonical SVG favicon
if [[ -f "$SRC_SVG" ]]; then
  cp "$SRC_SVG" "$OUT_DIR/favicon.svg"
  echo "  -> assets/icons/favicon.svg"
fi

# Helper: resize transparent PNG with Lanczos filtering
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

# Helper: padded icon on solid brand canvas (for Apple Touch / maskable / OG)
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

# 2. Favicon PNG sizes
for size in 16 32 48 64 96; do
  resize_transparent "$size" "$OUT_DIR/favicon-${size}x${size}.png"
done

# 3. Multi-resolution favicon.ico at site root (16x16, 32x32, 48x48)
"$IM" \
  "$OUT_DIR/favicon-16x16.png" \
  "$OUT_DIR/favicon-32x32.png" \
  "$OUT_DIR/favicon-48x48.png" \
  "$ROOT_DIR/favicon.ico"
echo "  -> favicon.ico"

# 4. Apple Touch Icon (180x180 with brand background & comfortable margin)
render_padded 180 180 140 "$OUT_DIR/apple-touch-icon.png"

# 5. Android / PWA icons
resize_transparent 192 "$OUT_DIR/android-chrome-192x192.png"
resize_transparent 512 "$OUT_DIR/android-chrome-512x512.png"
render_padded 512 512 360 "$OUT_DIR/maskable-icon-512x512.png"

# 6. General-purpose transparent logo PNGs
for size in 64 128 256 512; do
  resize_transparent "$size" "$OUT_DIR/logo-${size}.png"
done

# 7. Open Graph social preview card (1200x630)
render_padded 1200 630 420 "$OUT_DIR/og-image.png"

echo "Done."
