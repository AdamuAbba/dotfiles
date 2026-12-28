#!/bin/bash
# Runs a command with no terminal and shows the last line it printed as a macOS
# notification. Shows nothing for a command that worked and printed nothing.
#
# Usage: notify-result.sh <title> <command> [args...]
#   Rex's Lua can't show a notification, so plugins in rex/plugins/custom start
#   their scripts through this.

[ $# -ge 2 ] || {
  echo "Usage: notify-result.sh <title> <command> [args...]" >&2
  exit 2
}
title="$1"
shift

# Rex starts a plugin's commands without its own rex on PATH and with TERM=dumb, which
# has no colors for helpers.sh to read. The sed takes the colors out again.
command -v rex >/dev/null ||
  PATH="$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS:$PATH"
export PATH TERM=xterm-256color
output=$("$@" 2>&1)
status=$?
last=$(sed $'s/\x1b[[(][0-9;]*[A-Za-z]//g; s/^==> //' <<<"$output" | grep -v '^[[:space:]]*$' | tail -n 1)
if [ -z "$last" ]; then
  [ "$status" -ne 0 ] || exit 0
  last="Failed without a message (exit $status)"
fi

osascript -e 'on run argv' \
  -e 'display notification (item 2 of argv) with title (item 1 of argv)' \
  -e 'end run' "$title" "$last" >/dev/null
