#!/bin/bash
#
# pr-worktree.sh - Fetch a GitHub PR into a local branch and check it out in a sibling worktree
#
# Usage: pr-worktree.sh <pr-number>
# Example: pr-worktree.sh 1988   (run in ~/Documents/payjoin/rust-payjoin -> ~/Documents/payjoin/<pr-branch>)
#
# Then opens the Rex session <repo>::<worktree folder> for the review, creating it with a
# Claude tab running /pr-review and a shell tab if it doesn't exist yet.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../utils/helpers.sh
. "$SCRIPT_DIR/../utils/helpers.sh"

validate_args() {
  if [ $# -eq 0 ] || [ -z "${1:-}" ]; then
    error "Usage: pr-worktree.sh <pr-number>"
    exit 1
  fi

  case "$1" in
  *[!0-9]*)
    error "PR number must be a positive integer, got: $1"
    exit 1
    ;;
  esac

  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    error "Must be run inside a git repository"
    exit 1
  fi
}

detect_pr_remote() {
  if git remote get-url upstream >/dev/null 2>&1; then
    printf "upstream"
  elif git remote get-url origin >/dev/null 2>&1; then
    printf "origin"
  else
    error "No git remote configured (expected 'upstream' or 'origin')"
    exit 1
  fi
}

# Prints the PR's own branch name
pr_branch_name() {
  local pr_number="$1" remote="$2"
  gh pr view "$pr_number" -R "$(git remote get-url "$remote")" --json headRefName --jq .headRefName
}

#-- next to the current checkout; "feat/foo" becomes the folder "feat-foo"
worktree_path_for() {
  printf "%s/%s" "$(dirname "$(git rev-parse --show-toplevel)")" "${1//\//-}"
}

fail_if_exists() {
  if [ -e "$1" ]; then
    error "Already exists: $1"
    exit 1
  fi
}

checked_out_at() {
  grep -qxF "worktree $1" < <(git worktree list --porcelain)
}

#-- matches my session names, such as rust-payjoin::feat-cut-through. The repo part comes
#-- from the remote's URL because checkout folders don't always match it (p2poolv2-main)
review_session_name() {
  local url
  url="$(git remote get-url "$2")"
  url="${url%.git}"
  printf "%s::%s" "${url##*/}" "$(basename "$1")"
}

session_id_for() {
  rex ls --json | jq -r --arg name "$1" '.sessions[] | select(.label == $name) | .session_id' | head -n 1
}

open_review_session() {
  local worktree_path="$1" pr_number="$2" remote="$3" name session_id launch

  if ! command -v rex >/dev/null 2>&1; then
    warning "rex not found, skipping the review session"
    return
  fi

  name="$(review_session_name "$worktree_path" "$remote")"
  session_id="$(session_id_for "$name")"
  if [ -n "$session_id" ]; then
    info "Switching to Rex session ${name}..."
  else
    info "Creating Rex session ${name}..."
    #-- Claude needs ~/.zshrc for GITHUB_TOKEN (the github MCP server), which Rex's login shell skips.
    #-- Rex servers from preview.14 on read it with --interactive; older ones need zsh -ic instead.
    if grep -q -- '--interactive' < <(rex new --help 2>/dev/null); then
      launch=(--interactive -- claude "/pr-review ${pr_number}")
    else
      launch=(-- zsh -ic 'exec claude "$@"' zsh "/pr-review ${pr_number}")
    fi
    session_id="$(rex new "$name" -c "$worktree_path" --window Claude --json "${launch[@]}" | jq -er .session_id)"
    rex window new -s "$session_id" Terminal -c "$worktree_path" --focus=false >/dev/null
  fi
  rex "do" session.select session_id="$session_id" >/dev/null
}

main() {
  validate_args "$@"

  local pr_number="$1" remote branch worktree_path
  remote="$(detect_pr_remote)"

  info "Looking up PR #${pr_number} on ${remote}..."
  branch="$(pr_branch_name "$pr_number" "$remote")"
  worktree_path="$(worktree_path_for "$branch")"

  #-- contributors often open PRs from their "master", which would clash with yours
  if ! checked_out_at "$worktree_path" && git show-ref --verify --quiet "refs/heads/$branch"; then
    warning "Branch '$branch' already exists locally, using pr-${pr_number} instead"
    branch="pr-${pr_number}"
    worktree_path="$(worktree_path_for "$branch")"
  fi

  if checked_out_at "$worktree_path"; then
    #-- checked out by an earlier run, so reuse it as it is
    info "PR #${pr_number} is already checked out at $worktree_path"
  else
    fail_if_exists "$worktree_path"

    info "Fetching PR #${pr_number} into branch ${branch}..."
    git fetch --no-tags "$remote" "pull/${pr_number}/head:${branch}"
    git worktree add "$worktree_path" "$branch"

    #-- same tracking config `gh pr checkout` writes, so `gh pr view` with no number finds the PR
    git config "branch.${branch}.remote" "$remote"
    git config "branch.${branch}.merge" "refs/pull/${pr_number}/head"

    success "PR #${pr_number} checked out at $worktree_path"
  fi

  open_review_session "$worktree_path" "$pr_number" "$remote"
}

main "$@"
