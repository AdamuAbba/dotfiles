# worktree-rex

Git worktrees for Rex, with one session per worktree: `rust-payjoin::feat-x` is
the worktree `feat-x` of `rust-payjoin`, with a Claude tab and a Terminal tab.

| Key            | Shell alias   | What it does                              |
| -------------- | ------------- | ----------------------------------------- |
| `ctrl+g p w l` | `gw`          | List this repo's worktrees                |
| `ctrl+g p w d` | `rsn`         | Delete the worktree and session you're in |
|                | `gw <number>` | Start on a GitHub issue or PR             |
|                | `gw <branch>` | Start or reopen a branch                  |

Both keys are also in the command palette, as "List Worktrees" and "Delete This
Worktree".

## The list

Enter on a worktree offers Switch, which goes to its session or makes one, and
Delete. The main checkout can't be deleted, so Enter switches to it right away.

Text that isn't in the list is handled like the arguments of `gw`:

- `474`, an issue: starts the branch `issue-474-<words from the title>`, where
  Claude explains the issue and draws it with visual-explainer, next to the
  issue's page in terminal-browser. `474 cookie-auth` names it instead
- `1988`, a PR: checks the PR out, and Claude runs `/pr-review`
- `fix-typo`, a branch: reuses the branch, or starts it from the default branch,
  and opens Claude with no prompt

New worktrees go next to the checkout you're in.

## Deleting

Deleting removes the worktree's folder, branch, Claude Code history and Rex
session. It always asks first, with "Keep it" on top, and says when uncommitted
changes, commits that are on no remote or a handoff doc would be lost. `rsn` in
a terminal lists them in full. Outside a linked worktree it only closes the
session.

## Files

- `init.lua`: the actions and their keys
- `worktree.sh`: the list, and everything `gw` does
- `delete.sh`: deletes a worktree and its session

They need `git`, `gh` and `jq`.

## Credit

Based on the idea of [rex-worktree](https://github.com/wuyuxiangX/rex-worktree)
by [wuyuxiangX](https://github.com/wuyuxiangX) (MIT): listing, switching to and
safely deleting worktrees from Rex's own picker. That plugin keeps one session
per repo with a tab per worktree, and has more features. This one keeps a
session per worktree and is written from scratch around my own scripts.
