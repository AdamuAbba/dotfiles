#!/bin/bash
# Reboots the router through its web page, driven in a background terminal-browser
# tab in the current Rex session. The password comes from the keychain item
# router_password. --dry-run signs in and opens the user menu, but stops before
# clicking Reboot.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

url="http://192.168.1.1/#/login"
user="admin"
dry_run=false
[ "${1:-}" = "--dry-run" ] && dry_run=true

session=$("$SCRIPT_DIR/rex-session.sh") || { error "Run this inside Rex"; exit 1; }
password="$(security find-generic-password -a "$user" -s router_password -w 2>/dev/null)"
[ -n "$password" ] || { error "No router_password keychain item for $user"; exit 1; }

act() { command terminal-browser action --browser "$key" -- "$@" >/dev/null 2>&1; }
page() { command terminal-browser action --browser "$key" -- eval "$1" 2>/dev/null | tail -1; }

# Waits up to $2 seconds for a JavaScript expression to be true in the page
wait_for() {
  local i
  for ((i = 0; i < $2; i++)); do
    [ "$(page "$1")" = "true" ] && return 0
    sleep 1
  done
  return 1
}

window="$(rex window new -s "$session" "Router" --focus=false --json -- terminal-browser "$url" | jq -r '.window_id // empty')"
[ -n "$window" ] || { error "Could not open a Rex tab"; exit 1; }
trap 'rex window close -s "$session" "$window" >/dev/null 2>&1' EXIT

key=""
for _ in {1..15}; do
  key="$(command terminal-browser ls --all 2>/dev/null | grep -B3 '192.168.1.1' | grep -o '^[0-9]*-[0-9]*' | tail -1)"
  [ -n "$key" ] && break
  sleep 1
done
[ -n "$key" ] || { error "The browser did not start"; exit 1; }

# A tab opened before the network is up keeps Chrome's error page; load it again
if ! wait_for 'document.querySelector("input[placeholder=\"Enter Username\"]") !== null' 10; then
  act open "$url"
  wait_for 'document.querySelector("input[placeholder=\"Enter Username\"]") !== null' 15 ||
    { error "The router's sign-in page did not load"; exit 1; }
fi

act find placeholder "Enter Username" fill "$user"
act find placeholder "Enter Password" fill "$password"
act press Enter
wait_for 'location.hash === "#/home"' 15 || { error "Sign-in failed"; exit 1; }
info "Signed in"

act find role button click --name "User Menu"
wait_for '[...document.querySelectorAll("[role=menuitem]")].some(e => e.textContent.trim() === "Reboot")' 5 ||
  { error "No Reboot item in the user menu"; exit 1; }

if $dry_run; then
  success "Reboot is in the user menu; stopping here (--dry-run)"
  exit 0
fi
act find role menuitem click --name "Reboot"
wait_for '[...document.querySelectorAll("button")].some(e => e.textContent.trim() === "Confirm")' 5 ||
  { error "No confirmation dialog after Reboot"; exit 1; }
act find role button click --name "Confirm"
sleep 3
success "Reboot confirmed; the network comes back in a minute or two"
