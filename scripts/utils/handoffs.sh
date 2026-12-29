#!/bin/bash
# Prints the path of this project's HANDOFFS.md, then the name of each handoff in
# it, one per line. Prints nothing when there are none.

file="$("$(dirname "$0")/project-root.sh")/HANDOFFS.md"
[ -f "$file" ] || exit 0
# A "## " line inside a fenced code block is not a heading
names="$(awk '/^ *```/ { fenced = !fenced } !fenced && /^## / { print substr($0, 4) }' "$file")"
[ -n "$names" ] || exit 0
printf '%s\n%s\n' "$file" "$names"
