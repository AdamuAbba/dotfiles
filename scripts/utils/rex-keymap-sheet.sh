#!/bin/bash
# Rex cheat sheet: lists the key bindings in my Rex config with each action's
# title, until esc or q is pressed. rex/keys.lua opens it in a floating pane on ctrl+g ?.

# Titles come from the server's actions plus the app's, since client.* actions live in the app
app=$(rex client ls --json | jq -r '[.clients[] | select(.info.kind == "app")][0].client_id // empty')
titles=$({
  rex actions --json
  [ -n "$app" ] && rex -C "$app" actions --json
} | jq -s '[.[].actions[] | {(.name): .title}] | add')

printf '\n  Rex key bindings\n\n'
rex keymap --json |
  jq -r --argjson titles "$titles" '.bindings | sort_by(.source | split(":") | [.[0], (.[1] | tonumber)]) | .[] |
    [(.keys | join(" ")),
     ($titles[.action] // .action) + (if .args then " (" + ([.args[] | tostring] | join(", ")) + ")" else "" end)] |
    @tsv' |
  column -t -s $'\t' |
  sed 's/^/  /'
printf '\n  esc or q to close'
while IFS= read -rsn1 key; do
  case "$key" in
    $'\e' | q) exit 0 ;;
  esac
done
