#!/bin/bash
# SessionStart: lists the handoffs saved in this project's HANDOFFS.md, so Claude
# can offer them (see "Project root" in global-instructions.md). Only the
# headings, since every session of the project runs this.
source="$(jq -r '.source // empty' 2>/dev/null)"
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
list="$("$HOME/.config/scripts/utils/handoffs.sh")"
[ -n "$list" ] || exit 0

ask="offer them in the picker with your first reply, and read only the section the user picks"
# The claude function in zshrc-config/ai/claude.zsh sets CLAUDE_HANDOFF_ASKED
# after asking in Rex. A resumed or compacted session already has its work.
case "$source:${CLAUDE_HANDOFF_ASKED:-}" in
  startup:1 | resume:* | compact:* | fork:*)
    ask="the user already chose what to work on, so don't offer them unless asked"
    ;;
esac
printf 'Handoffs saved in %s (%s):\n%s\n' "$(head -n 1 <<<"$list")" "$ask" "$(tail -n +2 <<<"$list" | sed 's/^/- /')"
