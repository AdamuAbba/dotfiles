# tmux

tmux configuration. `symlinks.conf` links this folder to `~/.config/tmux`.

- `tmux.conf`: settings and key bindings. The prefix is `ctrl+g`; press it twice
  to send `ctrl+g` to the program in the pane.
- `scripts/session-picker.sh`: `prefix s` opens an fzf popup of sessions; a new
  session starts in the current pane's folder
- `scripts/scratch-popup-toggle.sh`: `prefix f` shows or hides a floating
  scratch shell
- `plugins/`: plugins installed by TPM, the tmux plugin manager. Git ignores
  this folder, so it starts empty on a new Mac.

zsh starts tmux in every new terminal (`zshrc-config/tmux.zsh`), except inside
Rex. Hammerspoon reloads tmux whenever `tmux.conf` changes.

The plugins, all listed in `tmux.conf`: tmux-sensible, tmux-yank,
tmux-pain-control, tmux-fzf, tmux-fzf-url and vim-tmux-navigator.

## Setting up a new Mac

After `scripts/utils/symlinks.sh --create`, clone TPM, then let it install the
rest:

```bash
git clone https://github.com/tmux-plugins/tpm ~/.config/tmux/plugins/tpm
```

Then start tmux and press `prefix I` (capital i) to install the plugins.
