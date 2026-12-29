#!/bin/bash
# Shows this project's handoffs in Rex's picker and prints the first message for
# Claude, or nothing for "Start fresh". The claude function in
# zshrc-config/ai/claude.zsh runs it before starting Claude.
#
# Exits 3 when the project has no handoffs, 1 when the picker is closed without
# an answer, 2 when it can't be shown.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

list="$("$SCRIPT_DIR/handoffs.sh")"
[ -n "$list" ] || exit 3
file="$(head -n 1 <<<"$list")"

prompt="$(tail -n +2 <<<"$list" | jq -Rnc --arg project "$(basename "$(dirname "$file")")" '{
  title: "Handoffs in \($project)",
  items: ([{id: "fresh", title: "Start fresh", detail: "opens Claude as usual"}]
    + [inputs | {id: "handoff:\(.)", title: ., detail: "Claude reads it and continues"}])
}')"
answer="$("$SCRIPT_DIR/rex-pick.sh" "$prompt")"

[ "$answer" = fresh ] && exit 0
printf 'Continue the handoff "%s" from %s. I picked it at the start, so go straight to it.\n' "${answer#handoff:}" "$file"
