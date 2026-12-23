#!/bin/bash
#
# Show a list in Rex's command palette and print the id of the item picked, or
# one id per line with "multiple": true.
#
# Usage: rex-pick.sh '<prompt>'
#   <prompt> is the JSON form of the table rex.ui.pick takes:
#   {"title": "Fruit", "items": ["Apple", {"id": "b", "title": "Banana"}]}
#
# Exits 1 when the prompt is closed without an answer, 2 when it can't be shown.
# The ask_pick action in rex/ask.lua does the asking.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

[ $# -eq 1 ] || {
  error "Usage: rex-pick.sh '<prompt JSON>'" >&2
  exit 2
}

#-- rex do gives up after 10 seconds by default; the prompt itself waits up to 5 minutes
reply="$(jq -cn --argjson prompt "$1" '{prompt: $prompt}' | rex --timeout 6m "do" ask_pick --args -)" || exit 2

case "$(jq -r '.reason // empty' <<<"$reply")" in
  "") jq -r '.answer | if type == "array" then .[] else . end' <<<"$reply" ;;
  cancelled | timeout) exit 1 ;;
  *)
    error "Rex couldn't show the list: $(jq -r '[.reason, .detail] | map(values) | join(", ")' <<<"$reply")" >&2
    exit 2
    ;;
esac
