# Rex puts its own rex first on PATH in its terminals; keep it there.
# Elsewhere (Ghostty, tmux), fall back to the copy inside the app bundle.
if [[ -n "$REX_BIN_DIR" ]]; then
  export PATH="$REX_BIN_DIR:$PATH"
elif [[ -x "/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex" ]]; then
  export PATH="$PATH:/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS"
fi

(( $+commands[rex] )) && source <(rex completion zsh)

# Typed in a Rex pane, terminal-browser records the pane and its URL so rex-resume
# can reopen it after a Rex server restart, and forgets the pane when you quit it.
terminal-browser() {
  local url="" arg rc
  case "${1:-}" in
    ls | action | config | setup | upgrade | apps | register-app | unregister-app | shutdown | clear-browsing-data | new-tab) ;;
    *)
      for arg in "$@"; do
        [[ "$arg" == http://* || "$arg" == https://* ]] && { url="$arg"; break; }
      done
      ;;
  esac
  if [[ -z "$url" || -z "${REX_BLOCK:-}" ]]; then
    command terminal-browser "$@"
    return
  fi
  ~/.config/scripts/utils/rex-browser-map.sh "$REX_BLOCK" "$REX_BLOCK" "$url"
  command terminal-browser "$@"
  rc=$?
  ~/.config/scripts/utils/rex-browser-map.sh --forget "$REX_BLOCK"
  return $rc
}
