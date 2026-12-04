#!/usr/bin/env bash
set -euo pipefail

#-- prefix s: fzf popup listing tmux sessions; new sessions start in the current pane's folder
#--   enter     -> switch to the highlighted session, or create one named what you typed if nothing matches
#--   alt-enter -> create a session named what you typed, even when it fuzzy-matches others
#--   ctrl-d    -> kill the highlighted session
#-- Session names can contain ':' (e.g. "rust-payjoin::feat-cut-through") and tmux targets read ':' as
#-- session:window, so each line starts with the session id ($N), which is hidden and used as the target
FORMAT=$'#{session_id}\t#{session_name}: #{session_windows} windows#{?session_attached, (attached),}'

#-- run-shell gets the tmux server's env, not zsh's, so point fzf at the shared opts file
export FZF_DEFAULT_OPTS_FILE="${FZF_DEFAULT_OPTS_FILE:-$HOME/.config/fzf/fzfrc}"

#-- Switch to the session with exactly this name, creating it first if there isn't one
#-- (alt-enter on a full existing name would otherwise fail with "duplicate session")
switch_or_create() {
  local id dir
  id="$(tmux list-sessions -F $'#{session_id}\t#{session_name}' | awk -F'\t' -v n="$1" '$2 == n { print $1 }')"
  if [ -z "$id" ]; then
    dir="$(tmux display-message -p -t "$TMUX_PANE" '#{pane_current_path}')"
    id="$(tmux new-session -d -P -F '#{session_id}' -s "$1" -c "$dir")"
  fi
  tmux switch-client -t "$id"
}

#-- Output is three lines: the typed query, the key pressed (empty for enter), the chosen line (empty
#-- when nothing matched). fzf exits 1 when nothing matches (a "create" case) and 130 on esc / ctrl-c
rc=0
out="$(
  tmux list-sessions -F "$FORMAT" |
    fzf \
      --tmux center,60%,50% \
      --border=rounded \
      --margin=0 \
      --list-border=none \
      --input-border=none \
      --prompt '' \
      --delimiter '\t' \
      --with-nth '2..' \
      --print-query \
      --expect alt-enter \
      --footer 'enter: switch   alt-enter: new session' \
      --footer-border=none \
      --bind 'result:ignore' \
      --bind "ctrl-d:execute-silent(tmux kill-session -t {1})+reload:tmux list-sessions -F '$FORMAT'"
)" || rc=$?
[ "$rc" -le 1 ] || exit 0

query="$(sed -n 1p <<<"$out")"
key="$(sed -n 2p <<<"$out")"
selected="$(sed -n 3p <<<"$out")"

if [ "$key" = "alt-enter" ] || [ -z "$selected" ]; then
  [ -z "$query" ] || switch_or_create "$query"
else
  tmux switch-client -t "${selected%%$'\t'*}"
fi
