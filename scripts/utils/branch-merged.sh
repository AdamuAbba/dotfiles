#!/bin/bash
# Print a short merge label for the current branch, for prompts and status lines:
#   "merged, safe to delete"   HEAD was the head of a merged GitHub PR and the tree is clean
#   "merged, uncommitted"      same, but the working tree has changes
# Prints nothing otherwise (no PR, PR still open, new commits since the merge,
# default branch, not a GitHub repo).
#
# It never waits on the network. The answer for a commit comes from a cache;
# a missing or stale entry is refreshed in the background, so the label shows
# up on the next prompt.

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/branch-merged"
unmerged_ttl=300 # seconds before asking GitHub again about an unmerged commit

git rev-parse --git-dir >/dev/null 2>&1 || exit 0
branch=$(git branch --show-current 2>/dev/null)
[ -n "$branch" ] || exit 0
case "$branch" in main | master | dev | develop) exit 0 ;; esac

sha=$(git rev-parse HEAD 2>/dev/null) || exit 0
remote=$(git remote get-url origin 2>/dev/null) || exit 0
case "$remote" in *github.com*) ;; *) exit 0 ;; esac
repo=${remote#*github.com[:/]}
repo=${repo%.git}

cache="$cache_dir/$sha"
state=$(cat "$cache" 2>/dev/null)

refresh() {
  mkdir -p "$cache_dir"
  # PRs whose head contained this commit; "merged" only if one was merged
  # with exactly this commit as its head. A failed call (commit not pushed,
  # offline) counts as unmerged, so it is retried after the TTL, not every prompt.
  local merged
  merged=$(gh api "repos/$repo/commits/$sha/pulls" \
    --jq "[.[] | select(.merged_at != null and .head.sha == \"$sha\")] | length" 2>/dev/null) || merged=0
  if [ "$merged" -gt 0 ]; then
    echo merged >"$cache.tmp"
  else
    echo open >"$cache.tmp"
  fi
  mv "$cache.tmp" "$cache"
}

stale=0
if [ -z "$state" ]; then
  stale=1
elif [ "$state" != merged ]; then
  age=$(($(date +%s) - $(stat -f %m "$cache")))
  [ "$age" -gt "$unmerged_ttl" ] && stale=1
fi
if [ "$stale" -eq 1 ]; then
  # Detach fully so Starship and Claude Code don't wait for it.
  (refresh </dev/null >/dev/null 2>&1 &)
fi

[ "$state" = merged ] || exit 0
if [ -n "$(git --no-optional-locks status --porcelain 2>/dev/null | head -1)" ]; then
  echo "merged, uncommitted"
else
  echo "merged, safe to delete"
fi
