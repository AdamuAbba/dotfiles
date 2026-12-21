#!/bin/bash
# Keeps the tool versions pinned in .github/workflows/lint.yml equal to the
# Homebrew copies the pre-commit hook lints with, so the hook and CI agree.
# Run from the repo root, as the pre-commit hook does. Before moving a pin it
# checks CI can get that version: the npm package for the tools CI runs with
# npx, ruff's release on PyPI, and the SHA-256 of shellcheck's release
# tarball (needs `gh` signed in).
# A tool that isn't installed, or a version CI can't get, keeps its old pin.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

workflow="${LINT_WORKFLOW:-.github/workflows/lint.yml}"
[ -f "$workflow" ] || exit 0

pinned() { sed -n "s/^  $1: //p" "$workflow"; }
set_pin() { sed -i '' "s/^  $1: .*/  $1: $2/" "$workflow"; }

installed() {
  case "$1" in
    PRETTIER_VERSION) prettier --version ;;
    MARKDOWNLINT_CLI2_VERSION) markdownlint-cli2 --version | sed -n 's/^markdownlint-cli2 v\([^ ]*\).*/\1/p' ;;
    STYLUA_VERSION) stylua --version | awk '{print $2}' ;;
    SHELLCHECK_VERSION) shellcheck --version | awk '/^version:/ {print $2}' ;;
    RUFF_VERSION) ruff --version | awk '{print $2}' ;;
  esac 2>/dev/null
}

npm_package() {
  case "$1" in
    PRETTIER_VERSION) echo prettier ;;
    MARKDOWNLINT_CLI2_VERSION) echo markdownlint-cli2 ;;
    STYLUA_VERSION) echo @johnnymorganz/stylua-bin ;;
  esac
}

shellcheck_sha256() {
  gh api "repos/koalaman/shellcheck/releases/tags/v$1" \
    --jq ".assets[] | select(.name == \"shellcheck-v$1.linux.x86_64.tar.xz\") | .digest" 2>/dev/null |
    sed -n 's/^sha256://p'
}

for key in PRETTIER_VERSION MARKDOWNLINT_CLI2_VERSION STYLUA_VERSION SHELLCHECK_VERSION RUFF_VERSION; do
  have="$(installed "$key")"
  pin="$(pinned "$key")"
  [ -n "$have" ] && [ "$have" != "$pin" ] || continue

  if [ "$key" = SHELLCHECK_VERSION ]; then
    sha="$(shellcheck_sha256 "$have")"
    if [ -z "$sha" ]; then
      warning "lint.yml: kept shellcheck $pin, couldn't get the checksum for $have"
      continue
    fi
    set_pin SHELLCHECK_SHA256 "$sha"
  elif [ "$key" = RUFF_VERSION ]; then
    if ! curl -fsS "https://pypi.org/pypi/ruff/$have/json" >/dev/null 2>&1; then
      warning "lint.yml: kept ruff $pin, PyPI has no $have"
      continue
    fi
  else
    package="$(npm_package "$key")"
    if [ "$(npm view "$package@$have" version 2>/dev/null)" != "$have" ]; then
      warning "lint.yml: kept $package $pin, npm has no $have"
      continue
    fi
  fi
  set_pin "$key" "$have"
  success "lint.yml: $key $pin -> $have"
done
