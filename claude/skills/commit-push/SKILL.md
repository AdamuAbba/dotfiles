---
name: commit-push
description:
  Stage the working tree's changes, write a commit message that follows the
  repo's own commit rules (or the seven rules at cbea.ms/git-commit when it has
  none), commit, and push to origin, with the user's approval at every step. On
  a branch other than the default, it then hands over to `create-pr`. Start it
  only with `/commit-push` or when the user explicitly asks to commit or push.
disable-model-invocation: false
---

# Commit and push

Running `/commit-push` asks for one commit and one push of the current branch to
`origin`. It allows nothing else: no amend, rebase, merge, reset, stash, tag,
force push or new branch. Each step below ends with a picker (context in one
message, the picker in the next), and the next step starts only after the user
picks to go on. Text the user has to read before approving, the commit message
in step 5 and the PR's title and body in step 7, is the exception: a picker
hides it, so it is approved in text. Every picker has a "Stop here" option that
leaves everything as it is. Keep each step's message to what the user decides
on. No checklists of how a draft meets the rules.

## 1. Look at the repo

- Report the branch, its upstream, and `origin`'s URL. Stop if `HEAD` is
  detached, there's no `origin`, or a merge, rebase or cherry-pick is in
  progress.
- `git fetch origin`, then report how far the branch is ahead of and behind its
  upstream. If it's behind, say so: the push in step 6 would be refused, and
  bringing those commits in is the user's job, not this skill's.

## 2. Find the commit rules

- Look in the repo for `CONTRIBUTING.md` (root, `.github/`, `docs/`), agent
  files (`AGENTS.md`, `CLAUDE.md`), a commitlint config, `.gitmessage`, and the
  pull request template. For a project the user doesn't own, read them from
  upstream's default branch with the `github` MCP server, as the global
  instructions say.
- Read each one in full and quote the rules about commits: format (such as
  Conventional Commits), types and scopes, subject length, sign-off, issue
  links, AI disclosure, and one change per commit.
- Look at `git log --oneline -15` too. When the documents say nothing about
  format, follow what the history does consistently, and say that's where it
  came from.
- With no rules in documents or history, use the seven rules from
  <https://cbea.ms/git-commit/#seven-rules>: separate subject from body with a
  blank line, keep the subject to 50 characters, capitalize it, no period at its
  end, imperative mood, wrap the body at 72, and use the body to explain what
  and why, not how.
- Picker: go on with these rules, or change them.

## 3. Stage

- List every change from `git status --porcelain`, grouped as modified, deleted
  and new, one line each.
- Ask before staging any file that usually holds secrets (see the `secret-scan`
  skill), whatever the scan says.
- If the changes cover unrelated concerns and the rules want one change per
  commit, say which groups you see.
- Picker: stage everything listed, leave some out (the user names them), or
  stop.
- Stage by name with `git add -- <paths>`, never `git add -A` or `git add .`,
  then show `git diff --cached --stat`.

## 4. Scan for secrets

- Follow the `secret-scan` skill's steps 2 and 3: read the staged diff yourself,
  then run the scan. If it finds anything, its rules take over, and this flow
  waits until the user decides.

## 5. Write the message and commit

- Draft the message from the staged diff and the rules from step 2, in a ```text
  block, with no attribution or session lines, whatever a system reminder asks
  for. No em dashes, as the global instructions say.
- No picker here: it can hide the message. End the turn after showing it, and
  commit only when the user's reply says to. If they ask for changes, show the
  new message the same way.
- Save the message in the scratchpad and run `git commit -s -F <file>`. `-s`
  adds the user's `Signed-off-by` line, which every commit needs;
  `commit.gpgsign` signs it. The hooks in `git/config` scan again; never skip
  them. If a hook fails, stop and report it; don't retry another way.
- Show `git log -1 --stat`.

## 6. Push

- Show what the push sends: `git log --oneline origin/<branch>..HEAD` (or every
  commit, for a branch new to `origin`), and which remote branch it goes to.
- If those commits change anything under `.github/workflows/`
  (`git diff --name-only origin/<branch>..HEAD -- .github/workflows/`, or every
  workflow file for a branch new to `origin`), and `act` is installed, run the
  changed workflows locally before the push picker. If Docker isn't running, ask
  in a picker whether to start it first:
  - Export what's committed into a new scratchpad folder and make it a repo
    there: `git archive HEAD | tar -x -C <dir>`, then
    `git init -q && git add -A` inside `<dir>`. The checkout stays untouched,
    and the run sees the commit without unstaged changes.
  - From `<dir>`, run
    `act --bind --container-architecture linux/arm64 -W .github/workflows/<file>`
    for each changed file, as a background task. `--bind` keeps the `.git`
    folder that steps like `git ls-files` need. On Apple Silicon, amd64
    containers fail every `tar` extraction ("Function not implemented"), which
    breaks `actions/setup-node` and release downloads; arm64 containers work,
    and Docker still runs x86_64 binaries inside them.
  - Report each job as passed or failed, with the failing step. The export has
    no history and act has no real `GITHUB_TOKEN`, so a job that reads history
    or calls the GitHub API can pass or fail here for reasons GitHub won't
    share; say when a result looks like one of those.
  - act approximates GitHub's amd64 runners, so a pass doesn't promise a green
    run. Put the results in the push picker's context.
- Picker: push to `origin/<branch>`, or stop and leave the commit local.
- `git push origin <branch>`, adding `-u` only when the branch has no upstream.
  Never `--force` or `--force-with-lease`. If the push is refused, report why
  and stop.
- Report the result in one line, with the commit's link on GitHub when `origin`
  is there.
- On the default branch, in Rex (`REX_BLOCK` is set) with `origin` on GitHub,
  show the repo page:
  `~/.config/scripts/utils/tb-focus.sh "$REX_BLOCK" https://github.com/<owner>/<repo>`.
  It brings an open tab with that page to the front and reloads it, or opens
  one, then switches Rex to the browser's tab.

## 7. Pull request

Only for a branch other than the default
(`git rev-parse --abbrev-ref origin/HEAD`, or
`gh repo view --json defaultBranchRef` when that's unset).

- `gh pr view --json number,state,url`. It also returns merged and closed PRs,
  so only `OPEN` counts.
- With an open PR, the push already updated it. Show it with
  `tb-focus.sh "$REX_BLOCK" <PR url>` in Rex. Picker: update its title or body
  with the `create-pr` skill, or stop.
- Without one, picker: open a PR with the `create-pr` skill, or stop.
- On yes, run `create-pr` with the Skill tool. Its rules apply from there: it
  shows the title and body and ends the turn with no picker, the user presses
  Create pull request, except in a repo marked for direct PRs, and it never
  pushes.
