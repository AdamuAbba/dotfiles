#!/usr/bin/env bash
# PreToolUse hook: reject Write/Edit/MultiEdit calls that add em dashes.
# Only counts em dashes the change introduces, so editing a file that
# already contains some is not blocked.
input=$(cat)

count() { grep -o '—' | wc -l | tr -d ' '; }

tool=$(jq -r '.tool_name' <<<"$input")
case "$tool" in
  Write)
    path=$(jq -r '.tool_input.file_path' <<<"$input")
    after=$(jq -r '.tool_input.content // .tool_input.file_text // ""' <<<"$input" | count)
    before=0
    [ -f "$path" ] && before=$(count <"$path")
    ;;
  Edit)
    after=$(jq -r '.tool_input.new_string // ""' <<<"$input" | count)
    before=$(jq -r '.tool_input.old_string // ""' <<<"$input" | count)
    ;;
  MultiEdit)
    after=$(jq -r '[.tool_input.edits[].new_string] | join("\n")' <<<"$input" | count)
    before=$(jq -r '[.tool_input.edits[].old_string] | join("\n")' <<<"$input" | count)
    ;;
  *) exit 0 ;;
esac

if [ "$after" -gt "$before" ]; then
  jq -n '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: "This change adds an em dash (—). Rewrite each affected sentence so it keeps its meaning without one: use a comma, a colon, parentheses, or split it into two sentences. Do not just swap in a hyphen. Then retry the same change."
    }
  }'
fi
exit 0
