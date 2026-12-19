#!/bin/bash
# BeatNinja uninstaller for DaVinci Resolve on Macs.
#   curl -fsSL https://raw.githubusercontent.com/pjohnvictor436/BeatNinja/main/uninstall.sh | bash
# It removes BeatNinja and everything it made: the program, the menu entry, the saved licence, song analyses,
# problem reports, tips and logs. No internet needed. Your key stays yours: reinstall and BeatNinja is licensed again.
# It never asks for a password and touches nothing outside your own user folder (and song analyses beside your songs).
set -uo pipefail

APP_SUPPORT="$HOME/Library/Application Support"
BN="$APP_SUPPORT/BeatNinja"
SCRIPTS="$APP_SUPPORT/Blackmagic Design/DaVinci Resolve/Fusion/Scripts"

say() { printf '%s\n' "$*"; }

# BeatNinja DEV (the developer's own copy) shares the analyzer, the models and the licence; it is left working.
DEV=""
for f in "$SCRIPTS"/Utility/BeatNinja/BeatNinja\ DEV*.py; do [ -e "$f" ] && DEV=1; done

# ---- 1. the program, its menu entries and its own files ----
if [ -n "$DEV" ]; then
  # keep only what DEV borrows: analyzer, models, licence, song analyses, reports and tips
  for item in "$BN"/*; do
    case "$(basename "$item")" in analyzer|models|licence.key|caches|reports|tips.json) ;; *) rm -rf "$item";; esac
  done
else
  rm -rf "$BN"
fi
rm -rf "$BN.old" "$APP_SUPPORT/BeatNinja-update.log" "$APP_SUPPORT/Trimmer"
for f in "$SCRIPTS"/*/BeatNinja*.py "$SCRIPTS"/*/BeatNinja/*.py; do
  [ -e "$f" ] || continue
  case "$(basename "$f")" in "BeatNinja DEV"*) ;; *) rm -f "$f";; esac
done
for d in "$SCRIPTS"/*/BeatNinja; do [ -d "$d" ] && rmdir "$d" 2>/dev/null; done

# ---- 2. song analyses beside your songs, and BeatNinja's logs ----
if [ -z "$DEV" ]; then
  COUNT=0
  while IFS= read -r cache; do
    case "$cache" in *_AVE_CACHE.json|*.beatninja) [ -f "$cache" ] && rm -f "$cache" && COUNT=$((COUNT + 1));; esac
  done < <(for root in ${BN_CACHE_ROOTS:-"$HOME" /Volumes}; do
             [ -d "$root" ] && mdfind -onlyin "$root" 'kMDItemFSName == "*_AVE_CACHE.json" || kMDItemFSName == "*.beatninja"' 2>/dev/null
           done)
  rmdir "$HOME/Documents/BeatNinja Songs" 2>/dev/null
  [ "$COUNT" -gt 0 ] && say "Removed $COUNT song analysis files."
  LOGS="$HOME/Documents/AVE Logs"
  rm -f "$LOGS"/BN_*_FACTS_*.json "$LOGS"/AVE_*.log "$LOGS"/AVE_*.txt "$LOGS"/AVE_*.json 2>/dev/null
  rmdir "$LOGS" 2>/dev/null
  rm -f "$HOME/Documents/Trimmer Logs"/Trimmer_*.log 2>/dev/null
  rmdir "$HOME/Documents/Trimmer Logs" 2>/dev/null
  rm -rf "${TMPDIR:-/tmp}/Trimmer-$(id -u)" 2>/dev/null
fi

say ""
say "BeatNinja is removed from this Mac."
if [ -n "$DEV" ]; then
  say "BeatNinja DEV is still here, with the analyzer, models, licence and song analyses it uses."
fi
say "If DaVinci Resolve is open, restart it to clear the Scripts menu."
exit 0
