#!/bin/bash
# SessionStart: lists the handoff docs saved in this repo's main checkout, so
# Claude can offer them (see "Handoff docs" in global-instructions.md). Linked
# worktrees share the main checkout's .handoff/, which rsn never deletes.
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || exit 0
dir="$(dirname "$common")/.handoff"
docs="$(find "$dir" -maxdepth 1 -type f -name '*.md' 2>/dev/null | sort)"
[ -n "$docs" ] || exit 0
printf 'Handoff docs saved in this repo (offer them in the picker before starting):\n%s\n' "$docs"
