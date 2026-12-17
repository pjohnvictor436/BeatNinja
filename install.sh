#!/bin/bash
# BeatNinja installer for DaVinci Resolve on Apple Silicon Macs.
#   curl -fsSL https://raw.githubusercontent.com/pjohnvictor436/BeatNinja/main/install.sh | bash
# It installs (or updates) BeatNinja. It never asks for a password and installs nothing outside your own user folder.
# Activation happens inside Resolve: paste your key in BeatNinja's Licence tab and press Activate (needs internet once).
set -euo pipefail

REPO="pjohnvictor436/BeatNinja"
BN="$HOME/Library/Application Support/BeatNinja"
SCRIPTS="$HOME/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts"
MENU="$SCRIPTS/Utility/BeatNinja"   # Workspace > Scripts > BeatNinja > BeatNinja (Utility = all Resolve pages)
RESOLVE_APP="/Applications/DaVinci Resolve/DaVinci Resolve.app"
PY_LINK="https://www.python.org/ftp/python/3.13.17/python-3.13.17-macos11.pkg"
MIN_MACOS=14

say() { printf '%s\n' "$*"; }
stop() { say ""; say "BeatNinja: $*"; exit 1; }

# ---- checks (nothing is installed until these pass) ----
[ "$(uname -s)" = "Darwin" ] || stop "BeatNinja needs a Mac."
[ "$(uname -m)" = "arm64" ] || stop "BeatNinja needs an Apple Silicon Mac (M1 or newer)."
MACOS=$(sw_vers -productVersion)
[ "${MACOS%%.*}" -ge "$MIN_MACOS" ] || stop "BeatNinja needs macOS $MIN_MACOS (Sonoma) or newer. This Mac has macOS $MACOS.
  Update it in System Settings > General > Software Update, then run this line again."

RESOLVE_VER=""
if [ -d "$RESOLVE_APP" ]; then
  RESOLVE_VER=$(/usr/bin/defaults read "$RESOLVE_APP/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo "")
fi

# Which Python can Resolve run BeatNinja with? Resolve 21.1 and newer bring their own; older Resolve needs python.org.
PY_OK=""
for v in 3.11 3.12 3.13 3.14 3.15; do
  if [ -x "/Library/Frameworks/Python.framework/Versions/$v/bin/python$v" ]; then PY_OK="Python $v"; fi
done
RES_MAJOR=$(printf '%s' "$RESOLVE_VER" | cut -d. -f1); RES_MINOR=$(printf '%s' "$RESOLVE_VER" | cut -d. -f2)
if [ -z "$PY_OK" ] && [ -n "$RES_MAJOR" ] && [ -d "$RESOLVE_APP/Contents/Resources/ResolvePython" ]; then
  if [ "$RES_MAJOR" -gt 21 ] || { [ "$RES_MAJOR" -eq 21 ] && [ "${RES_MINOR:-0}" -ge 1 ]; }; then PY_OK="Resolve's own Python"; fi
fi

# ---- download and install into your user folder ----
say "Downloading BeatNinja..."
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
if [ -n "${BN_TARBALL:-}" ]; then
  cp "$BN_TARBALL" "$TMP/bn.tar.gz"   # local test of a release before it is uploaded
else
  curl -fL --progress-bar "https://github.com/$REPO/releases/latest/download/BeatNinja-mac.tar.gz" -o "$TMP/bn.tar.gz" \
    || stop "the download failed. Check the internet connection and run the line again."
fi

say "Installing..."
mkdir -p "$TMP/new"
tar -xzf "$TMP/bn.tar.gz" -C "$TMP/new"
[ -f "$TMP/new/BeatNinja.py" ] || stop "the download was incomplete. Run the line again."
if [ -f "$BN/licence.key" ]; then cp "$BN/licence.key" "$TMP/new/licence.key"; fi
if [ -d "$BN/caches" ]; then mv "$BN/caches" "$TMP/new/caches"; fi
rm -rf "$BN.old"
if [ -d "$BN" ]; then mv "$BN" "$BN.old"; fi
mkdir -p "$(dirname "$BN")"
mv "$TMP/new" "$BN"
rm -rf "$BN.old"
xattr -dr com.apple.quarantine "$BN" 2>/dev/null || true
mkdir -p "$MENU"
cp "$BN/BeatNinja.py" "$MENU/BeatNinja.py"
rm -f "$SCRIPTS/Comp/BeatNinja.py"   # where BeatNinja 0.6.1 and older put it: no second menu item

# ---- what next, in plain words ----
say ""
say "BeatNinja $(cat "$BN/VERSION" 2>/dev/null || echo "") is installed."
if [ -z "$RESOLVE_VER" ]; then
  say ""
  say "Note: DaVinci Resolve was not found in Applications. BeatNinja runs inside DaVinci Resolve."
fi
if [ -z "$PY_OK" ]; then
  say ""
  say "One more step: your DaVinci Resolve${RESOLVE_VER:+ $RESOLVE_VER} needs Python to run plugins like BeatNinja."
  say "  1. Download it from python.org (official, free): $PY_LINK"
  say "  2. Open the downloaded file and install it like any app."
  say "  3. Restart DaVinci Resolve."
fi
say ""
say "Open DaVinci Resolve, then Workspace > Scripts > BeatNinja > BeatNinja."
if [ ! -f "$BN/licence.key" ]; then
  say "The first time, open the Licence tab, paste your key (BN-XXXX-XXXX-XXXX-XXXX) and press Activate."
fi
