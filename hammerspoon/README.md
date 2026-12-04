# Hammerspoon

Hammerspoon configuration. `symlinks.conf` links `.hammerspoon/` to
`~/.hammerspoon`.

- `init.lua`: loads the Spoons below, hides the Dock icon, then starts the
  watchers
- `helpers/`: shared functions (alerts, keys, displays, media)
- `watchers/`: code that reacts to events
  - `pathwatcher.lua` reloads Hammerspoon when a file in this folder changes,
    reloads AeroSpace or Ghostty when their config folder changes, and reloads
    tmux when `tmux/tmux.conf` changes
  - `application.lua` centres and maximises Finder, Activity Monitor, System
    Settings, Safari, Ghostty, Netflix, WhatsApp and ChatGPT when they open or
    come to the front
  - `caffeinate.lua` and `screen.lua` exist but are switched off in
    `watchers/init.lua`
- `Spoons/`: plugins, first downloaded and now maintained in this repo; edit
  them like any other file here
  - MenuHammer: a keyboard menu, toggled with `cmd+shift+ctrl+q`. It is a
    modified copy of [FryJay/MenuHammer](https://github.com/FryJay/MenuHammer),
    and its menus live in `Spoons/MenuHammer.spoon/MenuConfigDefaults.lua`.
  - KSheet: a sheet of the current app's shortcuts, opened from a MenuHammer
    menu; `ctrl+[` hides it
  - SpoonInstall and EmmyLua: installing Spoons, and Lua type annotations for
    editor completion

## Setting up a new Mac

```bash
brew install --cask hammerspoon
```

Then run `scripts/utils/symlinks.sh --create` from the repo root, open
Hammerspoon, and grant it Accessibility in System Settings > Privacy & Security
so it can move windows and read keys.
