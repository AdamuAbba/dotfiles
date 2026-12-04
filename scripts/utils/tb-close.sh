#!/bin/bash
# Closes one tab of a terminal-browser. Closing a browser's last tab leaves an
# empty browser in its pane, so for the last tab it closes the Rex tab holding the
# browser instead and forgets it for rex-resume.
#   tb-close.sh <browser key> <tab id>
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

[ "$#" -eq 2 ] || { echo "usage: tb-close.sh <browser key> <tab id>" >&2; exit 1; }
key="$1" tab="$2"

browser=$(terminal-browser ls --all --json 2>/dev/null | jq -c --arg key "$key" '.browsers[] | select(.key == $key)')
[ -n "$browser" ] || exit 0
if [ "$(jq '.tabs | length' <<<"$browser")" -gt 1 ]; then
  terminal-browser action --browser "$key" --tab "$tab" -- tab close >/dev/null
  exit 0
fi
window=$(jq -r '.pane.tab' <<<"$browser")
block=$(jq -r '.pane.pane' <<<"$browser")
# rex window close needs the window's session, which terminal-browser doesn't list
for session in $(rex session ls -q --short=false); do
  if rex block ls -s "$session" -q --short=false | grep -qx "$block"; then
    rex window close -s "$session" "$window" >/dev/null 2>&1
    break
  fi
done
"$SCRIPT_DIR/rex-browser-map.sh" --forget "$block"
