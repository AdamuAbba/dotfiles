#!/bin/bash
#
# delete.sh - Delete a git worktree and its Rex session
#
# Usage: delete.sh                         the session this runs in, and the worktree it's in
#        delete.sh <worktree> <session>    another worktree; <session> is empty if it has none
#
# In a linked worktree (one made by git worktree add, such as worktree.sh
# makes), it removes the worktree, deletes its branch and its
# folder, deletes the Claude Code history for that folder, then kills the Rex
# session. Anywhere else, including the main checkout, it only kills the Rex
# session. It always asks first, and says what would be lost: uncommitted
# changes, commits that are on no remote and handoff docs.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
UTILS="$SCRIPT_DIR/../../../../scripts/utils"
# shellcheck source=../../../../scripts/utils/helpers.sh
. "$UTILS/helpers.sh"

state_dir="${REX_CLAUDE_STATE:-$HOME/.local/state/rex-claude}"

# Prints the Claude Code history folders for a project folder: the ones the
# rex-session-map hook recorded, and the one Claude names after the path
claude_history_dirs() {
  local path="$1"
  {
    jq -r --arg p "$path" '(.cwd // "") as $c | select($c == $p or ($c | startswith($p + "/"))) | .transcript // empty' \
      "$state_dir"/*.json 2>/dev/null | while read -r file; do dirname "$file"; done || true
    echo "$HOME/.claude/projects/${path//[^A-Za-z0-9]/-}"
  } | sort -u | while read -r dir; do [ -d "$dir" ] && echo "$dir"; done
}

# Lists what removing the worktree would lose; prints nothing if nothing
unsaved_work() {
  local branch="$1" dirty lost head remote
  dirty="$(git status --porcelain)"
  [ -n "$dirty" ] && printf 'Uncommitted changes:\n%s\n' "$dirty"
  [ -n "$branch" ] || return 0
  lost="$(git log --oneline "$branch" --not --remotes)"
  [ -n "$lost" ] || return 0
  # A PR fetched from pull/N/head has no remote-tracking branch, but its commits
  # are on GitHub; they are safe if the remote advertises the branch's tip
  head="$(git rev-parse "$branch")"
  for remote in $(git remote); do
    grep -q "^$head" < <(git ls-remote "$remote" 2>/dev/null) && return 0
  done
  printf 'Commits on %s that are on no remote:\n%s\n' "$branch" "$lost"
}

# Lists handoff docs saved inside the worktree, which removing it would delete.
# They belong in the project root's HANDOFFS.md (the handoff skill puts them there)
handoff_docs_in() {
  local worktree="$1" file
  [ -d "$worktree/.handoff" ] && find "$worktree/.handoff" -type f
  for file in "$worktree"/HANDOFF*.md; do
    [ -e "$file" ] && echo "$file"
  done
  return 0
}

# Asks in Rex's picker, with "Keep it" first so pressing Enter deletes nothing
confirm() {
  local title="$1" delete="$2" subtitle="$3" prompt answer
  prompt="$(jq -nc --arg title "$title" --arg delete "$delete" --arg subtitle "$subtitle" '{
    title: $title,
    items: [{id: "keep", title: "Keep it"}, {id: "delete", title: $delete, subtitle: $subtitle}]
  }')"
  # rex-pick.sh exits 1 when closed without an answer, which means keep it
  answer="$("$UTILS/rex-pick.sh" "$prompt")" || [ $? -eq 1 ] || exit 1
  [ "$answer" = "delete" ] || { info "Nothing deleted"; exit 0; }
}

kill_rex_session() {
  local session="$1" file
  shift
  # Forget the session's Claude panes, so claude-restart-idle doesn't look for them
  for file in "$state_dir"/*.json; do
    [ -n "$session" ] && [ "$(jq -r '.rex_session // empty' "$file" 2>/dev/null)" = "$session" ] && rm -f "$file"
  done
  # The history goes after Claude has exited and stopped writing. Killing the
  # session SIGKILLs this pane's process group, so the removal runs in a session
  # of its own (setsid) to outlive it
  if [ "$#" -gt 0 ]; then
    nohup /usr/bin/perl -MPOSIX -e 'setsid; exec @ARGV' bash -c 'sleep 3; rm -rf "$@"' _ "$@" >/dev/null 2>&1 &
    disown
  fi
  # Kill the session while this script still holds the pane, so the shell never
  # draws a prompt in the deleted worktree folder
  [ -z "$session" ] || exec rex session kill "$session"
}

main() {
  local session
  if [ $# -eq 2 ]; then
    cd "$1"
    session="$2"
  elif [ $# -ne 0 ]; then
    error "Usage: delete.sh [<worktree> <session>]"
    exit 2
  elif ! session="$("$UTILS/rex-session.sh")"; then
    error "Run this inside Rex: it deletes the Rex session it runs in, and there is none here."
    exit 1
  fi

  local git_dir common_dir worktree main_repo branch unsaved handoff dir name loses
  local claude_dirs=()
  if git_dir="$(git rev-parse --absolute-git-dir 2>/dev/null)" &&
    common_dir="$(git rev-parse --path-format=absolute --git-common-dir)" &&
    [ "$git_dir" != "$common_dir" ]; then
    worktree="$(git rev-parse --show-toplevel)"
    main_repo="$(dirname "$common_dir")"
    branch="$(git symbolic-ref --short -q HEAD || true)"

    name="$(basename "$worktree")"
    loses=""

    unsaved="$(unsaved_work "$branch")"
    if [ -n "$unsaved" ]; then
      warning "Deleting $worktree loses this:"
      echo "$unsaved"
      grep -q '^Uncommitted' <<<"$unsaved" && loses="uncommitted changes"
      grep -q '^Commits on' <<<"$unsaved" && loses="${loses:+$loses, }unpushed commits"
    fi

    handoff="$(handoff_docs_in "$worktree")"
    if [ -n "$handoff" ]; then
      warning "A handoff doc is inside $worktree, so removing it deletes the doc too:"
      echo "$handoff"
      info "Move it to $("$UTILS/project-root.sh")/HANDOFFS.md to keep it."
      loses="${loses:+$loses, }a handoff doc"
    fi
    confirm "Delete $name?${loses:+ Loses $loses}" "Delete $name" "Its folder, branch, Claude history and Rex session"

    while read -r dir; do claude_dirs+=("$dir"); done < <(claude_history_dirs "$worktree")
    cd "$main_repo"
    git worktree remove --force "$worktree"
    success "Removed worktree $worktree"
    if [ -n "$branch" ]; then
      git branch -D "$branch" >/dev/null
      success "Deleted branch $branch"
    fi
    for dir in ${claude_dirs[@]+"${claude_dirs[@]}"}; do
      info "Deleting Claude history $dir"
    done
  else
    info "Not a linked git worktree; leaving the folder, branch and Claude history alone."
    confirm "Close this Rex session? It isn't in a worktree" "Close the session" "Keeps the folder, branch and Claude history"
  fi

  # The last line is what a notification shows when this runs from the command palette
  success "Deleted ${name:-the Rex session}"
  kill_rex_session "$session" ${claude_dirs[@]+"${claude_dirs[@]}"}
}

main "$@"
