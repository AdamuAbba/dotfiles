# Rex puts its own rex first on PATH in its terminals; keep it there.
# Elsewhere (Ghostty, tmux), fall back to the copy inside the app bundle.
if [[ -n "$REX_BIN_DIR" ]]; then
  export PATH="$REX_BIN_DIR:$PATH"
elif [[ -x "/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex" ]]; then
  export PATH="$PATH:/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS"
fi

(( $+commands[rex] )) && source <(rex completion zsh)
