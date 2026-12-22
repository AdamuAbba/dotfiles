---
name: handoff
description:
  Write a handoff doc for the work in this session, so the user can delete the
  session (with `rsn`) and carry on in a fresh one, often on a new branch for a
  follow-up. From a linked worktree it saves the doc in the main checkout's
  `.handoff/` folder, which the global gitignore keeps out of git and `rsn`
  never deletes. Anywhere else (the main checkout, or a folder outside git) it
  brings the project's own untracked `CLAUDE.md` up to date with the current
  state instead. Use when the user asks for a handoff, a handoff doc, or to wrap
  up a session before nuking it.
---

# Handoff

Write down everything the next session needs, so it starts where this one
stopped without rereading the whole history. The user approves the doc, then
deletes this session with `rsn` themselves.

## 1. Find where the doc goes

First check whether this folder is a linked worktree:

```sh
[ "$(git rev-parse --absolute-git-dir 2>/dev/null)" != \
  "$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" ]
```

If it isn't (the main checkout, or a folder outside git), `rsn` deletes nothing
but the Rex session, and the next session starts in this same folder and reads
its `CLAUDE.md` by itself. Write the handoff into that file instead, following
"Updating CLAUDE.md" below, as long as git doesn't track it
(`git ls-files --error-unmatch CLAUDE.md` fails, or there is no repo). A tracked
`CLAUDE.md` belongs to the project, often to upstream, so leave it alone and
write a `.handoff/` doc as below.

In a linked worktree, `rsn` removes the worktree with
`git worktree remove --force`, which would delete a doc saved inside it. Save it
in the main checkout instead, which every worktree of the repo shares:

```sh
main=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")
mkdir -p "$main/.handoff"
```

Name it after the branch (`<branch>.md`), or after a topic the user gives, such
as `issue-55-followup.md`. If a doc with that name exists, read it and update it
instead of starting over.

## 2. Gather what the next session can't see

- Read the whole discussion of every issue and PR the work touched, with the
  `github` MCP server, as the global "Using GitHub" section says: every comment,
  review and inline thread. Note what is still unanswered.
- Check the project's `gap-` memories, and note which ones the follow-up will
  close.
- Note what this session learned about the repo that cost time: contribution
  rules, test commands that fail locally for known reasons, wording reviewers
  asked for, how to run the app.

## 3. Write the doc

Use these sections, with real links, `file:line` references and exact commands.
Never put secrets, tokens or private keys in it.

```markdown
# Handoff: <topic>

Written <date> by the Claude session in `<folder>`, which is being deleted with
`rsn`. Read this whole file before starting.

## Where things stand

Issue and PR links, merge or review state, who approved, and what is still
unanswered on the PR. One paragraph on what the work did.

## What to do

Numbered steps. For each: the file and line, what to change, and the test to
write. Mark optional items and say who decides them.

## Setting up

The base branch, the command that makes the worktree
(`worktree.sh <issue> <name>`, `worktree.sh <pr>` or `worktree.sh <branch>`),
and the memories to delete when the follow-up merges.

## Things learned in this repo

What the next session shouldn't have to relearn.
```

### Updating CLAUDE.md

When the handoff goes into `CLAUDE.md`, the file is a standing guide to the
project, not a log of one session, so bring the whole file up to date:

- Set its `**Updated:**` line to today's date, the branch and `HEAD`'s short
  hash. If it has none, add one under the title.
- Compare the file with the project as it is now: `git log` since the commit the
  `**Updated:**` line names, `git status`, the folder tree and `symlinks.conf`
  or its equivalent. Fix every statement that is no longer true (a folder that
  was added or removed, a renamed script, a new hook or CI job, a rule that
  changed) in the section it belongs to.
- Keep a `## CURRENT STATE` section right after the overview, holding the first
  three parts of the template above: uncommitted or unpushed changes and what
  they are for, work in progress with its next steps, and the `gap-` memories
  still open. Replace it each time; it describes now, not history.
- Put what this session learned in the section it belongs to (a gotcha under the
  gotchas, a command under the commands), not in a separate list.

## 4. Get approval

For a `.handoff/` doc, show the doc in the chat in a fenced `markdown` block,
with the path it will be saved to. For `CLAUDE.md`, show the change as a diff
with real line numbers. Then ask in the picker: save it, or change something
first. Write the file only after the user picks save.

## 5. Hand over

Never run `rsn` yourself. It ends with `rex session kill` on its own Rex
session, which kills this Claude session in the middle of the tool call, and it
can stop at a "Delete it anyway? [y/N]" prompt. Tell the user what it deletes
and what survives, then give them the command to run:

- In a linked worktree: deleted are this worktree folder, its local branch, and
  this folder's Claude history. Kept are the handoff doc in `<main>/.handoff/`,
  and the project memory (it lives under the main checkout's folder in
  `~/.claude/projects/`).
- Anywhere else: only the Rex session is deleted. The folder, its `CLAUDE.md`,
  the uncommitted changes, the Claude history and the project memory all stay.

```sh
! rsn
```

The next Claude session in this repo, in the main checkout or any worktree, gets
a list of the handoff docs at start and offers them. A session in the main
checkout reads the updated `CLAUDE.md` at start without being asked.
