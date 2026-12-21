# Scripts

Shell scripts, mostly run through aliases. `symlinks.conf` links this folder to
`~/.config/scripts`, which is the path everything else calls them by.

## utils

- `symlinks.sh`: creates (`--create`) or removes (`--delete`) the links listed
  in `symlinks.conf`. Run it from the repo root.
- `helpers.sh`: the `info`, `success`, `warning` and `error` messages the other
  scripts print with
- `tb-helpers.sh`: the terminal-browser steps `rex-resume.sh` and
  `tb-restart.sh` share: wait for a browser to start in a pane, and start one
  with its tabs
- `rex-resume.sh` (alias `rex-resume`): reopens the terminal-browser pages, with
  their tabs, after a Rex server restart (Rex resumes Claude Code itself); see
  `rex/README.md`
- `claude-restart-idle.sh` (alias `claude-restart-idle`): restarts the idle
  Claude Code sessions in Rex with `claude --resume`, so they read changed
  instructions; `--dry-run` lists what it would do
- `update-brew-pkgs.sh` (alias `update-brew-pkgs`): updates Homebrew and every
  package, then runs `claude-restart-idle.sh` when `claude-code` was upgraded
  and `tb-restart.sh` when `terminal-browser` was
- `tb-restart.sh` (alias `tb-restart`): restarts every terminal-browser in Rex
  on the installed version, in the same Rex tab with the same tabs; `--dry-run`
  lists what it would do
- `rex-browser-map.sh`: records which page each terminal-browser pane shows, for
  `rex-resume`
- `rex-browser-tabs.sh`: saves the open tabs of each recorded terminal-browser
  pane every 30 seconds, so `rex-resume` reopens all of them;
  `rex-browser-map.sh` starts it when none is running
- `branch-merged.sh`: prints "merged, safe to delete" next to the branch in the
  Starship prompt and the Claude Code status line once the branch's last commit
  was the head of a merged GitHub PR. It needs `gh` signed in, and caches
  answers in `~/.cache/branch-merged`
- `rex-session.sh`: prints the ID of the Rex session a pane is in, for the
  scripts and hooks that need it
- `tb-open.sh`: opens a page as a background tab in a Rex session's
  terminal-browser, starting one in a Rex tab named "Browser" if the session has
  none, and prints the browser key and tab id
- `tb-focus.sh`: shows a page in a Rex session's terminal-browser and switches
  Rex to it, reloading the tab if the page is already open, otherwise opening it
  with `tb-open.sh`
- `tb-github-tab.sh`: gets a terminal-browser tab for a GitHub URL, reloading a
  tab already on that page or loading it in a tab on the same repo before
  opening a new one, and never touching a tab with a typed draft. Prints the
  browser key, tab id and `reused`, `navigated` or `new`
- `rex-goto-window.sh`: switches the Rex app's screen to a tab of a session with
  `client.tab.goto`, since `rex window focus` only changes the server's active
  window
- `tb-close.sh`: closes one terminal-browser tab, or the browser's Rex tab when
  it is the last one
- `lint-pins.sh`: moves the tool versions pinned in `.github/workflows/lint.yml`
  to the installed Homebrew ones, after checking CI can get them; the pre-commit
  hook runs it
- `rex-keymap-sheet.sh`: the key bindings sheet that `ctrl+g ?` opens in Rex
- `rex-settings.sh` (alias `rex-settings`): saves the Rex app's Settings to
  `rex/settings.plist` (`export`) and applies them on another Mac (`import`,
  with Rex quit)
- `nigiri-setup.sh` (alias `nigiri-setup`): resets nigiri to an empty chain,
  creates a sender and a receiver wallet, and sends the receiver 0.5 BTC
- `router-reboot.sh` (alias `router-reboot`): signs in to the router at
  192.168.1.1 in a background terminal-browser tab and clicks Reboot;
  `--dry-run` stops before the click. It reads the password from the keychain:
  `security add-generic-password -a admin -s router_password -w`

## git

- `worktree.sh` (alias `gw`): makes a worktree next to the repo and opens a Rex
  session for it. `gw <number> [name]` looks the number up on GitHub: for an
  issue it starts a branch where Claude explains the issue and draws it with
  visual-explainer, next to the issue's page in terminal-browser; for a PR it
  checks the PR out and runs `/pr-review`. `gw <branch>` reuses or starts that
  branch and opens Claude with no prompt
- `view-diff.sh` (alias `view-diff`): opens the current branch's changes in
  Neovim with codediff, from its merge base with upstream's default branch (or
  origin's, without an `upstream` remote) to the working tree, so language
  servers work on the changed side; `view-diff <base>` picks another base
- `secret-scan.sh`: scans staged changes or the commits being pushed for secrets
  with betterleaks (`brew install betterleaks`); `git/config` runs it before
  every commit and push Claude makes, and the `secret-scan` skill before those.
  `.github/workflows/secret-scan.yml` runs the same scan on GitHub for every
  push and pull request to `main`, whoever makes it
- `delete-branch.sh` (alias `gbd`): picks branches in fzf and deletes them
  locally and on the remote
- `rex-session-nuke.sh` (alias `rsn`): deletes the Rex session it runs in; in a
  linked worktree it first removes the worktree, its branch, folder and Claude
  Code history, asking before it loses uncommitted or unpushed work

## ai

- `run-prompt.sh` (alias `run-prompt`): runs a prompt from `ai/presets/`
- `claude-session-delete.sh` (alias `ccrm`): picks Claude Code session
  transcripts in fzf and deletes them with their subagent folders. Headless
  `claude -p` runs are hidden unless you pass `--all`. In Rex it opens in a
  floating pane. Mark several with tab (ctrl-a marks all, ctrl-d clears) and
  press enter to delete them together

## mac-os

- `view.sh` (shell function `vcat`): shows a file or piped text read-only in
  Neovim
- `toggle_menu_bar.sh`: hides or shows the macOS menu bar
- `launch_avd.sh`: starts the Android emulator
- `restart_sim_app.sh`, `uninstall-sim-app.sh`: restart or uninstall the app in
  the booted iOS simulator

The last four run from Hammerspoon's MenuHammer menus.
