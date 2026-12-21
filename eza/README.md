# eza

`theme.yml` is the theme for [eza](https://github.com/eza-community/eza), which
the `ls` alias in `zshrc-config/aliases.zsh` runs. `symlinks.conf` links this
folder to `~/.config/eza`, and `zshrc-config/eza.zsh` points eza at it with
`EZA_CONFIG_DIR`, since eza doesn't look there on macOS by itself.

The theme has two parts:

- The top is written by hand in the Monokai Pro Classic palette that Neovim
  uses, with directories in purple.
- The `filenames` and `extensions` sections at the end are generated, so each
  file type gets its own color. The colors come from the
  [Material Icon Theme](https://github.com/PKief/vscode-material-icon-theme),
  the most used fill in each icon's SVG, with
  [colors.json](https://github.com/ChinaGodMan/UserScripts/blob/main/github-file-list-beautifier-plus/colors.json)
  filling in types Material lacks.

`generate-theme.py` rebuilds the generated part from the latest Material icons,
and keeps everything above it. Run it after Material adds file types:

```bash
python3 eza/generate-theme.py
```

Neovim reads the same two sections when it starts
(`nvim/lua/ui/mini-icons.lua`), so oil and codediff color file icons the way
`ls` does, and a rebuild reaches it on the next start. It reads each entry's
`filename` color from one line, so keep that line format if the generator
changes.

The `ls` alias clears `LS_COLORS` for each run, because oh-my-zsh sets it and it
overrides `theme.yml`. It only applies outside Claude Code: Claude's shell
copies the aliases, and its commands parse `ls` output.

## Setting up a new Mac

Nothing beyond the Brewfile and `symlinks.sh --create`.
