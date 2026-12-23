#!/bin/bash
# Shows a page in the Rex session's terminal-browser and switches Rex to that
# browser's tab. A page that's already open is brought to the front and
# reloaded; otherwise tb-open.sh opens it.
#   tb-focus.sh <rex session, or a pane in it such as $REX_BLOCK> <url>
# Prints the browser's key and the page's tab id, like tb-open.sh.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

[ "$#" -eq 2 ] || { echo "usage: tb-focus.sh <rex session or pane> <url>" >&2; exit 1; }
url="$2"
session=$("$SCRIPT_DIR/rex-session.sh" "$1") || { error "no Rex session for $1"; exit 1; }

# Prints "<browser key> <tab id>" for the first tab in the session's browsers
# showing $url, or nothing. Ignores a trailing slash, an #anchor and the
# ?tab=readme-ov-file GitHub adds when you click a file tab on a repo's page
find_tab() {
  local blocks
  blocks=$(rex block ls -s "$session" -q --short=false 2>/dev/null)
  terminal-browser ls --all --json 2>/dev/null |
    jq -r --arg blocks "$blocks" --arg url "$url" '
      def page: sub("#.*"; "") | sub("\\?tab=[^&]*-ov-file$"; "") | rtrimstr("/");
      ($blocks | split("\n")) as $blocks
      | [.browsers[] | select(.pane.pane as $pane | $blocks | index($pane)) | .key as $key
         | .tabs[] | select((.url | page) == ($url | page)) | "\($key) \(.id)"] | .[0] // empty'
}

read -r key tab <<<"$(find_tab)"
if [ -n "$tab" ]; then
  terminal-browser action --browser "$key" --tab "$tab" --follow -- reload >/dev/null
else
  read -r key tab <<<"$("$SCRIPT_DIR/tb-open.sh" "$session" "$url")"
  [ -n "$tab" ] || { error "couldn't open $url"; exit 1; }
  terminal-browser action --browser "$key" --tab "$tab" --follow -- get url >/dev/null
fi
window=$(terminal-browser ls --all --json | jq -r --arg key "$key" '.browsers[] | select(.key == $key) | .pane.tab')
"$SCRIPT_DIR/rex-goto-window.sh" "$session" "$window" || exit 1
echo "$key $tab"
