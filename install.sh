#!/bin/bash
# BeatNinja installer for DaVinci Resolve on Apple Silicon Macs.
#   curl -fsSL https://raw.githubusercontent.com/pjohnvictor436/BeatNinja/main/install.sh | bash
# It installs (or updates) BeatNinja: every old version is removed first. It never asks for a password and installs nothing outside your own user folder.
# A Mac that is already licensed gets its licence back by itself. A new Mac: paste your key in BeatNinja's Licence tab.
set -euo pipefail

REPO="pjohnvictor436/BeatNinja"
BN="$HOME/Library/Application Support/BeatNinja"
SCRIPTS="$HOME/Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts"
MENU="$SCRIPTS/Utility/BeatNinja"   # Workspace > Scripts > BeatNinja > BeatNinja (Utility = all Resolve pages)
RESOLVE_APP="/Applications/DaVinci Resolve/DaVinci Resolve.app"
PY_LINK="https://www.python.org/ftp/python/3.13.17/python-3.13.17-macos11.pkg"
MIN_MACOS=14
MIN_RESOLVE=21.0.4   # the first Resolve that tells plugins which clips are selected

say() { printf '%s\n' "$*"; }
stop() { say ""; say "BeatNinja: $*"; exit 1; }

# ---- checks (nothing is installed until these pass) ----
[ "$(uname -s)" = "Darwin" ] || stop "BeatNinja needs a Mac."
[ "$(uname -m)" = "arm64" ] || stop "BeatNinja needs an Apple Silicon Mac."
MACOS=$(sw_vers -productVersion)
[ "${MACOS%%.*}" -ge "$MIN_MACOS" ] || stop "BeatNinja needs macOS $MIN_MACOS (Sonoma) or newer. This Mac has macOS $MACOS.
  Update it in System Settings > General > Software Update, then run this line again."

RESOLVE_VER=""
if [ -d "$RESOLVE_APP" ]; then
  RESOLVE_VER=$(/usr/bin/defaults read "$RESOLVE_APP/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo "")
fi
# older = the smaller of the two versions is this Mac's, and it isn't exactly the one needed
if printf '%s' "$RESOLVE_VER" | grep -qE '^[0-9]+(\.[0-9]+)*$' && [ "$RESOLVE_VER" != "$MIN_RESOLVE" ] &&
   [ "$(printf '%s\n%s\n' "$RESOLVE_VER" "$MIN_RESOLVE" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)" = "$RESOLVE_VER" ]; then
  stop "please update DaVinci Resolve first. BeatNinja needs DaVinci Resolve Studio $MIN_RESOLVE or newer. This Mac has $RESOLVE_VER.
  1. In Resolve, export your projects first (a project opened in a newer Resolve may not open in the old one again).
  2. Get the newest DaVinci Resolve Studio: https://www.blackmagicdesign.com/support/family/davinci-resolve-and-fusion
  3. Install it, then run this line again.
  Nothing was installed or changed."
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
# Every old version goes first. Kept: your licence, song analyses, report choice and tips (they aren't a version).
for keep in licence.key caches reports tips.json; do
  if [ -e "$BN/$keep" ]; then mv "$BN/$keep" "$TMP/new/$keep.keep"; fi
done
rm -rf "$BN" "$BN.old" "$(dirname "$BN")/BeatNinja-update.log"
for keep in licence.key caches reports tips.json; do
  if [ -e "$TMP/new/$keep.keep" ]; then rm -rf "$TMP/new/$keep"; mv "$TMP/new/$keep.keep" "$TMP/new/$keep"; fi
done
# old menu entries anywhere in Resolve's Scripts (0.6.1 used Comp; renamed copies); BeatNinja DEV is left alone
for f in "$SCRIPTS"/*/BeatNinja*.py "$SCRIPTS"/*/BeatNinja/*.py; do
  [ -e "$f" ] || continue
  case "$(basename "$f")" in "BeatNinja DEV"*) ;; *) rm -f "$f";; esac
done
mkdir -p "$(dirname "$BN")"
mv "$TMP/new" "$BN"
xattr -dr com.apple.quarantine "$BN" 2>/dev/null || true
mkdir -p "$MENU"
cp "$BN/BeatNinja.py" "$MENU/BeatNinja.py"

# No saved licence? Ask the licence server whether this Mac is already licensed (a reinstall), so no key is typed again.
if [ ! -f "$BN/licence.key" ]; then
  UUID=$(/usr/sbin/ioreg -rd1 -c IOPlatformExpertDevice | sed -n 's/.*"IOPlatformUUID" = "\(.*\)".*/\1/p' | head -1)
  if [ -n "$UUID" ]; then
    MACHINE=$(printf 'BN2:%s' "$UUID" | shasum -a 256 | cut -c1-32)
    NAME=$(/usr/sbin/scutil --get ComputerName 2>/dev/null | tr -d '"\\' || true)
    REPLY=$(printf '{"machine":"%s","mac_name":"%s","macos":"%s","resolve":"%s"}' "$MACHINE" "$NAME" "$MACOS" "$RESOLVE_VER" |
            /usr/bin/curl -sS --connect-timeout 5 --max-time 10 -X POST -H "Content-Type: application/json" \
            --data-binary @- "${BN_SERVER:-https://beatninja-licence.beatninja.workers.dev}/v1/restore" 2>/dev/null || true)
    LIC=$(printf '%s' "$REPLY" | grep -oE '"licence":"BN2\.[A-Za-z0-9_=-]+\.[A-Za-z0-9_=-]+"' | cut -d'"' -f4 || true)
    if [ -n "$LIC" ]; then
      printf '{"licence": "%s", "seen": %s}' "$LIC" "$(date +%s)" > "$BN/licence.key"
      RESTORED=1
    fi
  fi
fi

# ---- what next, in plain words ----
say ""
say "BeatNinja $(cat "$BN/VERSION" 2>/dev/null || echo "") is installed."
# The Mac App Store's Resolve sits straight in Applications and only lists scripts in its own private folder.
APPSTORE=""
for app in "/Applications/DaVinci Resolve.app" "/Applications/DaVinci Resolve Studio.app" "$RESOLVE_APP"; do
  if [ -e "$app/Contents/_MASReceipt" ]; then APPSTORE=1; fi
done
if [ -n "$APPSTORE" ]; then
  say ""
  say "Note: this Mac has DaVinci Resolve from the Mac App Store. BeatNinja may not show in its Scripts menu."
  say "If it doesn't, use DaVinci Resolve Studio from Blackmagic's website:"
  say "  https://www.blackmagicdesign.com/support/family/davinci-resolve-and-fusion"
elif [ -z "$RESOLVE_VER" ]; then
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
if [ -n "${RESTORED:-}" ]; then
  say "This Mac is already licensed, so there's no key to type."
elif [ ! -f "$BN/licence.key" ]; then
  say "This Mac isn't licensed yet. Open the Licence tab, paste your key (BN-XXXX-XXXX-XXXX-XXXX) and press Activate."
fi
