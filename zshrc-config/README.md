# zsh config

The pieces `zsh/.zshrc` loads, one file per tool. `symlinks.conf` links this
folder to `~/zshrc-config`, which is where `.zshrc` sources them from.

## Adding something

- A new tool gets its own `<tool>.zsh` here and a `source` line in `zsh/.zshrc`.
  Nothing loads a file without that line.
- Aliases all go in `aliases.zsh`, under the matching section, even for a tool
  with its own file.
- Language setup (`PATH` and version managers) goes in `languages/<lang>.zsh`.
- API keys and AI settings go in `ai/`.

## Load order matters

`zsh/.zshrc` sources the files in a fixed order:

1. Everything above the `source $ZSH/oh-my-zsh.sh` line, which is marked "DO NOT
   TOUCH ORDER". `plugins.zsh` loads `languages/*.zsh` before it lists the
   oh-my-zsh plugins, because some plugins need those `PATH` entries.
2. oh-my-zsh itself
3. `fzf.zsh`, `ghostty.zsh`, `rex.zsh` and `auto-reload.zsh`, which need
   oh-my-zsh loaded first, then `kache.zsh` last, so its shims stay ahead of
   `~/.cargo/bin` on `PATH`

`$ZSH`, the path oh-my-zsh loads from, is set in `android.zsh`, not in
`omz-config.zsh`. Removing or moving `android.zsh` breaks oh-my-zsh.

## Files

- `aliases.zsh`: every alias
- `plugins.zsh`: the language files, then the oh-my-zsh plugin list
- `omz-config.zsh`, `zsh-completions.zsh`: oh-my-zsh settings and extra
  completions
- `general_zsh_config.zsh`, `theme.zsh`: general settings and colours
- `homebrew.zsh`: Homebrew's environment
- `ai/providers.zsh`: `GITHUB_TOKEN` and `PENPOT_MCP_TOKEN`, read from the macOS
  keychain; `ai/claude.zsh`: Claude Code settings, and the `claude` function
  that offers a project's handoffs before starting
- `rex.zsh`: Rex on `PATH` and its completion
- `auto-reload.zsh`: reloads an open shell before its next prompt when a file in
  `zsh/` or `zshrc-config/` changed after it started, unless it has jobs
- `kache.zsh`: the kache compiler cache shims on `PATH`, its test runner and
  completion; see `cargo/README.md`
- `tmux.zsh`, `fzf.zsh`, `ghostty.zsh`, `ripgrep.zsh`, `eza.zsh`, `pager.zsh`,
  `ssh.zsh`, `android.zsh`, `text-editor.zsh`: one tool each

## Setting up a new Mac

1. Install oh-my-zsh with its own installer, so it lands in `~/.oh-my-zsh`.
2. Clone the two plugins that don't ship with oh-my-zsh:

   ```bash
   git clone https://github.com/Aloxaf/fzf-tab \
     ~/.oh-my-zsh/custom/plugins/fzf-tab
   git clone https://github.com/wbingli/zsh-claudecode-completion \
     ~/.oh-my-zsh/custom/plugins/zsh-claudecode-completion
   ```

3. Run `scripts/utils/symlinks.sh --create` from the repo root.
4. Store the GitHub token and the Penpot MCP token in the keychain, where
   `ai/providers.zsh` reads them (`security` asks for each token). The Penpot
   token is the `userToken` value in the MCP URL that Penpot's integrations
   settings give you:

   ```bash
   security add-generic-password -a "$USER" -s github_token -w
   security add-generic-password -a "$USER" -s penpot_mcp_token -w
   ```
