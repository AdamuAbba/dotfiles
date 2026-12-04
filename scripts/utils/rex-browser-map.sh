#!/bin/bash
# Remembers which URL each terminal-browser pane in Rex shows, so rex-resume can
# reopen it after a Rex server restart.
#   rex-browser-map.sh <rex session or a pane in it> <block> <url>   record a pane
#   rex-browser-map.sh --forget <block>              forget it
dir="${REX_CLAUDE_STATE:-$HOME/.local/state/rex-claude}/browsers"

if [ "${1:-}" = "--forget" ]; then
  [ -n "${2:-}" ] && rm -f "$dir/${2#block:}.json"
  exit 0
fi
[ "$#" -eq 3 ] || { echo "usage: rex-browser-map.sh <rex session or pane> <block> <url>" >&2; exit 1; }
session=$("$(dirname "$0")/rex-session.sh" "$1") || { echo "no Rex session for $1" >&2; exit 1; }
mkdir -p "$dir"
jq -n --arg rex_session "$session" --arg block "$2" --arg url "$3" \
  '{block: $block, rex_session: $rex_session, url: $url}' >"$dir/${2#block:}.json"

# Keep each recorded pane's tab list for rex-resume. Start the saver if it isn't running.
pgrep -qf '/rex-browser-tabs\.sh$' ||
  nohup "$(dirname "$0")/rex-browser-tabs.sh" >/dev/null 2>&1 &
