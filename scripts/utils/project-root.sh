#!/bin/bash
# Prints the folder that holds a project's shared CLAUDE.md and HANDOFFS.md, for
# the folder it runs in. That is the folder around the main checkout when it
# holds only this repo and its worktrees (~/Documents/payjoin), or already has a
# HANDOFFS.md. Otherwise it is the main checkout itself (~/Documents/dotfiles),
# or the current folder outside git.

common_dir() {
  git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null
}

if ! common="$(common_dir .)"; then
  pwd -P
  exit 0
fi
main="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
parent="$(dirname "$main")"

if [ "$parent" = "$HOME" ] || [ "$parent" = / ]; then
  echo "$main"
  exit 0
fi
if [ ! -e "$parent/HANDOFFS.md" ]; then
  for dir in "$parent"/*/; do
    [ -e "$dir.git" ] || continue
    if [ "$(common_dir "$dir")" != "$common" ]; then
      echo "$main"
      exit 0
    fi
  done
fi
echo "$parent"
