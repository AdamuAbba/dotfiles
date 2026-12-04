# Reloads this shell before its next prompt when its config changed after it
# started, so open shells pick up new aliases and settings without reload-zsh.
# A shell with jobs waits until they finish, since the reload would drop them.
zmodload zsh/datetime zsh/parameter
typeset -g _zsh_started=$EPOCHSECONDS
typeset -ga zsh_reload_watch=("$HOME/Documents/dotfiles/zsh/.z*" "$HOME/zshrc-config/**/*.zsh")

_zsh_reload_if_changed() {
  (( ${#jobstates} )) && return
  # ms-N matches files modified less than N seconds ago, so after this shell started
  local -aU changed=(${^~zsh_reload_watch}(N.ms-$((EPOCHSECONDS - _zsh_started))))
  (( ${#changed} )) || return
  print -P "%F{8}${(j:, :)${changed[@]:t}} changed, reloading zsh%f"
  omz reload
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _zsh_reload_if_changed
