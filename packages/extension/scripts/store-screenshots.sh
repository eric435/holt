#!/usr/bin/env bash
# Fit screenshots to the Chrome Web Store's 1280x800, for the store listing.
#
#   packages/extension/scripts/store-screenshots.sh [-c RRGGBB] shot.png [more.png ...]
#
# Each image is scaled to fit inside 1280x800 without changing its shape
# (never enlarged), centred, and padded with a solid colour (-c, default
# white). The result is written next to the input as <name>-1280x800.jpg: a
# JPEG has no transparency, which the store refuses in screenshots.
#
# macOS only (uses sips, which ships with macOS). Capture tip: hold Option
# when clicking a window in Cmd+Shift+4 / Space mode to leave out the shadow.

set -euo pipefail

W=1280
H=800
color=FFFFFF

usage() { sed -n '4,5p' "$0" | sed 's/^# *//'; exit 1; }

while getopts "c:h" opt; do
  case $opt in
    c) color=${OPTARG#\#} ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[ $# -gt 0 ] || usage
command -v sips >/dev/null || { echo "sips not found: this script needs macOS." >&2; exit 1; }
[[ $color =~ ^[0-9A-Fa-f]{6}$ ]] || { echo "-c wants a hex colour like F2F2F2, got: $color" >&2; exit 1; }

for src in "$@"; do
  [ -f "$src" ] || { echo "skip (not a file): $src" >&2; continue; }
  out="${src%.*}-${W}x${H}.jpg"
  w=$(sips -g pixelWidth "$src" | awk '/pixelWidth/ {print $2}')
  h=$(sips -g pixelHeight "$src" | awk '/pixelHeight/ {print $2}')

  # Largest size that fits inside WxH with the same shape, never enlarged.
  read -r nw nh < <(awk -v w="$w" -v h="$h" -v W="$W" -v H="$H" 'BEGIN {
    s = W / w; if (H / h < s) s = H / h; if (s > 1) s = 1;
    nw = int(w * s + 0.5); nh = int(h * s + 0.5);
    if (nw > W) nw = W; if (nh > H) nh = H;
    print nw, nh }')

  # Convert to JPEG first (drops transparency), then scale, then pad.
  sips -s format jpeg -s formatOptions 95 "$src" --out "$out" >/dev/null
  sips --resampleHeightWidth "$nh" "$nw" "$out" >/dev/null
  sips --padToHeightWidth "$H" "$W" --padColor "$color" "$out" >/dev/null 2>&1 # it prints a colour debug line
  echo "${w}x${h} -> $out"
done
