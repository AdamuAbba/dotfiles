# Rex

Configuration for Rex, Superlogical's terminal multiplexer (in beta).
`symlinks.conf` links this folder to `~/.config/rex`.

- `init.lua`: bindings that mirror Ghostty's (`ctrl+shift+t` for tabs,
  `ctrl+shift+p` for splits, `ctrl+shift+hjkl` to move between panes), then
  loads `keys.lua`
- `keys.lua`: the `ctrl+g` prefix bindings, the floating scratch terminal
  (`ctrl+g f`), the key bindings sheet (`ctrl+g ?`), the quick switcher on its
  Sessions (`ctrl+g s`) or Blocks (`ctrl+g b`) list, and a tab picker without a
  key ("Pick a Tab" in the command palette). The tab picker needs a Rex server
  from 0.1.0-preview.21 on, the first with `rex.ui.pick`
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

## Setting up a new Mac

1. Install Rex.app. It brings its own server and the `rex` command.
2. Run `scripts/utils/symlinks.sh --create` from the repo root.
3. Quit Rex, run `scripts/utils/rex-settings.sh import`, then open Rex again. It
   applies the saved Settings; Rex ignores them if it is running.
4. Open a new shell. `zshrc-config/rex.zsh` puts `rex` on `PATH`, loads its
   completion, and wraps `terminal-browser` (see below).
5. Check that Claude Code is wired up:

   ```bash
   rex skill status
   ```

   The skill (`claude/skills/rex`) and its session-start hook (in
   `claude/settings.json`) are already in this repo, so it should report both as
   current.

6. Install leaf and add it to Rex. `leaf rex install` writes its plugin to
   `rex/plugins/leaf/` (ignored by git), and `init.lua` loads it once it's
   there. Homebrew core has an unrelated `leaf`, so install it by its tap:

   ```bash
   brew install deepanshumishraa/tap/leaf
   leaf rex install
   ```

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
Unsaved edits are lost. Every other pane comes back as an empty shell.

`rex-resume` (an alias in `zshrc-config/aliases.zsh`) reopens the
terminal-browser pages, which `scripts/utils/rex-browser-map.sh` records when
they open: from the md-preview hook, the pr-review skill, or typing
`terminal-browser <url>` in a pane (the wrapper in `zshrc-config/rex.zsh`).
Every tab comes back, in order, with the same one in front.
`scripts/utils/rex-browser-tabs.sh` saves the tab list every 30 seconds, so a
tab opened less than 30 seconds before the restart is lost. The records live in
`~/.local/state/rex-claude/browsers`, and `rex-resume --dry-run` shows what it
would do.
