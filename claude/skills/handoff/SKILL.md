---
name: handoff
description:
  Write a handoff doc for the work in this session, so the user can delete the
  session (with `rsn`) and carry on in a fresh one, often on a new branch for a
  follow-up. Saves it in the main checkout's `.handoff/` folder, which the
  global gitignore keeps out of git and `rsn` never deletes. Use when the user
  asks for a handoff, a handoff doc, or to wrap up a session before nuking it.
---

# Handoff

Write down everything the next session needs, so it starts where this one
stopped without rereading the whole history. The user approves the doc, then
deletes this session with `rsn` themselves.

## 1. Find where the doc goes

`rsn` removes a linked worktree with `git worktree remove --force`, which would
delete a doc saved inside it. Save it in the main checkout instead, which every
worktree of the repo shares:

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

## 4. Get approval

Show the doc in the chat in a fenced `markdown` block, with the path it will be
saved to, and ask in the picker: save it, or change something first. Write the
file only after the user picks save.

## 5. Hand over

Never run `rsn` yourself. It ends with `rex session kill` on its own Rex
session, which kills this Claude session in the middle of the tool call, and it
can stop at a "Delete it anyway? [y/N]" prompt. Tell the user what it deletes
and what survives, then give them the command to run:

- Deleted: this worktree folder, its local branch, and this folder's Claude
  history.
- Kept: the handoff doc in `<main>/.handoff/`, and the project memory (it lives
  under the main checkout's folder in `~/.claude/projects/`).

```sh
! rsn
```

The next Claude session in this repo, in the main checkout or any worktree, gets
a list of the handoff docs at start and offers them.
