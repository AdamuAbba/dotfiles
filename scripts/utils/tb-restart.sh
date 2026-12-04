#!/bin/bash
# Restarts every terminal-browser in Rex on the installed version, with the same
# tabs and the same tab in front, in the same Rex tab. All browsers share one
# daemon, and a running daemon keeps its old version until it stops.
# Stopping it closes each browser's pane, so a spare shell goes beside each one
# first and takes its place, and the browser starts again in that shell.
# --dry-run prints what would happen.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"
. "$SCRIPT_DIR/tb-helpers.sh"

dir="${REX_CLAUDE_STATE:-$HOME/.local/state/rex-claude}/browsers"
dry_run=false
[ "${1:-}" = "--dry-run" ] && dry_run=true

browsers=$(terminal-browser ls --all --json 2>/dev/null)
if [ "$(jq '.browsers // [] | length' <<<"$browsers")" -eq 0 ]; then
  info "No terminal-browser running, nothing to restart"
  exit 0
fi

# Prints "<block> <session>" for every pane in Rex
rex_blocks() {
  local session
  rex session ls -q --short=false 2>/dev/null | while read -r session; do
    rex block ls -s "$session" -q --short=false 2>/dev/null | sed "s|\$| $session|"
  done
}

blocks=$(rex_blocks)
restarts=()
while read -r browser; do
  block=$(jq -r '.pane.pane // empty' <<<"$browser")
  first=$(jq -r '.tabs[0].url' <<<"$browser")
  session=$(awk -v b="$block" '$1 == b { print $2 }' <<<"$blocks")
  if [ -z "$session" ]; then
    warning "$first: not in a Rex pane, so it closes and doesn't come back. Its tabs:"
    jq -r '.tabs[].url | "  " + .' <<<"$browser"
    continue
  fi
  count=$(jq '.tabs | length' <<<"$browser")
  if $dry_run; then
    info "$first: would restart$([ "$count" -gt 1 ] && echo " with $((count - 1)) more tab(s)")"
    continue
  fi
  spare=$(rex run -s "$session" -b "$block" --split right --focus=false --json -- zsh -il |
    jq -r '.block_ids[0] // empty')
  if [ -z "$spare" ]; then
    warning "$first: couldn't open a spare pane beside it, so it closes and doesn't come back"
    continue
  fi
  restarts+=("$(jq -c --arg session "$session" --arg spare "$spare" \
    '{session: $session, old: .pane.pane, spare: $spare, tabs: [.tabs[] | {url, active}]}' <<<"$browser")")
done < <(jq -c '.browsers[]' <<<"$browsers")
$dry_run && exit 0

terminal-browser shutdown >/dev/null || { error "terminal-browser shutdown failed"; exit 1; }
# terminal-browser shutdown leaves the agent-browser processes of older versions
# running, one for each earlier action session; stop them
current=$(readlink -f "$(command -v terminal-browser)" | sed -n 's|.*/Caskroom/terminal-browser/\([^/]*\)/.*|\1|p')
if [ -n "$current" ]; then
  pgrep -f '/Caskroom/terminal-browser/.*/agent-browser/bin/agent-browser$' | while read -r pid; do
    ps -o command= -p "$pid" | grep -q "/Caskroom/terminal-browser/$current/" || kill "$pid"
  done
fi

for restart in ${restarts[@]+"${restarts[@]}"}; do
  session=$(jq -r '.session' <<<"$restart")
  old=$(jq -r '.old' <<<"$restart")
  spare=$(jq -r '.spare' <<<"$restart")
  url=$(jq -r '.tabs[0].url' <<<"$restart")
  # The browser's pane closes once the daemon has stopped
  for _ in $(seq 20); do
    rex block call -s "$session" -b "$old" process >/dev/null 2>&1 || break
    sleep 0.5
  done
  "$SCRIPT_DIR/rex-browser-map.sh" --forget "$old"

  tabs=$(jq -c '.tabs' <<<"$restart")
  tb_start_with_tabs "$session" "$spare" "$tabs" || continue
  "$SCRIPT_DIR/rex-browser-map.sh" "$session" "$spare" "$url"
  # Save the tabs now, so rex-resume has all of them before rex-browser-tabs.sh runs
  jq --argjson tabs "$tabs" '.tabs = $tabs' "$dir/${spare#block:}.json" \
    >"$dir/${spare#block:}.json.tmp" && mv "$dir/${spare#block:}.json.tmp" "$dir/${spare#block:}.json"
  count=$(jq 'length' <<<"$tabs")
  success "$url: restarted$([ "$count" -gt 1 ] && echo " with $((count - 1)) more tab(s)")"
done
