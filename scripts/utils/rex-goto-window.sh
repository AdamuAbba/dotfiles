#!/bin/bash
# Switches the Rex app's screen to one tab (window) of a session. `rex window
# focus` only changes the server's active window and the app keeps its own tab
# selection, so this finds the tab's position and runs the app client's
# client.tab.goto.
#   rex-goto-window.sh <rex session, or a pane in it such as $REX_BLOCK> <window id>

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

[ "$#" -eq 2 ] || { echo "usage: rex-goto-window.sh <rex session or pane> <window id>" >&2; exit 1; }
window="$2"
session=$("$SCRIPT_DIR/rex-session.sh" "$1") || { error "no Rex session for $1"; exit 1; }

index=$(rex window ls -s "$session" --json |
  jq -r --arg w "$window" '.windows | map(.window_id) | index($w) | if . == null then empty else . + 1 end')
client=$(rex client ls | awk '/ app /{print $NF; exit}')
[ -n "$index" ] && [ -n "$client" ] || { error "couldn't find tab $window or the Rex app"; exit 1; }
rex -C "$client" "do" client.tab.goto index="$index" >/dev/null || { error "couldn't switch to tab $window"; exit 1; }
