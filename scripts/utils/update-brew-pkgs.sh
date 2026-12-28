#!/bin/bash
# Updates Homebrew and every package, then restarts what runs the old version of
# the ones that changed: the idle Claude Code sessions when claude-code was
# upgraded (claude-restart-idle.sh), and every terminal-browser with its tabs
# when terminal-browser was (tb-restart.sh).
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

# Prints the installed version of a cask, or nothing
cask_version() {
  brew list --cask --versions "$1" 2>/dev/null | awk '{ print $2 }'
}

claude_before=$(cask_version claude-code@latest)
browser_before=$(cask_version terminal-browser)

# One package failing doesn't stop the others from upgrading, so carry on to the
# restarts and exit with the failure at the end
brew update && brew upgrade -y && brew cleanup --prune=all
status=$?

claude_after=$(cask_version claude-code@latest)
browser_after=$(cask_version terminal-browser)

if [ "$claude_before" = "$claude_after" ] && [ "$browser_before" = "$browser_after" ]; then
  exit "$status"
fi
if ! rex session ls -q >/dev/null 2>&1; then
  warning "Rex isn't running, so nothing was restarted"
  exit "$status"
fi

if [ "$claude_before" != "$claude_after" ]; then
  info "claude-code $claude_before -> $claude_after: restarting idle Claude sessions"
  "$SCRIPT_DIR/claude-restart-idle.sh"
fi
if [ "$browser_before" != "$browser_after" ]; then
  info "terminal-browser $browser_before -> $browser_after: restarting every browser"
  "$SCRIPT_DIR/tb-restart.sh"
fi
exit "$status"
