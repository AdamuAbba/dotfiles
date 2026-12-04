#!/bin/bash
# Reopen the terminal-browser panes after a Rex server restart, with their tabs.
# Rex resumes Claude Code by itself (server preview.25 and later), but a browser
# comes back as an empty shell. rex-browser-map.sh records the browsers.
# --dry-run prints what would happen.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"
. "$SCRIPT_DIR/tb-helpers.sh"

dir="${REX_CLAUDE_STATE:-$HOME/.local/state/rex-claude}"
dry_run=false
[ "${1:-}" = "--dry-run" ] && dry_run=true

# Prints the program in front in a pane, or fails if the pane is gone
foreground_in() {
  local process
  process=$(rex block call -s "$1" -b "$2" process 2>/dev/null) || return 1
  jq -r '.foreground.name' <<<"$process"
}

# A restart leaves a browser's pane as an empty shell, so start the browser in it again.
for file in "$dir"/browsers/*.json; do
  [ -e "$file" ] || continue
  block=$(jq -r '.block' "$file")
  rex_session=$(jq -r '.rex_session' "$file")
  # rex-browser-tabs.sh saves the tabs as they are; a pane it hasn't saved yet has only
  # the URL it opened with
  url=$(jq -r '.tabs[0].url // .url' "$file")
  tabs=$(jq '.tabs // [] | length' "$file")

  if ! foreground=$(foreground_in "$rex_session" "$block"); then
    warning "$url: pane no longer exists, forgetting it"
    $dry_run || rm -f "$file"
    continue
  fi
  case "$foreground" in
    zsh | bash | sh | fish) ;;
    *)
      info "$url: skipped, pane is running $foreground"
      continue
      ;;
  esac
  if $dry_run; then
    info "$url: would reopen$([ "$tabs" -gt 1 ] && echo " with $((tabs - 1)) more tab(s)")"
    continue
  fi
  tb_start_with_tabs "$rex_session" "$block" "$(jq -c '.tabs // [{url: .url, active: true}]' "$file")" &&
    success "$url: reopened$([ "$tabs" -gt 1 ] && echo " with $((tabs - 1)) more tab(s)")"
done
