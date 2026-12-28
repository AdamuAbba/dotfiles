#!/bin/bash
# Draws the rex-key panel, key and title pairs in as many columns as fit, then
# reads one key and runs it on the pane the panel was opened from. A key such as
# "p c" is in the group p: it shows once p is pressed, and Backspace goes back.
#
# Usage: panel.sh <client> <session> <block> <key> <title> [<key> <title>...]
client="$1" session="$2" block="$3"
shift 3
pairs=("$@")
prefix="" # the group that's open, such as "p "
view=()   # the pairs to draw: those in that group, without the prefix

open_group() {
  local i key
  prefix="$1" view=()
  for ((i = 0; i < ${#pairs[@]}; i += 2)); do
    key="${pairs[i]#"$prefix"}"
    [ "$prefix$key" = "${pairs[i]}" ] && [[ "$key" != *" "* ]] && view+=("$key" "${pairs[i + 1]}")
  done
  draw
}

draw() {
  local size rows cols
  size=$(stty size 2>/dev/null) || size="10 120"
  rows=${size% *} cols=${size#* }
  printf '\033[2J\033[H'
  printf '%s\t%s\n' "${view[@]}" | awk -F '\t' -v rows="$rows" -v cols="$cols" '
    # macOS awk measures in bytes, so "…" would push the next column out of line
    { gsub(/…/, "...")
      key[NR] = $1; title[NR] = $2
      if (length($1) > kw) kw = length($1)
      if (length($2) > tw) tw = length($2) }
    END {
      lines = rows - 2; if (lines < 1) lines = 1
      across = int((NR + lines - 1) / lines)
      width = int((cols - 2) / across)
      room = width - kw - 5; if (room > tw) room = tw; if (room < 1) room = 1
      for (line = 1; line <= lines && line <= NR; line++) {
        text = "\n "
        for (n = line; n <= NR; n += lines)
          text = text sprintf(" \033[1;33m%*s\033[0m \033[2m│\033[0m %-*s ", kw, key[n], room, substr(title[n], 1, room))
        printf "%s", text
      }
    }'
}

printf '\033[?25l'
trap draw WINCH
open_group ""
while :; do
  until IFS= read -rsn1 key; do
    [ -t 0 ] || exit 0 # the pane is gone; otherwise a resize interrupted the read
  done

  if [ -n "$prefix" ] && [[ "$key" == $'\x7f' || "$key" == $'\b' ]]; then
    parent="${prefix% }" # "p " has no parent group, "p x " has "p "
    [[ "$parent" == *" "* ]] && parent="${parent% *} " || parent=""
    open_group "$parent"
    continue
  fi

  for ((i = 0; i < ${#pairs[@]}; i += 2)); do
    if [[ "${pairs[i]}" == "$prefix$key "* ]]; then
      open_group "$prefix$key "
      continue 2
    elif [ "${pairs[i]}" = "$prefix$key" ]; then
      # In a session of its own, since the plugin closes this pane before it runs the key
      perl -MPOSIX=setsid -e 'fork and exit; setsid; exec @ARGV' \
        rex "do" rex_key_run index=$((i / 2 + 1)) client="$client" -s "$session" -b "$block" >/dev/null 2>&1 </dev/null
      break
    fi
  done
  exit 0
done
