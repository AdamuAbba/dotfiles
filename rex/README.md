# Rex

Configuration for Rex, Superlogical's terminal multiplexer (in beta).
`symlinks.conf` links this folder to `~/.config/rex`.

- `init.lua`: loads `keys.lua`, `ask.lua` and `custom.lua`, and sets which
  programs come back after a restart (see "Getting programs back after a
  restart"). It has no key bindings of its own
- `keys.lua`: the `ctrl+g` prefix bindings, with the quick switcher on its
  Sessions (`ctrl+g s`) or Blocks (`ctrl+g b`) list. A plugin's own key is set
  in the plugin
- `ask.lua`: the `ask_pick` action, which lets shell scripts show a list in the
  command palette through `scripts/utils/rex-pick.sh`
- `custom.lua`: loads every plugin in `plugins/custom/`
- `helpers.lua`: what those plugins share, such as starting a plugin's script
  and showing its result as a notification
- `rexpkg/`: written by `rexpkg`, which installs plugins from the community
  registry: the list of installed plugins and the loader. Only `options.lua` is
  edited by hand. No plugins are installed yet
- `plugins/custom/`: my own plugins, one folder each (see "Adding a plugin").
  The rest of `plugins/` is ignored by git: rexpkg installs its plugins there
  - `ccrm` (also a shell alias, and "Delete Claude Sessions" in the command
    palette): lists Claude Code session transcripts. Tick the ones to go and
    press Cmd+Return; once you confirm, it moves them to the Trash with their
    subagent folders. From the palette, the result comes as a macOS
    notification. The alias takes `--all`, to also list headless `claude -p`
    runs, and `--dry-run`, which only shows what you ticked
  - `worktree-rex` (`ctrl+g p w`, and the shell aliases `gw` and `rsn`): lists
    the repo's git worktrees, each with a Rex session of its own, to switch to,
    make or delete. See its [README](plugins/custom/worktree-rex/README.md)
  - `gbd` (also a shell alias, and "Delete Git Branch" in the command palette):
    lists the branches of the repo the focused pane is in and, once you confirm,
    deletes the one you pick locally and on the remote
  - `float-term`: one floating scratch terminal per session (`ctrl+g f`)
  - `keymap-list`: lists the key bindings and runs the one you pick (`ctrl+g ?`)
  - `tab-picker`: "Pick a Tab" in the command palette
  - `rex-key`: `ctrl+g` opens a panel that lists the keys that can follow and
    runs the one you press; any other key closes it. It loads last and takes
    over every `ctrl+g` key, so bind them as usual (`ctrl+g>x`) in `keys.lua` or
    a plugin. `ctrl+g p` opens the plugins group, and Backspace goes back
- `ctrl+hjkl` (in `keys.lua`) move between Rex panes and Neovim splits alike,
  through vim-rex-navigator. Neovim installs it
  (`nvim/lua/util/vim-rex-navigator.lua`), and until Neovim has started once on
  a new Mac, the keys only move between Rex panes.
- `themes/`: a custom colour theme, in Ghostty's theme format
- `settings.plist`: the app's Settings (font, theme, cursor, tabs, panes). Rex
  keeps these in its macOS preferences, not in a file, so this copy carries them
  to another Mac. The pre-commit hook refreshes it on every commit; run
  `rex-settings export` to refresh it by hand.

After editing a file here, check and apply it:

```bash
rex config check
rex config reload
```

## Adding a plugin

Make a folder in `plugins/custom/` with an `init.lua` that calls `rex.action`.
Give the plugin a layer of its own under `ctrl+g p`: pick a free letter, name
the layer with `helpers.groups["p x"] = "Name"`, and bind each action one key
deeper with `rex.bind("ctrl+g>p>x>l", ...)`. `worktree-rex` is the example; the
older plugins have a single key right under `ctrl+g p`. A shell script that does
the work goes beside it as `run.sh`; start it with `run_script` from
`helpers.lua`, which shows its result as a notification. `custom.lua` finds the
folder on the next `rex config reload`. If a plugin fails to load, the others
still work and the command palette shows "Plugin Failed to Load" with its name;
run that to see the error.

## Setting up a new Mac

1. Install Rex.app. It brings its own server and the `rex` command.
2. Run `scripts/utils/symlinks.sh --create` from the repo root.
3. Quit Rex, run `scripts/utils/rex-settings.sh import`, then open Rex again. It
   applies the saved Settings; Rex ignores them if it is running.
4. Open a new shell. `zshrc-config/rex.zsh` puts `rex` on `PATH` and loads its
   completion.
5. Check that Claude Code is wired up:

   ```bash
   rex skill status
   ```

   The skill (`claude/skills/rex`) and its session-start hook (in
   `claude/settings.json`) are already in this repo, so it should report both as
   current.

## Updating Rex

An app update puts its new server next to the running one, but the old server
keeps running until it restarts (Settings > Server > Rex Server). Restarting
stops every program in every pane. Check the version afterwards:

```bash
rex server status | grep -E 'version|sessions'
```

The saved sessions live in `~/Library/Application Support/rex/servers/`, one
folder per server socket. Back that folder up before a big update.

## Getting programs back after a restart

A restart keeps every session, tab and pane. Rex starts Claude Code sessions
again by itself, in the same conversation, through the hook `rex skill setup`
installs (server preview.25 and later). Neovim comes back too when it ran in a
folder under `~/Documents` with at most one file or folder, or with `-c` as
`view-diff` runs it (the rules in `init.lua`, server preview.26 and later).
Unsaved edits are lost. terminal-browser (0.19 and later) comes back with its
tabs: it tells Rex how to restore itself, and the
`resume.trust.terminal-browser` rule in `init.lua` lets Rex run that. Every
other pane comes back as an empty shell.
