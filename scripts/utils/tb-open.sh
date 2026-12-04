#!/bin/bash
# Opens a page as a background tab in the Rex session's terminal-browser, so each
# session keeps one browser. A session with no browser yet gets one in a new
# background Rex tab named "Browser", recorded for rex-resume.
#   tb-open.sh <rex session, or a pane in it such as $REX_BLOCK> <url>
# Prints the browser's key and the page's tab id, for
# terminal-browser action --browser <key> --tab <id>.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

[ "$#" -eq 2 ] || { echo "usage: tb-open.sh <rex session or pane> <url>" >&2; exit 1; }
url="$2"
session=$("$SCRIPT_DIR/rex-session.sh" "$1") || { error "no Rex session for $1"; exit 1; }

# Prints the key of the session's oldest browser, or nothing
session_browser() {
  local blocks
  blocks=$(rex block ls -s "$session" -q --short=false 2>/dev/null)
  terminal-browser ls --all --json 2>/dev/null |
    jq -r --arg blocks "$blocks" '($blocks | split("\n")) as $blocks
      | [.browsers[] | select(.pane.pane as $pane | $blocks | index($pane))]
      | sort_by(.key | split("-") | map(tonumber)) | .[0].key // empty'
}

key=$(session_browser)
if [ -n "$key" ]; then
  front=$(terminal-browser ls --all --json |
    jq -r --arg key "$key" '.browsers[] | select(.key == $key) | .tabs[] | select(.active) | .id')
  # new-tab brings the page to the front; put back the tab that was there
  tab=$(terminal-browser new-tab --browser "$key" "$url" | sed -n 's/^opened tab \([0-9]*\) in .*/\1/p')
  [ -n "$tab" ] || { error "couldn't open $url in $key"; exit 1; }
  [ -n "$front" ] && terminal-browser action --browser "$key" --tab "$front" --follow -- get url >/dev/null
  echo "$key $tab"
  exit 0
fi

block=$(rex window new -s "$session" "Browser" --focus=false --json -- terminal-browser "$url" |
  jq -r '.block_ids[0] // empty')
[ -n "$block" ] || { error "couldn't open a Rex tab for $url"; exit 1; }
"$SCRIPT_DIR/rex-browser-map.sh" "$session" "$block" "$url"
# The browser lists itself once it has started, within a few seconds
for _ in $(seq 40); do
  key=$(session_browser)
  [ -n "$key" ] && break
  sleep 0.5
done
[ -n "$key" ] || { error "the browser for $url didn't start within 20 seconds"; exit 1; }
echo "$key 1"
