# Claude Code

Claude Code's configuration. `symlinks.conf` links each item into `~/.claude`.

- `settings.json`: plugins and their marketplaces, hooks, permissions and
  environment variables
- `keybindings.json`: key bindings
- `skills/`: skills, such as `pr-review`
- `hooks/`: scripts that `settings.json` runs on events
- `mods/`: local mods, loaded through `CLAUDE_CODE_PLUGIN_DIRS` in
  `settings.json` (`bg-progress`, progress bars for background commands;
  `code-block-copy`, switched off in favour of prismantis)
- `global-instructions.md`: the global instructions, linked to
  `~/.claude/CLAUDE.md` (named differently here because `~/.gitignore_global`
  ignores every `CLAUDE.md`)
- `statusline-command.sh`: the status line script

## Setting up a new Mac

Run `scripts/utils/symlinks.sh --create` from the repo root first, so the links
above exist.

### Plugins

`settings.json` lists each plugin in `enabledPlugins` and each third-party
marketplace in `extraKnownMarketplaces`. If a plugin is missing, install it by
the name in `enabledPlugins`:

```bash
claude plugin install visual-explainer@visual-explainer-marketplace
claude plugin list
```

### Language servers for the LSP plugins

The LSP plugins only start a server that is already installed:

| Language   | Server                | Install with                         |
| ---------- | --------------------- | ------------------------------------ |
| Lua        | `lua-language-server` | `brew install lua-language-server`   |
| Rust       | `rust-analyzer`       | `rustup component add rust-analyzer` |
| TypeScript | bundled with plugin   | `brew install node`                  |
| Kotlin     | `kotlin-lsp`          | `brew install --cask kotlin-lsp`     |
| Ruby       | `ruby-lsp`            | `brew install ruby-lsp`              |
| Python     | `pyright-langserver`  | `brew install pyright`               |
| Swift      | `sourcekit-lsp`       | comes with Xcode                     |

### visual-explainer's page check

visual-explainer checks each page it renders in a hidden, windowless browser
before showing it. That needs two downloads that live outside this repo:

```bash
npm install --prefix ~/.claude/plugins --no-save --no-package-lock \
  playwright-core
~/.claude/plugins/node_modules/.bin/playwright-core install \
  chromium-headless-shell
```

The first puts the `playwright-core` library (14 MB) in
`~/.claude/plugins/node_modules`. It has to sit there, above the plugin's
folder: the plugin loads it as a library, and Node doesn't look in npm's global
folder for libraries. Plugin updates leave this folder alone.

The second downloads the hidden browser (about 208 MB, with FFmpeg) into
`~/Library/Caches/ms-playwright`, which every Playwright install shares.

Without them, pages still render, and the plugin says it skipped the check. If
the check later reports a missing browser after `playwright-core` updates, run
the second command again.

### Argent

`npx @swmansion/argent@latest init -y` installs the `argent` MCP server and
writes its `argent-*` skills into `skills/`. `.gitignore` keeps those skills out
of git, since Argent rewrites them on every update, so run it again on a new
Mac.

### Tools the hooks call

- `md-preview.sh` serves previews with `gh-markdown-preview`
  (`gh extension install yusukebe/gh-markdown-preview`) and, in Rex, shows them
  in terminal-browser (`brew install --cask terminal-browser`). It skips
  Markdown in this repo.
- `rex-session-map.sh` needs Rex and `jq`.
- `no-secret-bypass.sh` scans with betterleaks (`brew install betterleaks`), as
  do the commit and push hooks in `git/config`, which only act on Claude's
  commands.
