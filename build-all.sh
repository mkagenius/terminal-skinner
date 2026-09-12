#!/usr/bin/env bash
#
# build-all.sh — build multiple clones from a brands file in one go.
#
# Brands file format (one clone per line, '#' comments allowed):
#   NAME|BUNDLE_ID|ICON_PNG|TRAY_PNG
# TRAY_PNG is optional (leave empty for none). ICON_PNG may be a raw glyph
# or a pre-composed tile; see make-tiles.py to add colored bezels.
#
# Usage:
#   ./build-all.sh brands.txt [--out DIR]
#
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BRANDS_FILE="${1:?usage: ./build-all.sh brands.txt [--out DIR]}"
shift || true
OUT_ARGS=("$@")

[[ -f "$BRANDS_FILE" ]] || { echo "brands file not found: $BRANDS_FILE" >&2; exit 1; }

while IFS='|' read -r name id icon tray; do
  # skip blank lines and comments
  [[ -z "${name// }" || "${name#\#}" != "$name" ]] && continue
  name="${name//[[:space:]]/}"; id="${id//[[:space:]]/}"
  icon="${icon//[[:space:]]/}"; tray="${tray//[[:space:]]/}"

  args=(--name "$name" --id "$id" --force)
  [[ -n "$icon" ]] && args+=(--icon "$SCRIPT_DIR/$icon")
  [[ -n "$tray" ]] && args+=(--tray "$SCRIPT_DIR/$tray")
  args+=("${OUT_ARGS[@]}")

  echo "==== building $name ($id) ===="
  "$SCRIPT_DIR/clone-terminal.sh" "${args[@]}"
  echo
done < "$BRANDS_FILE"

echo "All clones built. Refreshing Dock/Finder..."
killall Dock 2>/dev/null || true
killall Finder 2>/dev/null || true
echo "Done."
