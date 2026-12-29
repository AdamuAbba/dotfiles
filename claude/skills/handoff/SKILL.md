---
name: handoff
description:
  Write, list or remove a handoff, the notes that let the user delete a session
  (with `rsn`) and carry on in a fresh one, often on a new branch for a
  follow-up. Handoffs are sections of one `HANDOFFS.md` in the project root, the
  folder its worktrees share, which `rsn` never deletes. Use when the user asks
  for a handoff or a handoff doc, to wrap up a session before nuking it, to see
  the list of handoffs, or to remove one that is done.
---

# Handoff

Write down everything the next session needs, so it starts where this one
stopped without rereading the whole history. The user approves the text, then
deletes this session with `rsn` themselves.

## 1. Find the file

```sh
root=$(~/.config/scripts/utils/project-root.sh)
```

All handoffs of a project are in `$root/HANDOFFS.md`, one `##` section each,
under a `# Handoffs` title. The project's lasting notes are in
`$root/CLAUDE.md`. Every session of the project loads `CLAUDE.md`, and only the
headings of `HANDOFFS.md`, so progress on one task goes in `HANDOFFS.md`.

- **List:** show each heading with its "Written" date and one line on what is
  left to do. Then ask in the picker which one to read, or remove.
- **Remove:** follow "Removing a handoff" below.
- **Write:** go on with step 2. Name the section after the branch, or after a
  topic the user gives, such as `issue-55-followup`. If that section exists,
  update it instead of adding a second one.

Several sessions share the file. Read it again right before every write, change
only your own section with `Edit`, and never rewrite the whole file.

## 2. Gather what the next session can't see

- Read the whole discussion of every issue and PR the work touched, with the
  `github` MCP server, as the global "Using GitHub" section says: every comment,
  review and inline thread. Note what is still unanswered.
- Check the project's `gap-` memories, and note which ones the follow-up will
  close.
- Note what this session learned about the repo that cost time: contribution
  rules, test commands that fail locally for known reasons, wording reviewers
  asked for, how to run the app.

## 3. Write the section

Use these headings, with real links, `file:line` references and exact commands.
Never put secrets, tokens or private keys in it. Inside a section, use `###` and
below, since the start-up hook lists every `##` as a handoff.

```markdown
## <branch or topic>

Written <date> by the Claude session in `<folder>`. Read this whole section
before starting.

### Where things stand

Issue and PR links, merge or review state, who approved, and what is still
unanswered on the PR. One paragraph on what the work did. Uncommitted and
unpushed changes, and what they are for.

### What to do

Numbered steps. For each: the file and line, what to change, and the test to
write. Mark optional items and say who decides them.

### Setting up

The base branch, the command that makes the worktree (`gw <issue> <name>`,
`gw <pr>` or `gw <branch>`), and the memories to delete when the follow-up
merges.
```

A file the next session needs, such as a patch, goes in `$root/.handoff/`, and
the section links to it.

### Lasting notes

What this session learned that holds for any task in the project goes in
`$root/CLAUDE.md`, in the section it belongs to, so it outlives the handoff. If
git tracks that file, it belongs to the project: leave it alone and use the
project memory. While there, fix every statement in it that this session's work
made untrue, and if it has an `**Updated:**` line, set today's date, the branch
and `HEAD`'s short hash.

## 4. Get approval

Show the section in the chat in a fenced `markdown` block, with the path of the
file it goes in. Show changes to an existing section or to `CLAUDE.md` as a diff
with real line numbers. Then ask in the picker: save it, or change something
first. Write only after the user picks save.

## 5. Hand over

Never run `rsn` yourself. It ends with `rex session kill` on its own Rex
session, which kills this Claude session in the middle of the tool call, and it
always asks first in Rex's picker, with "Keep it" on top. Tell the user what it
deletes and what survives, then give them the command to run:

- In a linked worktree: deleted are this worktree folder, its local branch, and
  this folder's Claude history. Kept are `HANDOFFS.md` and `CLAUDE.md` in the
  project root, and the project memory (it lives under the main checkout's
  folder in `~/.claude/projects/`).
- Anywhere else: only the Rex session is deleted. The folder, the uncommitted
  changes, the Claude history and the project memory all stay.

```sh
! rsn
```

The next Claude session in any worktree of the project gets the list of handoffs
at start and offers them.

## Removing a handoff

Remove a section when the user asks, or propose it when its work has merged.
Show the section, say whether its PR merged, and point out anything in it that
is still open and recorded nowhere else. Then ask in the picker: remove it, or
keep it. On yes, delete that section and any file in `$root/.handoff/` that only
it links to. When it was the last section, delete `HANDOFFS.md` too.
