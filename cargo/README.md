# Cargo

`config.toml` is Cargo's global config. `symlinks.conf` links it to
`~/.cargo/config.toml`.

It runs every `rustc` through [kache](https://github.com/kunobi-ninja/kache), a
compiler cache. A crate compiled in one worktree is stored once in
`~/Library/Caches/kache`, and the next worktree that needs the same crate with
the same toolchain, features and profile restores it as an APFS clone instead of
compiling it. A Nix dev shell and rustup use different toolchains, so their
builds don't share entries.

`zshrc-config/kache.zsh` holds the shell half: the shims on `PATH`, the
`cargo test` runner and the completion. `kache init` would write those lines
into `~/.zshrc`, but it refuses to while that file is a symlink.

Useful commands:

- `kache stats --last-build`: hits and misses of the last build
- `kache explain`: why the last build missed
- `kache monitor`: live cache activity
- `kache clean --stale 14d --dry-run`: what a cleanup would remove

## Setting up a new Mac

1. Install kache from its own tap (the Brewfile lists it once installed):

   ```bash
   brew install kunobi-ninja/kunobi/kache
   ```

2. Run `scripts/utils/symlinks.sh --create` from the repo root, so
   `~/.cargo/config.toml` exists.
3. Create the shims, start the daemon at login, then check the setup:

   ```bash
   kache init --shims
   kache daemon install
   kache doctor --probe
   ```

`config.toml` names `/Users/abba` in its `rustdoc` path, because Cargo doesn't
expand `~` there. Change it if the user name differs.
