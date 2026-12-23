# shytype's dotfiles

**Disclaimer**: I have mostly stolen and adapted configurations from various
sources (some credited in code comments), including GitHub repositories, AI
generated code, Reddit posts, and my imaginary girlfriend **Shylina**. I do not
claim ownership of the original configurations or ideas. Steal as much as you
want, baby it's open source

## Table of Contents

- [Installation](#installation)
- [Folders](#folders)
- [License](#license)

## Installation

Clone the repo to `~/Documents/dotfiles`. Hammerspoon, Neovim's Markdown linter
and the zsh completions expect it there.

1. Clone this repository:

   ```bash
   git clone https://github.com/AdamuAbba/dotfiles.git ~/Documents/dotfiles
   cd ~/Documents/dotfiles
   ```

2. Install Homebrew and everything in the `Brewfile` (see
   [homebrew](homebrew/README.md)):

   ```bash
   bash homebrew/brew-install.sh
   ```

3. Install oh-my-zsh and its two extra plugins (see
   [zshrc-config](zshrc-config/README.md)).

4. Create the symlinks:

   ```bash
   bash scripts/utils/symlinks.sh --create
   ```

5. Turn on the git hook that keeps `homebrew/Brewfile` and `rex/settings.plist`
   in sync and lints the staged files with Prettier, markdownlint, StyLua,
   shellcheck and ruff (all in the Brewfile). `.github/workflows/lint.yml` runs
   the same checks on GitHub:

   ```bash
   git config core.hooksPath .githooks
   ```

6. Work through the "Setting up a new Mac" section of each folder's README
   below. They cover what lives outside this repo: downloads, keychain items and
   app permissions.

7. Let `sudo` ask for Touch ID instead of your password. The file lives outside
   the repo and survives macOS updates:

   ```bash
   sed 's/^#auth/auth/' /etc/pam.d/sudo_local.template | sudo tee /etc/pam.d/sudo_local
   ```

## Folders

- [claude](claude/README.md): Claude Code settings, skills, hooks and plugins
- [rex](rex/README.md): Rex, and getting programs back after a server restart
- [terminal-browser](terminal-browser/README.md): the browser that runs in a
  terminal pane
- [homebrew](homebrew/README.md): the package list and how it stays current
- [hammerspoon](hammerspoon/README.md): window rules, watchers and menus
- [scripts](scripts/README.md): what each script does and what runs it
- [cargo](cargo/README.md): Cargo settings and the kache compiler cache
- [zshrc-config](zshrc-config/README.md): the zsh files and their load order
- [eza](eza/README.md): the `ls` theme and the script that generates it
- [tmux](tmux/README.md): tmux, its scripts and plugins
- [aerospace](aerospace/README.md): workspaces and window rules
- [karabiner](karabiner/README.md): key remapping
- [nvim](nvim/README.md): Neovim

## License

My own code and configs here are under the [MIT license](LICENSE). Files that
came from other people keep their own licenses: the Spoons in
`hammerspoon/.hammerspoon/Spoons/` name their author and license in each
`init.lua`, and the Iosevka fonts in `fonts/` are under the
[SIL Open Font License](https://github.com/be5invis/Iosevka/blob/main/LICENSE.md).
The same goes for anything I adapted from someone else's config.
