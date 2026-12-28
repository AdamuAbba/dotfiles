#!/usr/bin/env sh

set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Spinner runs command in background and shows animation
# Usage: spin "message" command [args...]
spin() {
  msg="$1"
  shift
  "$@" >/dev/null 2>&1 &
  pid=$!
  i=0
  while kill -0 "$pid" 2>/dev/null; do
    case $((i % 4)) in
    0) c='⠋' ;;
    1) c='⠙' ;;
    2) c='⠹' ;;
    3) c='⠸' ;;
    esac
    printf '\r  %s %s' "$c" "$msg"
    i=$((i + 1))
    sleep 0.1
  done
  wait "$pid" 2>/dev/null
  return $?
}

# Clear spinner line
clear_line() {
  printf '\r%*s\r' 60 ''
}

delete_branch() {
  branch="$1"
  repo_root="$2"

  cd "$repo_root" || exit 1

  printf '\n'

  # Determine remote
  if git remote get-url origin >/dev/null 2>&1; then
    remote_name=origin
  else
    remote_name=$(git remote 2>/dev/null | sed -n '1p' || true)
  fi

  remote_deleted=1
  local_deleted=1

  # Delete remote branch
  if [ -n "$remote_name" ]; then
    if spin "Deleting remote $remote_name/$branch..." git push "$remote_name" --delete "$branch"; then
      remote_deleted=0
      clear_line
      printf '  ✓ Remote %s/%s deleted\n' "$remote_name" "$branch"
    elif spin "Retrying remote deletion..." git push "$remote_name" :"$branch"; then
      remote_deleted=0
      clear_line
      printf '  ✓ Remote %s/%s deleted\n' "$remote_name" "$branch"
    else
      clear_line
      printf '  ✗ Remote deletion failed for %s/%s\n' "$remote_name" "$branch"
    fi
  else
    printf '  - No remote configured; skipped remote deletion\n'
  fi

  # Delete local branch
  if git show-ref --verify --quiet "refs/heads/$branch" 2>/dev/null; then
    current=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || true)
    if [ "$current" = "$branch" ]; then
      if git show-ref --verify --quiet refs/heads/main 2>/dev/null; then
        fallback=main
      elif git show-ref --verify --quiet refs/heads/master 2>/dev/null; then
        fallback=master
      else
        fallback=$(git for-each-ref --format='%(refname:short)' refs/heads 2>/dev/null | awk -v b="$branch" '$0!=b{print; exit}' || true)
      fi

      if [ -n "$fallback" ]; then
        spin "Switching to $fallback..." git checkout "$fallback"
        clear_line
        printf '  ✓ Switched to %s\n' "$fallback"
      else
        printf '  ✗ Cannot switch away from branch "%s" (no other branch); skipping local delete\n' "$branch"
        exit 0
      fi
    fi

    if spin "Deleting local branch $branch..." git branch -D "$branch"; then
      local_deleted=0
      clear_line
      printf '  ✓ Local %s deleted\n' "$branch"
    else
      clear_line
      printf '  ✗ Failed to delete local %s\n' "$branch"
    fi
  else
    printf '  - Local branch not found: %s\n' "$branch"
  fi

  # Summary
  printf '\n'
  if [ "${remote_deleted:-1}" -eq 0 ] && [ "${local_deleted:-1}" -eq 0 ]; then
    if [ -n "$remote_name" ]; then
      printf '  ✓ Success: branch %s deleted locally and on %s\n' "$branch" "$remote_name"
    else
      printf '  ✓ Success: branch %s deleted locally\n' "$branch"
    fi
  elif [ "${remote_deleted:-1}" -eq 0 ]; then
    printf '  ~ Partial: remote %s/%s deleted; local deletion failed or skipped\n' "$remote_name" "$branch"
  elif [ "${local_deleted:-1}" -eq 0 ]; then
    if [ -n "$remote_name" ]; then
      printf '  ~ Partial: local %s deleted; remote deletion failed or skipped\n' "$branch"
    else
      printf '  ✓ Success: local %s deleted (no remote configured)\n' "$branch"
    fi
  else
    printf '  ✗ Failed to delete branch %s\n' "$branch"
  fi
}

main() {
  command -v git >/dev/null 2>&1 || {
    printf '%s\n' "git required" >&2
    exit 1
  }

  repo_root=$(git rev-parse --show-toplevel 2>/dev/null || true)
  if [ -z "$repo_root" ]; then
    printf '%s\n' "Not inside a git repository" >&2
    exit 1
  fi

  cd "$repo_root" || exit 1

  branches=$(git for-each-ref --format='%(refname:short)' refs/heads 2>/dev/null | sort)

  if [ -z "$branches" ]; then
    printf '%s\n' "No local branches found" >&2
    exit 0
  fi

  current=$(git branch --show-current)
  prompt=$(printf '%s\n' "$branches" | jq -Rnc --arg current "$current" '{
    title: "Delete git branch",
    placeholder: "Filter branches",
    items: [inputs | {id: ., icon: "branch"} + if . == $current then {detail: "current"} else {} end]
  }')
  # rex-pick.sh exits 1 when closed without an answer, which is no error here
  branch=$("$SCRIPT_DIR/../../../../scripts/utils/rex-pick.sh" "$prompt") || exit $(($? - 1))

  # "Keep it" comes first, so pressing Enter twice deletes nothing
  prompt=$(jq -nc --arg branch "$branch" '{
    title: "Delete \($branch) here and on the remote?",
    items: [{id: "keep", title: "Keep it"}, {id: "delete", title: "Delete \($branch)"}]
  }')
  answer=$("$SCRIPT_DIR/../../../../scripts/utils/rex-pick.sh" "$prompt") || exit $(($? - 1))
  [ "$answer" = "delete" ] || exit 0

  delete_branch "$branch" "$repo_root"
}

main "$@"

exit 0
