#!/usr/bin/env bash
# SessionStart/SessionEnd hook: remember which Claude session runs in which Rex
# pane, for claude-restart-idle and worktree-rex's delete.sh.
[ -n "$REX_BLOCK" ] || exit 0
input=$(cat)
dir="${REX_CLAUDE_STATE:-$HOME/.local/state/rex-claude}"
file="$dir/${REX_BLOCK#block:}.json"
session=$(jq -r '.session_id' <<<"$input")

if [ "$(jq -r '.hook_event_name' <<<"$input")" = "SessionEnd" ]; then
  # Only a deliberate exit forgets the pane. A reboot ends the session with
  # reason "other", and that is exactly the case to keep.
  case "$(jq -r '.reason' <<<"$input")" in
    prompt_input_exit | logout)
      [ "$(jq -r '.session_id' "$file" 2>/dev/null)" = "$session" ] && rm -f "$file"
      ;;
  esac
  exit 0
fi

# A Claude started by another Claude (claude -p from a Bash tool) inherits
# REX_BLOCK but doesn't own the pane, so it must not overwrite the mapping.
pid=$PPID
while [ "$pid" -gt 1 ] && [ "$(ps -o ucomm= -p "$pid" | tr -d ' ')" != "claude" ]; do
  pid=$(ps -o ppid= -p "$pid" | tr -d ' ')
done
rex_session=$(~/.config/scripts/utils/rex-session.sh) || exit 0
foreground=$(rex block call -s "$rex_session" -b "$REX_BLOCK" process 2>/dev/null | jq -r '.foreground.pid')
[ "$pid" = "$foreground" ] || exit 0

mkdir -p "$dir"
jq -n --arg block "$REX_BLOCK" --arg rex_session "$rex_session" --argjson input "$input" \
  '{block: $block, rex_session: $rex_session, session_id: $input.session_id, cwd: $input.cwd, transcript: $input.transcript_path}' >"$file"
