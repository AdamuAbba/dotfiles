CONFIG_DIR="$HOME/.config"
SCRIPT_DIR="$CONFIG_DIR/scripts"

#============================================= ios =============================================
alias sim-clean="rm -r $HOME/Library/Developer/CoreSimulator/Caches"
alias xcode-clean="rm -rf $HOME/Library/Developer/Xcode/DerivedData/* && rm -rf $HOME/Library/Caches/org.swift.swiftpm"
alias check-running-sim="xcrun simctl list devices | grep -B 1 Booted"

#TODO: make into scripts and exec with hammerspoon=>MenuHammer toggle menu
alias hide-menu-bar='osascript -e "tell application \"System Events\" to set autohide menu bar of dock preferences to true"'
alias show-menu-bar='osascript -e "tell application \"System Events\" to set autohide menu bar of dock preferences to false"'
alias finder-show-hidden="defaults write com.apple.finder AppleShowAllFiles true && killall Finder"
alias finder-hide-hidden="defaults write com.apple.finder AppleShowAllFiles false && killall Finder"

#============================================= bitcoin =============================================
alias rpcauth="python3 $HOME/Documents/bitcoin/share/rpcauth/rpcauth.py"
alias edit-bitcoin="nvim $HOME/Library/Application\ Support/Bitcoin/bitcoin.conf"
alias edit-litd="nvim $HOME/Library/Application\ Support/lit/lit.conf"
alias bitcoin-cli="$HOME/Documents/bitcoin/build/bin/bitcoin-cli -conf=$HOME/Library/Application\ Support/Bitcoin/bitcoin.conf"
alias bitcoind="$HOME/Documents/bitcoin/build/bin/bitcoind -conf=$HOME/Library/Application\ Support/Bitcoin/bitcoin.conf"
alias nigiri-setup="$HOME/.config/scripts/utils/nigiri-setup.sh"

#============================================= lnd =============================================
alias edit-lnd="nvim ~/Library/Application\ Support/Lnd/lnd.conf"
alias lnd="lnd --configfile=$HOME/Library/Application\ Support/Lnd/lnd.conf"

#============================================= AI =============================================
alias run-prompt="$HOME/.config/scripts/ai/run-prompt.sh"
alias ccrm="$SCRIPT_DIR/ai/claude-session-delete.sh"

#============================================= github =============================================
alias edit-git-global="nvim $HOME/.config/git/config"
alias edit-git-local='nvim "$(git rev-parse --show-toplevel)/.git/config"'
alias gbd="$SCRIPT_DIR/git/delete-branch.sh"
alias gprw="$SCRIPT_DIR/git/pr-worktree.sh"
alias giw="$SCRIPT_DIR/git/issue-worktree.sh"
alias view-diff="$SCRIPT_DIR/git/view-diff.sh"
alias rsn="$SCRIPT_DIR/git/rex-session-nuke.sh"

#============================================= POSIX/Unix util (enhancements) ========================================
# Claude Code's shell copies these aliases, and its commands parse ls output
if [[ -z $CLAUDECODE ]]; then
  alias ls="LS_COLORS= eza --group-directories-first --grid --no-quotes --color=always --sort=type --all --icons=always --no-filesize --no-time --no-user --no-permissions --show-symlinks"
else
  alias ls="ls -p -a --color=always"
fi

#============================================= tools =============================================
alias rm='trash'
alias update-brew-pkgs="$HOME/.config/scripts/utils/update-brew-pkgs.sh"
alias agg="agg -v --theme dracula --font-size 23 --font-family '$THEME_FONT' --fps-cap 60"
alias sqlite3="sqlite3 -table -readonly -ifexists"
alias rex-resume="$HOME/.config/scripts/utils/rex-resume.sh"
alias rex-settings="$HOME/.config/scripts/utils/rex-settings.sh"
alias router-reboot="$HOME/.config/scripts/utils/router-reboot.sh"
alias claude-restart-idle="$HOME/.config/scripts/utils/claude-restart-idle.sh"
alias tb-restart="$HOME/.config/scripts/utils/tb-restart.sh"

#============================================= zsh =============================================
alias reload-zsh="omz reload"

#============================================ rust stuff =============================================  
alias payjoin-cli="$HOME/Documents/rust-payjoin/target/debug/payjoin-cli"
