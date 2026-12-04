---
name: commit-push
description:
  Stage the working tree's changes, write a commit message that follows the repo's own commit rules (or the
  seven rules at cbea.ms/git-commit when it has none), commit, and push to origin, with the user's approval at
  every step. Start it only with `/commit-push`.
disable-model-invocation: true
---

# Commit and push

Running `/commit-push` asks for one commit and one push of the current branch to `origin`. It allows nothing
else: no amend, rebase, merge, reset, stash, tag, force push or new branch. Each step below ends with a picker
(context in one message, the picker in the next), and the next step starts only after the user picks to go on.
Every picker has a "Stop here" option that leaves everything as it is.

## 1. Look at the repo

- Report the branch, its upstream, and `origin`'s URL. Stop if `HEAD` is detached, there's no `origin`, or a
  merge, rebase or cherry-pick is in progress.
- `git fetch origin`, then report how far the branch is ahead of and behind its upstream. If it's behind, say
  so: the push in step 6 would be refused, and bringing those commits in is the user's job, not this skill's.

## 2. Find the commit rules

- Look in the repo for `CONTRIBUTING.md` (root, `.github/`, `docs/`), agent files (`AGENTS.md`, `CLAUDE.md`), a
  commitlint config, `.gitmessage`, and the pull request template. For a project the user doesn't own, read
  them from upstream's default branch with the `github` MCP server, as the global instructions say.
- Read each one in full and quote the rules about commits: format (such as Conventional Commits), types and
  scopes, subject length, sign-off, issue links, AI disclosure, and one change per commit.
- Look at `git log --oneline -15` too. When the documents say nothing about format, follow what the history
  does consistently, and say that's where it came from.
- With no rules in documents or history, use the seven rules from https://cbea.ms/git-commit/#seven-rules:
  separate subject from body with a blank line, keep the subject to 50 characters, capitalize it, no period at
  its end, imperative mood, wrap the body at 72, and use the body to explain what and why, not how.
- Picker: go on with these rules, or change them.

## 3. Stage

- List every change from `git status --porcelain`, grouped as modified, deleted and new, one line each.
- Ask before staging any file that usually holds secrets (see the `secret-scan` skill), whatever the scan says.
- If the changes cover unrelated concerns and the rules want one change per commit, say which groups you see.
- Picker: stage everything listed, leave some out (the user names them), or stop.
- Stage by name with `git add -- <paths>`, never `git add -A` or `git add .`, then show `git diff --cached --stat`.

## 4. Scan for secrets

- Follow the `secret-scan` skill's steps 2 and 3: read the staged diff yourself, then run the scan. If it finds
  anything, its rules take over, and this flow waits until the user decides.

## 5. Write the message and commit

- Draft the message from the staged diff and the rules from step 2, in a ```text block, followed by the
  attribution lines the session's system reminder asks for, if any. No em dashes, as the global instructions say.
- Say how it meets each rule, one line per rule.
- Picker: commit with this message, change it, or stop.
- Save the message in the scratchpad and run `git commit -F <file>`. The hooks in `git/config` scan again;
  never skip them. If a hook fails, stop and report it; don't retry another way.
- Show `git log -1 --stat`.

## 6. Push

- Show what the push sends: `git log --oneline origin/<branch>..HEAD` (or every commit, for a branch new to
  `origin`), and which remote branch it goes to.
- Picker: push to `origin/<branch>`, or stop and leave the commit local.
- `git push origin <branch>`, adding `-u` only when the branch has no upstream. Never `--force` or
  `--force-with-lease`. If the push is refused, report why and stop.
- Report the result in one line, with the commit's link on GitHub when `origin` is there.
