# The shell setup `kache init` would add to ~/.zshrc, which it won't edit while
# that file is a symlink into this repo.
(( $+commands[kache] )) || return

# kache's shims (cargo, rustdoc, cc, clang, gcc) go first on PATH. Cargo builds
# then hold a lease that stops `kache clean` removing their target directory,
# and Make and CMake builds reach the cache too.
export PATH="$HOME/.local/lib/kache/shims:$PATH"

# cargo test waits for the CPU slots builds use. Being set here, it overrides a
# runner in a project's .cargo/config.toml; none of mine set one.
: "${CARGO_TARGET_AARCH64_APPLE_DARWIN_RUNNER:=kache test-runner}"
export CARGO_TARGET_AARCH64_APPLE_DARWIN_RUNNER

if [[ -o interactive ]]; then
  source <(kache completions zsh)
fi
