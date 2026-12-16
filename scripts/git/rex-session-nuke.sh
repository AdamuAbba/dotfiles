#!/bin/bash
#
# rex-session-nuke.sh - Delete the Rex session this runs in, and the git worktree it was for
#
# Usage: rex-session-nuke.sh   (run inside the Rex session to delete)
#
# In a linked worktree (one made by git worktree add, such as pr-worktree.sh and
# issue-worktree.sh make), it removes the worktree, deletes its branch and its
# folder, deletes the Claude Code history for that folder, then kills the Rex
# session. Anywhere else, including the main checkout, it only kills the Rex
# session. Before deleting uncommitted changes or commits that are on no remote,
# it lists them and asks.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../utils/helpers.sh
. "$SCRIPT_DIR/../utils/helpers.sh"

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
# They belong in the main checkout's .handoff/ (the handoff skill puts them there)
handoff_docs_in() {
  local worktree="$1" file
  [ -d "$worktree/.handoff" ] && find "$worktree/.handoff" -type f
  for file in "$worktree"/HANDOFF*.md; do
    [ -e "$file" ] && echo "$file"
  done
  return 0
}

kill_rex_session() {
  local session="$1" file
  shift
  # Forget the panes rex-resume would otherwise try to bring back
  for file in "$state_dir"/*.json "$state_dir"/browsers/*.json; do
    [ "$(jq -r '.rex_session // empty' "$file" 2>/dev/null)" = "$session" ] && rm -f "$file"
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
  exec rex session kill "$session"
}

main() {
  local session
  if ! session="$("$SCRIPT_DIR/../utils/rex-session.sh")"; then
    error "Run this inside Rex: it deletes the Rex session it runs in, and there is none here."
    exit 1
  fi

  local git_dir common_dir worktree main_repo branch unsaved handoff answer dir
  local claude_dirs=()
  if git_dir="$(git rev-parse --absolute-git-dir 2>/dev/null)" &&
    common_dir="$(git rev-parse --path-format=absolute --git-common-dir)" &&
    [ "$git_dir" != "$common_dir" ]; then
    worktree="$(git rev-parse --show-toplevel)"
    main_repo="$(dirname "$common_dir")"
    branch="$(git symbolic-ref --short -q HEAD || true)"

    unsaved="$(unsaved_work "$branch")"
    if [ -n "$unsaved" ]; then
      warning "Deleting $worktree loses this:"
      echo "$unsaved"
      read -r -p "Delete it anyway? [y/N] " answer
      [[ "$answer" =~ ^[Yy]$ ]] || { info "Nothing deleted."; exit 1; }
    fi

    handoff="$(handoff_docs_in "$worktree")"
    if [ -n "$handoff" ]; then
      warning "A handoff doc is inside $worktree, so removing it deletes the doc too:"
      echo "$handoff"
      info "Move it to $main_repo/.handoff/ to keep it."
      read -r -p "Delete it anyway? [y/N] " answer
      [[ "$answer" =~ ^[Yy]$ ]] || { info "Nothing deleted."; exit 1; }
    fi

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
  fi

  info "Deleting Rex session $session"
  kill_rex_session "$session" ${claude_dirs[@]+"${claude_dirs[@]}"}
}

main "$@"
