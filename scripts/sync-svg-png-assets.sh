#!/usr/bin/env bash
# Regenerate PNG exports from svg/, refresh png/, and sync latest_<kind>.* at repo root.
# Accepts svg/YYYY_MM_DD_<kind>.svg for any <kind> (e.g. raw, grid, somethingnew).
# Every SVG is rasterized at 1800x900 and 3600x1800 (both sizes for every kind).
# Bash 3.2+ compatible (no associative arrays).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

SVG_DIR="svg"
PNG_DIR="png"
mkdir -p "$PNG_DIR"

shopt -s nullglob

# --- Rasterize every dated SVG at both sizes: YYYY_MM_DD_<kind>.svg ---
for f in "$SVG_DIR"/*.svg; do
  base="$(basename "$f")"
  if [[ "$base" =~ ^([0-9]{4}_[0-9]{2}_[0-9]{2})_(.+)\.svg$ ]]; then
    date_part="${BASH_REMATCH[1]}"
    kind="${BASH_REMATCH[2]}"
    for dims in "1800 900" "3600 1800"; do
      read -r w h <<<"$dims"
      out="$PNG_DIR/${w}x${h}_${date_part}_${kind}.png"
      rsvg-convert -w "$w" -h "$h" "$f" -o "$out"
    done
  fi
done

# --- Drop PNGs whose source SVG is gone ---
for png in "$PNG_DIR"/*.png; do
  [[ -e "$png" ]] || continue
  base="$(basename "$png")"
  if [[ "$base" =~ ^([0-9]+)x([0-9]+)_([0-9]{4}_[0-9]{2}_[0-9]{2})_(.+)\.png$ ]]; then
    date_part="${BASH_REMATCH[3]}"
    kind="${BASH_REMATCH[4]}"
    src="$SVG_DIR/${date_part}_${kind}.svg"
    [[ -f "$src" ]] || rm -f "$png"
  fi
done

# --- Latest stamp yyyy_mm_dd (lexicographic = chronological for this format) ---
latest=""
for f in "$SVG_DIR"/*.svg; do
  base="$(basename "$f")"
  if [[ "$base" =~ ^([0-9]{4}_[0-9]{2}_[0-9]{2})_(.+)\.svg$ ]]; then
    d="${BASH_REMATCH[1]}"
    if [[ -z "$latest" ]] || [[ "$d" > "$latest" ]]; then
      latest="$d"
    fi
  fi
done

# Remove previous latest copies (any kind / any legacy single-size png names).
rm -f latest_*.svg latest_*.png 1800x900_latest_*.png 3600x1800_latest_*.png

if [[ -n "$latest" ]]; then
  for f in "$SVG_DIR/${latest}"_*.svg; do
    [[ -e "$f" ]] || continue
    base="$(basename "$f")"
    [[ "$base" =~ ^${latest}_(.+)\.svg$ ]] || continue
    kind="${BASH_REMATCH[1]}"
    cp "$f" "latest_${kind}.svg"
    for dims in "1800 900" "3600 1800"; do
      read -r w h <<<"$dims"
      png_src="$PNG_DIR/${w}x${h}_${latest}_${kind}.png"
      if [[ -f "$png_src" ]]; then
        cp "$png_src" "${w}x${h}_latest_${kind}.png"
      fi
    done
  done

  # README.txt — line starting with "Latest update:" or "Newest map:"
  IFS=_ read -r readme_y readme_m readme_d <<<"$latest"
  months=( "" January February March April May June July August September October November December )
  readme_mi=$((10#$readme_m))
  readme_day=$((10#$readme_d))
  if [[ -f README.txt ]] && grep -qE '^(Latest update|Newest map):' README.txt; then
    if grep -q '^Newest map:' README.txt; then
      readme_line="Newest map: ${readme_day} ${months[$readme_mi]} ${readme_y}"
    else
      readme_line="Latest update: ${readme_day} ${months[$readme_mi]} ${readme_y}"
    fi
    awk -v line="$readme_line" '/^(Latest update|Newest map):/{print line; next} {print}' README.txt >README.txt.tmp
    mv README.txt.tmp README.txt
  fi
fi
