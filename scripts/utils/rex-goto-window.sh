#!/bin/bash
# Switches the Rex app's screen to one tab (window) of a session. `rex window
# focus` only changes the server's active window and the app keeps its own tab
# selection, so this runs the app client's session.select. It names the session
# too: client.tab.goto counts tabs in whichever session the app is showing.
#   rex-goto-window.sh <rex session, or a pane in it such as $REX_BLOCK> <window id>

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

[ "$#" -eq 2 ] || { echo "usage: rex-goto-window.sh <rex session or pane> <window id>" >&2; exit 1; }
window="$2"
session=$("$SCRIPT_DIR/rex-session.sh" "$1") || { error "no Rex session for $1"; exit 1; }

# session.select reports success even when the tab is gone, so look first
rex window ls -s "$session" --json | jq -e --arg w "$window" 'any(.windows[]; .window_id == $w)' >/dev/null ||
  { error "no tab $window in $session"; exit 1; }
client=$(rex client ls | awk '/ app /{print $NF; exit}')
[ -n "$client" ] || { error "couldn't find the Rex app"; exit 1; }
rex -C "$client" "do" session.select session_id="$session" window_id="$window" >/dev/null || { error "couldn't switch to tab $window"; exit 1; }
