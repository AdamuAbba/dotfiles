#!/bin/bash
# Keeps the tab list of each terminal-browser pane that rex-browser-map.sh
# recorded, so rex-resume can reopen every tab after a Rex server restart.
# rex-browser-map.sh starts it in the background; it saves every 30 seconds
# and stops once no pane is recorded.
#   rex-browser-tabs.sh          keep saving
#   rex-browser-tabs.sh --once   save once and exit
dir="${REX_CLAUDE_STATE:-$HOME/.local/state/rex-claude}/browsers"

save_tabs() {
  local browsers file block tabs
  browsers=$(terminal-browser ls --all --json 2>/dev/null) || return
  for file in "$dir"/*.json; do
    [ -e "$file" ] || continue
    block=$(jq -r '.block' "$file")
    tabs=$(jq -c --arg block "$block" \
      '[.browsers[] | select(.pane.pane == $block) | .tabs[] | {url, active}]' <<<"$browsers")
    # A pane whose browser isn't running, such as right after a restart, keeps its last list
    [ "$tabs" = "[]" ] && continue
    jq --argjson tabs "$tabs" '.tabs = $tabs' "$file" >"$file.tmp" || continue
    # The browser may have quit and its record been forgotten in the meantime
    if [ -e "$file" ]; then mv "$file.tmp" "$file"; else rm -f "$file.tmp"; fi
  done
}

if [ "${1:-}" = "--once" ]; then
  save_tabs
  exit 0
fi
while compgen -G "$dir/*.json" >/dev/null; do
  save_tabs
  sleep 30
done
