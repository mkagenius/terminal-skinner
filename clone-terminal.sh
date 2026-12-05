#!/usr/bin/env bash
#
# clone-terminal.sh — make a personal-use, renamed + re-iconed clone of an
# installed macOS terminal app (iTerm2 by default). Local use only.
#
# Each clone gets its own name, bundle identifier, icon, and (because the
# bundle id is unique) its own preferences — so clones coexist with each
# other and with your existing terminal.
#
# Usage:
#   ./clone-terminal.sh --name "FoxTerm" --id "com.example.foxterm" [options]
#
# Options:
#   --name   NAME     Display name of the clone (required)
#   --id     BUNDLEID Bundle identifier, must be unique (required)
#   --icon   PATH     Dock/Finder icon: .icns, OR .png (1024x1024 ideal)
#                     auto-converted to .icns. Optional.
#   --tray   PATH     Menu-bar ("tray") glyph .png -> template StatusItem.tiff.
#                     iTerm2-only (other apps have no StatusItem.tiff). Optional.
#   --source PATH     Source .app to clone (default: /Applications/iTerm.app)
#   --out    DIR      Where to place the clone (default: /Applications)
#   --force           Overwrite an existing clone at the destination.
#
# Examples:
#   ./clone-terminal.sh --name "FoxTerm" --id com.you.foxterm --icon fox.png
#   ./clone-terminal.sh --name "NovaTerm" --id com.you.novaterm \
#       --icon nova.png --tray nova-glyph.png
#
# NOTE: personal use only. Clones are ad-hoc signed (not distributable).
set -euo pipefail

SOURCE_APP="/Applications/iTerm.app"
OUT_DIR="/Applications"
NAME=""
BUNDLE_ID=""
ICON=""
TRAY=""
FORCE=0

die() { echo "error: $*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --name)   NAME="$2"; shift 2 ;;
    --id)     BUNDLE_ID="$2"; shift 2 ;;
    --icon)   ICON="$2"; shift 2 ;;
    --tray)   TRAY="$2"; shift 2 ;;
    --source) SOURCE_APP="$2"; shift 2 ;;
    --out)    OUT_DIR="$2"; shift 2 ;;
    --force)  FORCE=1; shift ;;
    -h|--help) sed -n '2,40p' "$0"; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
done

[[ -n "$NAME" ]]      || die "--name is required"
[[ -n "$BUNDLE_ID" ]] || die "--id is required"
[[ -d "$SOURCE_APP" ]]|| die "source app not found: $SOURCE_APP"

PLISTBUDDY="/usr/libexec/PlistBuddy"
DEST_APP="$OUT_DIR/$NAME.app"

echo "==> Cloning '$SOURCE_APP'"
echo "    name      : $NAME"
echo "    bundle id : $BUNDLE_ID"
echo "    icon      : ${ICON:-<keep original>}"
echo "    dest      : $DEST_APP"

# --- guard against clobbering ---------------------------------------------
if [[ -e "$DEST_APP" ]]; then
  if [[ "$FORCE" -eq 1 ]]; then
    echo "==> Removing existing $DEST_APP (--force)"
    rm -rf "$DEST_APP"
  else
    die "destination already exists: $DEST_APP (use --force to overwrite)"
  fi
fi

# --- copy ------------------------------------------------------------------
echo "==> Copying app bundle..."
# -c preserves metadata; use ditto to keep resource forks / symlinks intact
ditto "$SOURCE_APP" "$DEST_APP"

INFO_PLIST="$DEST_APP/Contents/Info.plist"
[[ -f "$INFO_PLIST" ]] || die "Info.plist not found in clone"

# --- rebrand Info.plist ----------------------------------------------------
echo "==> Rewriting Info.plist identity..."
set_plist() {
  # set_plist <key> <value>  — add or update
  local key="$1" val="$2"
  if $PLISTBUDDY -c "Print :$key" "$INFO_PLIST" >/dev/null 2>&1; then
    $PLISTBUDDY -c "Set :$key $val" "$INFO_PLIST"
  else
    $PLISTBUDDY -c "Add :$key string $val" "$INFO_PLIST"
  fi
}

set_plist "CFBundleIdentifier" "$BUNDLE_ID"
set_plist "CFBundleName"        "$NAME"
set_plist "CFBundleDisplayName" "$NAME"

# --- icon ------------------------------------------------------------------
if [[ -n "$ICON" ]]; then
  [[ -f "$ICON" ]] || die "icon file not found: $ICON"
  RES_DIR="$DEST_APP/Contents/Resources"

  # Use a UNIQUE icon filename per clone. Reusing the source app's internal
  # icon filename makes macOS Icon Services serve a stale cached image, so we
  # give each clone its own name derived from the bundle id.
  UNIQUE_ICON="AppIcon_$(echo "$BUNDLE_ID" | tr '.' '_')"
  ICON_KEY="$UNIQUE_ICON.icns"
  TARGET_ICNS="$RES_DIR/$ICON_KEY"

  # Remove the source app's original .icns file(s) so nothing stale lingers.
  OLD_ICON_KEY="$($PLISTBUDDY -c "Print :CFBundleIconFile" "$INFO_PLIST" 2>/dev/null || echo "")"
  if [[ -n "$OLD_ICON_KEY" && -f "$RES_DIR/${OLD_ICON_KEY%.icns}.icns" ]]; then
    rm -f "$RES_DIR/${OLD_ICON_KEY%.icns}.icns"
  fi

  # iTerm also ships the app icon inside a compiled asset catalog (Assets.car),
  # which can OVERRIDE the loose .icns on modern macOS. Remove it so our icon wins.
  if [[ -f "$RES_DIR/Assets.car" ]]; then
    echo "==> Removing Assets.car (contains overriding app-icon rendition)"
    rm -f "$RES_DIR/Assets.car"
  fi
  # CFBundleIconName points at the asset-catalog icon; drop it so only the file is used.
  $PLISTBUDDY -c "Delete :CFBundleIconName" "$INFO_PLIST" 2>/dev/null || true

  case "$ICON" in
    *.icns)
      echo "==> Installing icon (.icns) as $ICON_KEY"
      cp "$ICON" "$TARGET_ICNS"
      ;;
    *.png)
      echo "==> Converting PNG -> .icns as $ICON_KEY"
      TMP_ICONSET="$(mktemp -d)/icon.iconset"
      mkdir -p "$TMP_ICONSET"
      for sz in 16 32 128 256 512; do
        sips -z $sz $sz     "$ICON" --out "$TMP_ICONSET/icon_${sz}x${sz}.png"   >/dev/null
        sips -z $((sz*2)) $((sz*2)) "$ICON" --out "$TMP_ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
      done
      iconutil -c icns "$TMP_ICONSET" -o "$TARGET_ICNS"
      rm -rf "$(dirname "$TMP_ICONSET")"
      ;;
    *) die "icon must be .icns or .png" ;;
  esac

  # point Info.plist at the uniquely-named icon we wrote
  set_plist "CFBundleIconFile" "$UNIQUE_ICON"
fi

# --- menu-bar / tray (StatusItem) icon ------------------------------------
# The macOS menu-bar ("tray") status item is a loose template image inside
# Resources. iTerm2 names it StatusItem.tiff. Other apps may name it
# differently or not have one — we replace it only if present.
if [[ -n "$TRAY" ]]; then
  [[ -f "$TRAY" ]] || die "tray glyph not found: $TRAY"
  STATUS_TIFF="$DEST_APP/Contents/Resources/StatusItem.tiff"
  SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
  if [[ -f "$STATUS_TIFF" ]]; then
    echo "==> Building menu-bar (tray) template icon -> StatusItem.tiff"
    python3 "$SCRIPT_DIR/make-statusitem.py" "$TRAY" "$STATUS_TIFF"
  else
    echo "==> WARNING: no StatusItem.tiff in this app (menu-bar icon is iTerm2-specific)."
    echo "    Skipping tray icon. The Dock/Finder icon was still applied."
  fi
fi

# --- re-sign ---------------------------------------------------------------
# Editing the bundle invalidated the original signature; ad-hoc re-sign so
# macOS will launch it. Personal-use only (not distributable).
echo "==> Ad-hoc re-signing (this can take a moment)..."
codesign --remove-signature "$DEST_APP" 2>/dev/null || true
codesign --force --deep --sign - "$DEST_APP"

# refresh Launch Services / Dock so the new name+icon show up
echo "==> Refreshing icon caches..."
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -f "$DEST_APP" 2>/dev/null || true
touch "$DEST_APP"

echo ""
echo "✅ Done: $DEST_APP"
echo "   Open it with:  open \"$DEST_APP\""
echo "   Its prefs live under bundle id: $BUNDLE_ID (separate from other clones)"
