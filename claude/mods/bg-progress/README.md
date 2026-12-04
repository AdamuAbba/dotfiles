# bg-progress

A Claude Code mod that shows a progress bar, rate and time left for each
background command, and a line for each running subagent. It reads the commands'
output files, so it costs no model tokens.

This is my English version of
[Reva1v/bg-progress](https://github.com/Reva1v/bg-progress) (MIT, commit
`3834afa`). It differs in five ways:

- The interface and comments are in English.
- It finds output files on macOS, from the path in the Bash result. The original
  looks in `$TMPDIR/claude`, which Claude Code doesn't use there.
- The side pane opens when a background command starts, and no longer at the
  start of every session.
- A pane that opened by itself closes about 15 seconds after the last job ends.
  One opened with `/bg-pane` stays.
- PowerShell support is gone, since this repo is macOS only.

## Commands

- `/bg-pane`: opens the side pane
- `/bg-progress`: shows or hides the band above the prompt
- `/bg-watch <path> [label]`: follows any log file, from a list kept in
  `~/.claude/bg-progress-watch.json`

The band above the prompt hides while the pane is showing. A pane that opens by
itself needs a wide terminal; in a narrower one only the band shows.

Run the tests with `claude plugin test claude/mods/bg-progress`.
