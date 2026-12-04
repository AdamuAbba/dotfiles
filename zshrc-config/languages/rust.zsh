export PATH=$HOME/.cargo/bin:$PATH

# corepc-node, which payjoin's tests use to run bitcoind, keeps its downloaded
# bitcoind here instead of in each target/, so a new worktree or a cargo clean
# doesn't fetch it from bitcoincore.org again. Its tests read this at run time.
export BITCOIND_DOWNLOAD_DIR="$HOME/Library/Caches/corepc-node"
