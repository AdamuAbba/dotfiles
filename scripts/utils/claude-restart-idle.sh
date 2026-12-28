#!/bin/bash
# Restart the idle Claude Code sessions in Rex so they reload CLAUDE.md and the
# global instructions: exit each one and run claude --resume in the same pane.
# A session counts as idle when its prompt is empty and nothing runs in it.
# Sessions that are working or have background shells, monitors or subagents,
# half-typed prompts, open pickers and the pane running this script are left
# alone. rex-session-map.sh records the panes. --dry-run prints what
# would happen.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

dir="${REX_CLAUDE_STATE:-$HOME/.local/state/rex-claude}"
dry_run=false
case "${1:-}" in
"") ;;
--dry-run) dry_run=true ;;
*)
  echo "Usage: claude-restart-idle.sh [--dry-run]" >&2
  [ "$1" = "--help" ] || [ "$1" = "-h" ]
  exit
  ;;
esac

# Prints the program in front in a pane, or fails if the pane is gone
foreground_in() {
  local process
  process=$(rex block call -s "$1" -b "$2" process 2>/dev/null) || return 1
  jq -r '.foreground.name' <<<"$process"
}

# Prints why the Claude in a pane isn't idle, or nothing if it is. Background
# shells, monitors and a subagent's commands run as shell children of claude; a
# subagent that is thinking shows only as a ⏺ main row in the footer, below the
# last ─ rule. The prompt box (between the last two rules) must hold only ❯.
busy_reason() {
  local pid screen box footer
  pid=$(rex block call -s "$1" -b "$2" process 2>/dev/null | jq -r '.foreground.pid') || return 0
  if ps -o comm= -p "$(pgrep -d, -P "$pid")" 2>/dev/null | grep -qE '(^|/)(zsh|bash|sh)$'; then
    echo "background shell or command running"
    return 0
  fi
  screen=$(rex capture -s "$1" -b "$2" 2>/dev/null) || { echo "screen unreadable"; return 0; }
  footer=$(awk '/^─────/ { f = ""; next } { f = f $0 "\n" } END { printf "%s", f }' <<<"$screen")
  if grep -q '⏺ main' <<<"$footer"; then
    echo "subagent running"
  elif grep -qE '… \(|esc to interrupt' <<<"$screen"; then
    echo "working"
  else
    box=$(awk '/^─────/ { n++; b[n] = ""; next } NF { sub(/[[:space:]]+$/, ""); b[n] = b[n] $0 "\n" } END { printf "%s", b[n - 1] }' <<<"$screen")
    [ "$box" = "❯" ] || echo "something typed or a picker open"
  fi
}

# Waits up to $3 seconds for the pane's foreground program to match $4
wait_for_foreground() {
  local i
  for ((i = 0; i < $3 * 2; i++)); do
    [[ "$(foreground_in "$1" "$2")" =~ ^($4)$ ]] && return 0
    sleep 0.5
  done
  return 1
}

for file in "$dir"/*.json; do
  [ -e "$file" ] || continue
  block=$(jq -r '.block' "$file")
  rex_session=$(jq -r '.rex_session' "$file")
  session=$(jq -r '.session_id' "$file")
  cwd=$(jq -r '.cwd' "$file")
  transcript=$(jq -r '.transcript' "$file")
  name="${cwd/#$HOME/~}"

  if [ "$block" = "${REX_BLOCK:-}" ]; then
    info "$name: skipped, this script runs there"
    continue
  fi
  foreground=$(foreground_in "$rex_session" "$block") || continue
  [ "$foreground" = "claude" ] || continue
  reason=$(busy_reason "$rex_session" "$block")
  if [ -n "$reason" ]; then
    warning "$name: skipped, $reason"
    continue
  fi
  # A Claude that never got a prompt has no conversation to resume yet
  if [ -e "$transcript" ]; then
    printf -v command 'cd %q && claude --resume %q' "$cwd" "$session"
  else
    printf -v command 'cd %q && claude' "$cwd"
  fi
  if $dry_run; then
    info "$name: would run $command"
    continue
  fi

  rex send --submit -s "$rex_session" -b "$block" "/exit"
  if ! wait_for_foreground "$rex_session" "$block" 15 'zsh|bash|sh|fish'; then
    error "$name: Claude didn't exit within 15 seconds"
    continue
  fi
  rex send --submit -s "$rex_session" -b "$block" "$command"
  if wait_for_foreground "$rex_session" "$block" 15 claude; then
    success "$name: restarted"
  else
    error "$name: claude didn't start again; check the pane"
  fi
done
