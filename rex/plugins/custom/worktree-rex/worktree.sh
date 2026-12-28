#!/bin/bash
#
# worktree.sh - Start work on a GitHub issue, a GitHub PR or a branch in a sibling worktree
#
# Usage: worktree.sh <number> [name]   (an issue or a PR: GitHub numbers both from one counter)
#        worktree.sh <branch>
#        worktree.sh            lists this repo's worktrees, to switch to one or delete it
# Examples, run in ~/Documents/p2poolv2/p2poolv2-main:
#   worktree.sh 474                   issue: branch and folder issue-474-cookie-rpc-authentication
#   worktree.sh 474 cookie-rpc-auth   issue: issue-474-cookie-rpc-auth
#   worktree.sh 1988                  PR: the PR's own branch, fetched for review
#   worktree.sh fix-typo              branch: fix-typo, reused if it exists, else from the default branch
#
# Then opens the Rex session <repo>::<worktree folder>, creating it if it doesn't exist yet, with
# a Claude tab and a shell tab. For an issue, Claude explains it and makes a visual explanation,
# with the issue page in terminal-browser; for a PR, Claude runs /pr-review; for a branch, Claude
# starts with no prompt. The Claude session is named after the worktree folder.
#
# The list also takes typed text, such as "474 cookie-rpc-auth", and treats it as the arguments
# above. "List Worktrees" in the command palette opens it too (see init.lua).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
UTILS="$SCRIPT_DIR/../../../../scripts/utils"
# shellcheck source=../../../../scripts/utils/helpers.sh
. "$UTILS/helpers.sh"

check_repo() {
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
    #-- to stderr, since the caller captures this function's output
    error "No git remote configured (expected 'upstream' or 'origin')" >&2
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

#-- next to the current checkout; "feat/foo" becomes the folder "feat-foo"
worktree_path_for() {
  printf "%s/%s" "$(dirname "$(git rev-parse --show-toplevel)")" "${1//\//-}"
}

checked_out_at() {
  grep -qxF "worktree $1" < <(git worktree list --porcelain)
}

#-- the worktree that has $1 checked out, if any (the main checkout counts)
worktree_of_branch() {
  git worktree list --porcelain |
    awk -v ref="branch refs/heads/$1" '/^worktree /{path = substr($0, 10)} $0 == ref {print path; exit}'
}

default_branch_of() {
  gh repo view "$1" --json defaultBranchRef --jq .defaultBranchRef.name
}

#-- matches my session names, such as p2poolv2::issue-474-cookie-rpc-auth. The repo part comes
#-- from the remote's URL because checkout folders don't always match it (p2poolv2-main), and the
#-- main checkout's session is <repo>::main whatever its folder is called
session_name_for() {
  local url folder
  url="$(git remote get-url "$2")"
  url="${url%.git}"
  folder="$(basename "$1")"
  [ "$1" = "$(main_checkout)" ] && folder=main
  printf "%s::%s" "${url##*/}" "$folder"
}

#-- git lists the main checkout first
main_checkout() {
  git worktree list --porcelain | sed -n '1s/^worktree //p'
}

session_id_for() {
  rex ls --json | jq -r --arg name "$1" '.sessions[] | select(.label == $name) | .session_id' | head -n 1
}

#-- $3 is Claude's first prompt (empty starts Claude with none); $4 and $5, when given, are the
#-- title and URL of a page to open in terminal-browser in a tab of its own
open_session() {
  local worktree_path="$1" remote="$2" prompt="$3" page_title="${4:-}" page_url="${5:-}"
  local name session_id
  #-- the name shows in the prompt box and tab title, and `claude --resume <name>` finds it
  local claude=(claude --name "$(basename "$worktree_path")")
  [ -n "$prompt" ] && claude+=("$prompt")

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
    #-- Claude needs ~/.zshrc for GITHUB_TOKEN (the github MCP server), which Rex's login shell skips.
    #-- Rex servers from preview.14 on read it with --interactive; older ones need zsh -ic instead.
    local launch
    if grep -q -- '--interactive' < <(rex new --help 2>/dev/null); then
      launch=(--interactive -- "${claude[@]}")
    else
      launch=(-- zsh -ic 'exec "$@"' zsh "${claude[@]}")
    fi
    session_id="$(rex new "$name" -c "$worktree_path" --window Claude --json "${launch[@]}" | jq -er .session_id)"

    if [ -n "$page_url" ]; then
      rex window new -s "$session_id" "$page_title" -c "$worktree_path" --focus=false \
        -- terminal-browser "$page_url" >/dev/null
    fi

    rex window new -s "$session_id" Terminal -c "$worktree_path" --focus=false >/dev/null
  fi
  rex "do" session.select session_id="$session_id" >/dev/null
}

#-- Prints {kind, title, url} for issue or PR $1. Issues and PRs share one counter per repo, so a
#-- number is one or the other, and the issues API answers for both, marking a PR with pull_request.
lookup_number() {
  local number="$1" repo="$2" lookup_error result
  # gh's errors go to a file of their own, so a notice on stderr can't end up in the JSON
  lookup_error="$(mktemp)"
  if ! result="$(gh api "repos/${repo}/issues/${number}" \
    --jq '{kind: (if .pull_request then "pr" else "issue" end), title, url: .html_url}' 2>"$lookup_error")"; then
    #-- to stderr, since the caller captures this function's output
    if grep -q 'HTTP 404' "$lookup_error"; then
      error "${repo} has no issue or PR #${number}. Run this from a checkout of the repo it's in." >&2
    else
      error "Couldn't look up #${number} in ${repo}: $(cat "$lookup_error")" >&2
    fi
    rm -f "$lookup_error"
    exit 1
  fi
  rm -f "$lookup_error"
  printf "%s" "$result"
}

start_issue() {
  local issue_number="$1" name="$2" remote="$3" repo="$4" title="$5" issue_url="$6"
  local slug branch worktree_path default_branch prompt

  slug="${name:-$(slugify "$title")}"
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
    default_branch="$(default_branch_of "$repo")"
    info "Branching ${branch} from ${remote}/${default_branch}..."
    git fetch --no-tags "$remote" "$default_branch"
    git worktree add --no-track -b "$branch" "$worktree_path" "${remote}/${default_branch}"
    success "Worktree ready at $worktree_path"
  fi

  prompt="Read issue #${issue_number} in ${repo} (${issue_url}) with its whole discussion, then explain it to me: \
the problem in real-world terms, why it matters, and which parts of this codebase a fix would touch. \
Then make a visual explanation of the issue with the visual-explainer:generate-web-diagram skill and show it \
in a background terminal-browser tab, as my global instructions describe."
  open_session "$worktree_path" "$remote" "$prompt" "Issue #${issue_number}" "$issue_url"
}

start_pr() {
  local pr_number="$1" remote="$2" repo="$3" branch worktree_path

  branch="$(gh pr view "$pr_number" -R "$repo" --json headRefName --jq .headRefName)"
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
  elif [ -e "$worktree_path" ]; then
    error "Already exists: $worktree_path"
    exit 1
  else
    info "Fetching PR #${pr_number} into branch ${branch}..."
    git fetch --no-tags "$remote" "pull/${pr_number}/head:${branch}"
    git worktree add "$worktree_path" "$branch"

    #-- same tracking config `gh pr checkout` writes, so `gh pr view` with no number finds the PR
    git config "branch.${branch}.remote" "$remote"
    git config "branch.${branch}.merge" "refs/pull/${pr_number}/head"

    success "PR #${pr_number} checked out at $worktree_path"
  fi

  open_session "$worktree_path" "$remote" "/pr-review ${pr_number}"
}

#-- A branch with no issue or PR: reuse its worktree or local branch, check it out from origin if
#-- it's only there (one of my own, pushed from another Mac), or start it from the default branch
start_branch() {
  local branch="$1" remote="$2" repo="$3" worktree_path default_branch

  if ! git check-ref-format --branch "$branch" >/dev/null 2>&1; then
    error "Not a valid branch name: $branch"
    exit 1
  fi

  worktree_path="$(worktree_of_branch "$branch")"
  if [ -n "$worktree_path" ]; then
    info "Branch ${branch} is already checked out at $worktree_path"
  else
    worktree_path="$(worktree_path_for "$branch")"
    if [ -e "$worktree_path" ]; then
      error "Already exists and isn't a worktree of this repo: $worktree_path"
      exit 1
    elif git show-ref --verify --quiet "refs/heads/$branch"; then
      info "Branch ${branch} already exists, checking it out"
      git worktree add "$worktree_path" "$branch"
    elif git remote get-url origin >/dev/null 2>&1 &&
      git ls-remote --exit-code --heads origin "$branch" >/dev/null 2>&1; then
      info "Checking out ${branch} from origin..."
      git fetch --no-tags origin "$branch"
      git worktree add --track -b "$branch" "$worktree_path" "origin/${branch}"
    else
      default_branch="$(default_branch_of "$repo")"
      info "Branching ${branch} from ${remote}/${default_branch}..."
      git fetch --no-tags "$remote" "$default_branch"
      git worktree add --no-track -b "$branch" "$worktree_path" "${remote}/${default_branch}"
    fi
    success "Worktree ready at $worktree_path"
  fi

  open_session "$worktree_path" "$remote" ""
}

#-- Lists this repo's worktrees in Rex's picker, then switches to the chosen one or deletes it.
#-- Typed text that matches none of them is handled like command-line arguments.
list_worktrees() {
  local remote="$1" sessions current items="" path branch name detail prompt answer
  sessions="$(rex ls --json | jq -r '.sessions[].label')"
  current="$(git rev-parse --show-toplevel)"

  while IFS=$'\t' read -r path branch; do
    [ -d "$path" ] || continue #-- its folder was deleted without git worktree remove
    name="$(session_name_for "$path" "$remote")"
    detail=""
    grep -qxF -- "$name" <<<"$sessions" && detail="open"
    [ "$path" = "$current" ] && detail="current"
    items+="$(jq -nc --arg id "$path" --arg title "${name#*::}" --arg branch "$branch" --arg detail "$detail" \
      '{id: $id, title: $title, subtitle: $branch, detail: $detail, icon: "branch"}')"$'\n'
  done < <(git worktree list --porcelain | awk '
    /^worktree / {path = substr($0, 10); branch = "no branch"}
    /^branch /   {branch = substr($0, 19)}
    /^$/         {print path "\t" branch}')

  prompt="$(jq -sc '{title: "Worktrees", placeholder: "Filter, or type an issue, PR or new branch",
    allow_other: true, items: .}' <<<"$items")"
  #-- rex-pick.sh exits 1 when closed without an answer, which is no error here
  answer="$("$UTILS/rex-pick.sh" "$prompt")" || exit $(($? - 1))

  case "$answer" in
  "{"*) #-- typed text comes back as {"text": "..."}
    local typed
    read -ra typed < <(jq -r .text <<<"$answer")
    [ "${#typed[@]}" -eq 0 ] || start "$remote" "${typed[@]}"
    return
    ;;
  esac

  path="$answer"
  name="$(session_name_for "$path" "$remote")"
  if [ "$path" != "$(main_checkout)" ]; then #-- which can't be deleted, so there's nothing to ask
    prompt="$(jq -nc --arg name "${name#*::}" '{title: $name, items: ["Switch", "Delete"]}')"
    answer="$("$UTILS/rex-pick.sh" "$prompt")" || exit $(($? - 1))
    [ "$answer" != "Delete" ] || exec "$SCRIPT_DIR/delete.sh" "$path" "$(session_id_for "$name")"
  fi
  #-- as the palette closes, the app goes back to the pane it opened over (Rex bug), so let it close
  sleep 0.3
  #-- quiet, since from the palette its last line would come as a notification on every switch
  open_session "$path" "$remote" "" >/dev/null
}

start() {
  local remote="$1" target="$2" name="${3:-}" repo found kind title url
  repo="$(gh repo view "$(git remote get-url "$remote")" --json nameWithOwner --jq .nameWithOwner)"

  case "$target" in
  *[!0-9]*)
    [ -n "$name" ] && warning "A name only applies to issues, ignoring: $name"
    start_branch "$target" "$remote" "$repo"
    ;;
  *)
    info "Looking up #${target} in ${repo}..."
    found="$(lookup_number "$target" "$repo")"
    kind="$(jq -r .kind <<<"$found")"
    title="$(jq -r .title <<<"$found")"
    url="$(jq -r .url <<<"$found")"
    if [ "$kind" = pr ]; then
      info "PR #${target}: ${title}"
      [ -n "$name" ] && warning "A name only applies to issues, ignoring: $name"
      start_pr "$target" "$remote" "$repo"
    else
      info "Issue #${target}: ${title}"
      start_issue "$target" "$name" "$remote" "$repo" "$title" "$url"
    fi
    ;;
  esac
}

main() {
  local remote
  check_repo
  remote="$(detect_remote)"
  if [ $# -eq 0 ]; then
    list_worktrees "$remote"
  else
    start "$remote" "$@"
  fi
}

main "$@"
