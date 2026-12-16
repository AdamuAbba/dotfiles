#!/bin/bash
#
# issue-worktree.sh - Start work on a GitHub issue in a new branch and a sibling worktree
#
# Usage: issue-worktree.sh <issue-number> [name]
# Example: issue-worktree.sh 474   (run in ~/Documents/p2poolv2/p2poolv2-main
#          -> branch and folder issue-474-cookie-rpc-authentication, next to it)
#          issue-worktree.sh 474 cookie-rpc-auth   (-> issue-474-cookie-rpc-auth)
#
# The branch starts from the remote's default branch. Then opens the Rex session
# <repo>::<worktree folder>, creating it if it doesn't exist yet: a Claude tab that explains
# the issue and makes a visual explanation of it, the issue page in terminal-browser, and a
# shell tab.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../utils/helpers.sh
. "$SCRIPT_DIR/../utils/helpers.sh"

validate_args() {
  if [ $# -eq 0 ] || [ -z "${1:-}" ]; then
    error "Usage: issue-worktree.sh <issue-number> [name]"
    exit 1
  fi

  case "$1" in
  *[!0-9]*)
    error "Issue number must be a positive integer, got: $1"
    exit 1
    ;;
  esac

  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    error "Must be run inside a git repository"
    exit 1
  fi
}

detect_remote() {
  if git remote get-url upstream >/dev/null 2>&1; then
    printf "upstream"
  elif git remote get-url origin >/dev/null 2>&1; then
    printf "origin"
  else
    error "No git remote configured (expected 'upstream' or 'origin')"
    exit 1
  fi
}

#-- "Add .cookie support for RPC authentication" becomes "cookie-rpc-authentication":
#-- lowercase words, filler words dropped, at most four kept
slugify() {
  printf "%s" "$1" | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9' ' ' |
    tr -s ' ' '\n' |
    grep -v -x -E 'a|an|the|add|adds|support|for|to|of|in|on|with|and|or|when|is|be|from|by|as|at|into|should|use' |
    head -n 4 | paste -s -d '-' -
}

worktree_path_for() {
  printf "%s/%s" "$(dirname "$(git rev-parse --show-toplevel)")" "$1"
}

checked_out_at() {
  grep -qxF "worktree $1" < <(git worktree list --porcelain)
}

#-- matches my session names, such as p2poolv2::issue-474-cookie-rpc-auth. The repo part comes
#-- from the remote's URL because checkout folders don't always match it (p2poolv2-main)
session_name_for() {
  local url
  url="$(git remote get-url "$2")"
  url="${url%.git}"
  printf "%s::%s" "${url##*/}" "$(basename "$1")"
}

session_id_for() {
  rex ls --json | jq -r --arg name "$1" '.sessions[] | select(.label == $name) | .session_id' | head -n 1
}

open_issue_session() {
  local worktree_path="$1" issue_number="$2" remote="$3" repo="$4" issue_url="$5"
  local name session_id prompt launch block

  if ! command -v rex >/dev/null 2>&1; then
    warning "rex not found, skipping the Rex session"
    return
  fi

  name="$(session_name_for "$worktree_path" "$remote")"
  session_id="$(session_id_for "$name")"
  if [ -n "$session_id" ]; then
    info "Switching to Rex session ${name}..."
  else
    info "Creating Rex session ${name}..."
    prompt="Read issue #${issue_number} in ${repo} (${issue_url}) with its whole discussion, then explain it to me: \
the problem in real-world terms, why it matters, and which parts of this codebase a fix would touch. \
Then make a visual explanation of the issue with the visual-explainer:generate-web-diagram skill and show it \
in a background terminal-browser tab, as my global instructions describe."
    #-- Claude needs ~/.zshrc for GITHUB_TOKEN (the github MCP server), which Rex's login shell skips.
    #-- Rex servers from preview.14 on read it with --interactive; older ones need zsh -ic instead.
    if grep -q -- '--interactive' < <(rex new --help 2>/dev/null); then
      launch=(--interactive -- claude "$prompt")
    else
      launch=(-- zsh -ic 'exec claude "$@"' zsh "$prompt")
    fi
    session_id="$(rex new "$name" -c "$worktree_path" --window Claude --json "${launch[@]}" | jq -er .session_id)"

    block="$(rex window new -s "$session_id" "Issue #${issue_number}" -c "$worktree_path" --focus=false --json \
      -- terminal-browser "$issue_url" | jq -r '.block_ids[0] // empty')"
    #-- recorded so rex-resume reopens the page after a Rex restart
    [ -n "$block" ] && "$SCRIPT_DIR/../utils/rex-browser-map.sh" "$session_id" "$block" "$issue_url"

    rex window new -s "$session_id" Terminal -c "$worktree_path" --focus=false >/dev/null
  fi
  rex "do" session.select session_id="$session_id" >/dev/null
}

main() {
  validate_args "$@"

  local issue_number="$1" remote repo issue_json title issue_url slug branch worktree_path default_branch
  remote="$(detect_remote)"
  repo="$(gh repo view "$(git remote get-url "$remote")" --json nameWithOwner --jq .nameWithOwner)"

  info "Looking up issue #${issue_number} in ${repo}..."
  # gh's errors go to a file of their own, so a notice on stderr can't end up in the JSON
  local lookup_error
  lookup_error="$(mktemp)"
  if ! issue_json="$(gh issue view "$issue_number" -R "$repo" --json title,url 2>"$lookup_error")"; then
    if grep -q 'Could not resolve' "$lookup_error"; then
      error "${repo} has no issue #${issue_number}. Run giw from a checkout of the repo the issue is in."
    else
      error "Couldn't look up issue #${issue_number} in ${repo}: $(cat "$lookup_error")"
    fi
    rm -f "$lookup_error"
    exit 1
  fi
  rm -f "$lookup_error"
  title="$(jq -r .title <<<"$issue_json")"
  issue_url="$(jq -r .url <<<"$issue_json")"
  info "Issue #${issue_number}: ${title}"

  slug="${2:-$(slugify "$title")}"
  branch="issue-${issue_number}${slug:+-$slug}"
  worktree_path="$(worktree_path_for "$branch")"

  if checked_out_at "$worktree_path"; then
    #-- set up by an earlier run, so reuse it as it is
    info "Issue #${issue_number} already has a worktree at $worktree_path"
  elif [ -e "$worktree_path" ]; then
    error "Already exists and isn't a worktree of this repo: $worktree_path"
    exit 1
  elif git show-ref --verify --quiet "refs/heads/$branch"; then
    info "Branch ${branch} already exists, checking it out"
    git worktree add "$worktree_path" "$branch"
    success "Worktree ready at $worktree_path"
  else
    default_branch="$(gh repo view "$repo" --json defaultBranchRef --jq .defaultBranchRef.name)"
    info "Branching ${branch} from ${remote}/${default_branch}..."
    git fetch --no-tags "$remote" "$default_branch"
    git worktree add --no-track -b "$branch" "$worktree_path" "${remote}/${default_branch}"
    success "Worktree ready at $worktree_path"
  fi

  open_issue_session "$worktree_path" "$issue_number" "$remote" "$repo" "$issue_url"
}

main "$@"
