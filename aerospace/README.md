# AeroSpace

AeroSpace, the tiling window manager. `symlinks.conf` links this folder to
`~/.config/aerospace`.

`aerospace.toml` sets up:

- Named workspaces on `cmd+0` to `cmd+8`: Browser, Terminal, Editor, Sims/VMs,
  Tools, Media, Misc, Social and Games. `cmd+h` and `cmd+l` step to the previous
  or next workspace; add `shift` to take the focused window along.
- 60 window rules that send each app to its workspace, some floating or full
  screen
- `alt+shift+left` and `alt+shift+right` to move a workspace to another display
- A rounded white border around the focused window, drawn by `borders` when
  AeroSpace starts
- Starting at login

Hammerspoon reloads AeroSpace whenever this folder changes.

## Setting up a new Mac

```bash
brew install --cask nikitabobko/tap/aerospace
brew install felixkratz/formulae/borders
```

Then run `scripts/utils/symlinks.sh --create`, open AeroSpace, and grant it
Accessibility in System Settings > Privacy & Security.
