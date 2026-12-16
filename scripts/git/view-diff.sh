#!/bin/bash
#
# view-diff.sh - Open the current branch's changes in Neovim with codediff.nvim, the way a PR shows them
#
# Usage: view-diff.sh [base]
# Example: view-diff.sh              (merge base with upstream's default branch, or origin's without an upstream remote)
#          view-diff.sh origin/dev   (merge base with another branch)
#
# The diff runs from the merge base to the working tree, so the changed side is the real file on disk and
# language servers attach to it as in any other buffer. The base side comes from git and has none.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../utils/helpers.sh
. "$SCRIPT_DIR/../utils/helpers.sh"

# Prints upstream when the repo has that remote (a fork), origin otherwise
base_remote() {
  if git remote get-url upstream >/dev/null 2>&1; then
    echo upstream
  elif git remote get-url origin >/dev/null 2>&1; then
    echo origin
  else
    error "No upstream or origin remote; pass the base branch, e.g. view-diff.sh main" >&2
    exit 1
  fi
}

# Prints the remote's default branch as the remote reports it, e.g. master
default_branch() {
  git ls-remote --symref "$1" HEAD | sed -n 's|^ref: refs/heads/\(.*\)\tHEAD$|\1|p'
}

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  error "Not inside a git repository"
  exit 1
fi

base="${1:-}"
if [ -z "$base" ]; then
  remote=$(base_remote)
  branch=$(default_branch "$remote")
  if [ -z "$branch" ]; then
    error "Couldn't read the default branch of $remote"
    exit 1
  fi
  info "Fetching $remote/$branch"
  git fetch --quiet "$remote" "$branch"
  base="$remote/$branch"
fi

if ! git rev-parse --verify --quiet "$base^{commit}" >/dev/null; then
  error "Unknown base: $base"
  exit 1
fi

cd "$(git rev-parse --show-toplevel)"
merge_base=$(git merge-base "$base" HEAD)
# Committed, staged and unstaged changes since the merge base, plus new files git doesn't ignore
if git diff --quiet "$merge_base" && [ -z "$(git ls-files --others --exclude-standard | head -1)" ]; then
  info "No changes on $(git branch --show-current) since its merge base with $base"
  exit 0
fi

info "Diffing $(git branch --show-current) against its merge base with $base"
exec nvim -c "CodeDiff $base..."
