#!/bin/bash
# Get a terminal-browser tab showing a GitHub URL, reusing the session's tabs.
# Usage: tb-github-tab.sh <rex session or pane> <url>
# Prints "<browser key> <tab id> <how>", where <how> is one of:
#   reused     a tab already showed this page (ignoring #anchor); reloaded
#   navigated  a tab on the same repo now shows the URL
#   new        no usable tab, so tb-open.sh opened one
# A tab with text in any textarea or text input is never reloaded or
# navigated away from, so a draft the user typed can't be lost.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"
[ "$#" -eq 2 ] || { echo "usage: tb-github-tab.sh <rex session or pane> <url>" >&2; exit 1; }
url="$2"
session=$("$SCRIPT_DIR/rex-session.sh" "$1") || { error "no Rex session for $1"; exit 1; }

page="${url%%#*}"; page="${page%/}"
repo=$(printf '%s\n' "$page" | sed -E 's#^(https://github\.com/[^/]+/[^/?]+).*#\1#')

# Tabs in this session's browser: "<key> <id> <url>", one per line.
tabs() {
  local blocks
  blocks=$(rex block ls -s "$session" -q --short=false 2>/dev/null)
  terminal-browser ls --all --json 2>/dev/null |
    jq -r --arg blocks "$blocks" '($blocks | split("\n")) as $b
      | .browsers[] | select(.pane.pane as $p | $b | index($p)) | .key as $k
      | .tabs[] | "\($k) \(.id) \(.url)"'
}

has_draft() {
  local n
  n=$(terminal-browser action --browser "$1" --tab "$2" -- eval \
    '[...document.querySelectorAll("textarea, input[type=text]")].filter(e => e.value.trim()).length' 2>/dev/null | tr -d '"')
  [ "$n" != "0" ]
}

clean() { local u="${1%%#*}"; printf '%s' "${u%/}"; }

# 1. The same page.
while read -r key tab turl; do
  [ "$(clean "$turl")" = "$page" ] || continue
  has_draft "$key" "$tab" && continue
  terminal-browser action --browser "$key" --tab "$tab" -- reload >/dev/null
  echo "$key $tab reused"; exit 0
done < <(tabs)

# 2. Any page of the same repo.
while read -r key tab turl; do
  case "$(clean "$turl")" in "$repo" | "$repo"/*) ;; *) continue ;; esac
  has_draft "$key" "$tab" && continue
  # `open` would start a new tab, so navigate this one from inside the page.
  terminal-browser action --browser "$key" --tab "$tab" -- eval "location.assign($(jq -Rn --arg u "$url" '$u'))" >/dev/null
  sleep 3
  # A page can refuse to leave (GitHub's beforeunload handler does on some
  # pages), so check where the tab ended up and open a new tab if it didn't move.
  now="$(terminal-browser action --browser "$key" --tab "$tab" -- get url 2>/dev/null)"
  if [ "$(clean "$now")" = "$page" ]; then
    echo "$key $tab navigated"; exit 0
  fi
  warning "tab $tab stayed on $now, opening a new tab" >&2
  break
done < <(tabs)

# 3. Nothing to reuse.
read -r key tab <<<"$("$SCRIPT_DIR/tb-open.sh" "$session" "$url")"
[ -n "$tab" ] || { error "couldn't open $url"; exit 1; }
echo "$key $tab new"
