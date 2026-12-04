#!/usr/bin/env bash
# PreToolUse hook that backs up the secret scan in git/config. It denies Bash commands
# that would skip that scan, and scans files the GitHub tools write without git.
scan=~/.config/scripts/git/secret-scan.sh
input=$(cat)

deny() {
  jq -n --arg reason "$1" '{
    hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $reason}
  }'
  exit 0
}

case "$(jq -r '.tool_name' <<<"$input")" in
  Bash)
    command=$(jq -r '.tool_input.command' <<<"$input")
    # Quoted text, such as a commit message, can mention a flag without using it, unless
    # it is itself a command
    bare=$command
    grep -qE '(sh|xargs)[[:space:]].*-[a-z]*c|eval[[:space:]]' <<<"$command" ||
      bare=$(perl -0pe "s/'[^']*'//g; s/\"(\\\\.|[^\"\\\\])*\"//g" <<<"$command")
    git='(^|[^[:alnum:]_.-])git([[:space:]][^;&|]*)?[[:space:]]'
    if grep -qE "${git}(commit|push|merge)([[:space:]][^;&|]*)?[[:space:]]--no-v" <<<"$bare" ||
      grep -qE "${git}commit([[:space:]][^;&|]*)?[[:space:]]-[a-zA-Z]*n" <<<"$bare" ||
      { grep -qE "${git}(commit|push|commit-tree|config)([[:space:]]|$)" <<<"$bare" &&
        grep -qE 'hook\.secret-scan|CLAUDECODE|GIT_CONFIG' <<<"$command"; }; then
      deny "This would skip the secret scan that runs before Claude's commits and pushes (scripts/git/secret-scan.sh). Run the git command without the bypass. If the scan reports a false positive, show it to the user and let them decide."
    fi
    ;;
  mcp__github__*)
    if ! out=$(jq -r '.tool_input | .. | strings' <<<"$input" | "$scan" stdin 2>&1); then
      deny "The secret scan stopped this GitHub write. Show the user this and don't retry without their decision: $out"
    fi
    ;;
esac
exit 0
