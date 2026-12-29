export CLAUDE_COMPLETION_SESSION_LIMIT=0

# Plain `claude` in a project with handoffs asks in Rex's picker which one to
# continue, then starts Claude on it. With arguments it is the normal command.
claude() {
  if (( $# )) || [[ -z "$REX_BLOCK" || ! -t 0 || ! -t 1 ]]; then
    command claude "$@"
    return
  fi

  local message asked=1
  message="$("$HOME/.config/scripts/utils/handoff-pick.sh")"
  # 2 means Rex couldn't show the picker, so Claude offers the handoffs itself
  (( $? == 2 )) && asked=
  CLAUDE_HANDOFF_ASKED=$asked command claude ${message:+"$message"}
}
