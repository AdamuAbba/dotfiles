#!/bin/bash
# terminal-browser steps that rex-resume.sh and tb-restart.sh share. Source it
# after helpers.sh.

# Waits up to 20 seconds for a browser to start in a Rex pane and prints its key
tb_wait_for_browser() {
  local key _
  for _ in $(seq 40); do
    key=$(terminal-browser ls --all --json 2>/dev/null |
      jq -r --arg block "$1" '.browsers[] | select(.pane.pane == $block) | .key')
    [ -n "$key" ] && { echo "$key"; return 0; }
    sleep 0.5
  done
  return 1
}

# Starts a browser in the shell of a Rex pane with the tabs it had and the same tab
# in front. Takes the Rex session, the pane and the tabs as JSON: [{url, active}].
tb_start_with_tabs() {
  local session="$1" block="$2" tabs="$3" url command key active count presses
  url=$(jq -r '.[0].url' <<<"$tabs")
  # exec replaces the shell, so quitting the browser closes the pane as it did before
  printf -v command 'exec terminal-browser %q' "$url"
  rex send -s "$session" -b "$block" "$command" && rex send-key -s "$session" -b "$block" enter || return 1
  # Browsers that start together each start a daemon of their own in a separate
  # profile, so all but one lose their cookies and logins. Waiting for each one to
  # come up before the caller starts the next avoids that.
  if ! key=$(tb_wait_for_browser "$block"); then
    warning "$url: browser didn't start within 20 seconds, its other tabs weren't reopened"
    return 1
  fi
  while read -r url; do
    terminal-browser new-tab --browser "$key" "$url" >/dev/null
  done < <(jq -r '.[1:][].url' <<<"$tabs")
  # The last tab opened is in front, and ctrl+tab from there wraps round to the first
  active=$(jq '[.[].active] | index(true) // (length - 1)' <<<"$tabs")
  count=$(jq 'length' <<<"$tabs")
  for ((presses = active == count - 1 ? 0 : active + 1; presses > 0; presses--)); do
    rex send-key -s "$session" -b "$block" ctrl+tab
  done
}
