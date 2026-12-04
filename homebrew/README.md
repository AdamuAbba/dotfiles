# Homebrew

The list of packages installed on this Mac, and the scripts around it.

- `Brewfile`: every installed package, written by `brew bundle dump`
- `brew-install.sh`: installs Homebrew, then everything in the `Brewfile`
- `brew.rake`: a `rake brew:update` task. Nothing loads it: the repo has no
  `Rakefile`.

## The Brewfile updates itself

Don't edit `Brewfile` by hand. The pre-commit hook in `.githooks/` runs
`brew bundle dump --force` before every commit, which rewrites the file from
what is installed and stages it. Install or remove a package, commit, and the
`Brewfile` follows. Git only runs the hook once this is set in the repo:

```bash
git config core.hooksPath .githooks
```

Besides Homebrew formulas (`brew`), casks (`cask`) and taps (`tap`), the dump
also lists tools installed with other package managers, so `brew bundle`
reinstalls them too:

- `npm` global packages, such as `@github/copilot-language-server`
- `cargo` crates, such as `mdbook`
- `go` binaries (`lnd` and `lncli`)
- `uv` tools (`cmakelint`)

## Setting up a new Mac

```bash
bash homebrew/brew-install.sh
```

To install from the list when Homebrew is already there:

```bash
brew bundle --file=homebrew/Brewfile
```

Some tools come from elsewhere and aren't in the `Brewfile`:

- Neovim's extra language servers and formatters: the table in `CLAUDE.md` at
  the repo root
- Claude Code plugin downloads: `claude/README.md`
