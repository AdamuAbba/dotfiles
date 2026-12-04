#!/bin/bash
# Scans what is about to be committed or pushed for secrets, with betterleaks, and
# exits with an error if it finds one or the scan can't run. Findings are redacted.
# git/config runs it before every commit and push Claude makes.
#   secret-scan.sh                   what is staged
#   secret-scan.sh push              the commits git lists on stdin for a pre-push hook
#   secret-scan.sh stdin             text on stdin
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/../utils/helpers.sh"

# Validation stays off (the default): it would send what it finds to the provider
scan() {
  local status
  betterleaks "$@" --no-banner --no-color --log-level warn --redact --verbose --exit-code 3 >&2
  status=$?
  case "$status" in
    0) return 0 ;;
    3) error "Secrets found (above), stopped. Show the user; don't work around this." >&2 ;;
    *) error "betterleaks failed with exit status $status, stopped." >&2 ;;
  esac
  return 1
}

if ! command -v betterleaks >/dev/null; then
  error "betterleaks isn't installed (brew install betterleaks), stopped." >&2
  exit 1
fi

case "${1:-staged}" in
  staged) scan git . --pre-commit --staged ;;
  stdin) scan stdin ;;
  push)
    while read -r _ local_sha _ _; do
      [[ "$local_sha" =~ ^0+$ ]] && continue # deletes a branch
      # Commits that are already on a remote were pushed before
      scan git . --log-opts="$local_sha --not --remotes" || exit 1
    done
    ;;
  *)
    error "usage: secret-scan.sh [staged | push | stdin]" >&2
    exit 1
    ;;
esac
