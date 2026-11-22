#!/bin/sh
# Sync the Rex Mac app's look (compact view, themes, tabs, sidebar) through
# dotfiles. init.lua can't hold these: the app keeps them in its own macOS
# preferences (com.superlogical.rex), not in a file.
#
#   app-prefs.sh save   copy this Mac's settings into app-prefs.plist
#   app-prefs.sh load   apply app-prefs.plist to this Mac (restarts Rex)
#
# Only the Workspace.* keys travel. Per-machine ones (client label, Remote
# Control, saved hosts, Tailscale) stay put.
set -e

[ "$(uname)" = Darwin ] || { echo "app-prefs: macOS only"; exit 0; }

DOMAIN=com.superlogical.rex
DIR="$(cd "$(dirname "$0")" && pwd -P)"
PLIST="$DIR/app-prefs.plist"

case "$1" in
save)
    defaults export "$DOMAIN" - | /usr/bin/python3 -c '
import plistlib, sys
d = plistlib.loads(sys.stdin.buffer.read())
# Session state, not settings.
skip = {"Workspace.lastFocusedSession", "Workspace.programActivitySeen"}
keep = {k: v for k, v in d.items() if k.startswith("Workspace.") and k not in skip}
sys.stdout.buffer.write(plistlib.dumps(keep))
' > "$PLIST"
    echo "Saved Rex app settings to $PLIST"
    ;;
load)
    [ -f "$PLIST" ] || { echo "app-prefs: no $PLIST"; exit 1; }
    [ -d /Applications/Rex.app ] || { echo "app-prefs: Rex.app not installed, skipping"; exit 0; }
    # The app reads these at launch, so quit it first and reopen after.
    running=false
    if pgrep -x Rex > /dev/null; then
        running=true
        osascript -e 'quit app "Rex"'
        sleep 2
    fi
    # Merge into the current prefs instead of replacing them, so the
    # per-machine keys survive.
    tmp="$(mktemp)"
    defaults export "$DOMAIN" - 2>/dev/null | /usr/bin/python3 -c '
import plistlib, sys
raw = sys.stdin.buffer.read()
cur = plistlib.loads(raw) if raw.strip() else {}
cur.update(plistlib.load(open(sys.argv[1], "rb")))
sys.stdout.buffer.write(plistlib.dumps(cur))
' "$PLIST" > "$tmp"
    defaults import "$DOMAIN" "$tmp"
    rm -f "$tmp"
    $running && open -a Rex
    echo "Loaded Rex app settings from $PLIST"
    ;;
*)
    echo "usage: $0 save|load"
    exit 1
    ;;
esac
