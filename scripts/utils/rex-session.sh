#!/bin/bash
# Prints the ID of the Rex session that holds a pane, or fails outside Rex. Rex
# terminals set only REX_BLOCK. Pass a session ID and it is printed as it is.
#   rex-session.sh [<block or session>]   default: $REX_BLOCK
target="${1:-${REX_BLOCK:-}}"
case "$target" in
  session:*) echo "$target" ;;
  # A server that has stopped must not be started just to ask
  block:*) REX_BLOCK="$target" rex whoami --autostart=false --json 2>/dev/null | jq -er '.session_id // empty' ;;
  *) exit 1 ;;
esac
