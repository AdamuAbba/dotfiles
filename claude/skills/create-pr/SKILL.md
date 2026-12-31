---
name: create-pr
description:
  Open a GitHub pull request's compare page in terminal-browser, with the title
  and body already filled in, so the user can review it and press Create pull
  request or Create draft pull request themselves. If the branch already has an
  open or draft PR, updates its title or body with gh pr edit once the user
  approves the change. Use when the user asks to open, create or start a PR, to
  "get the PR page up", or to change an existing PR's title or description.
  Never creates the PR itself, except in a repo the user marked for direct PRs.
---

# Create PR

Get a pull request ready to submit and hand the last click to the user. The user
always presses **Create pull request** or **Create draft pull request**
themselves. This skill never does, except in a repo marked for direct PRs (see
"Direct PRs"). When the branch already has a PR, it updates that PR's title or
body instead (see "Update an existing PR").

## Hard limits

- Never create the PR: no `gh pr create` without `--web`, no `gh api` call that
  creates one, no `create_pull_request` from the `github` MCP server, and no
  `terminal-browser action` that clicks, presses Enter in, or submits the form.
  Reading the page is fine. Filling a field is fine when a step below says so.
  "Direct PRs" below is the only exception, and only for the repos it covers.
- Never push without approval. "Git needs my approval" applies: if the branch
  isn't on a remote, stop and offer to push it in the picker, and push only if
  the user picks that.
- Never open a PR whose text the user hasn't approved in the chat. No picker for
  that approval: it hides the text, even when the text is in an earlier message.
  Show the title, the base branch and the body, ask the question in text, and
  end the turn. Go on only when the user's reply says to.
- The one other write allowed is `gh pr edit <number> --title/--body-file` on
  the branch's own open or draft PR, after the user approves the exact change in
  text. Never change anything else with it: no draft or ready state, reviewers,
  labels, assignees, base branch or attachments.

## 1. Check the branch

Run these read-only checks from the repository and show one line per result:

```sh
git rev-parse --abbrev-ref HEAD
git rev-parse --abbrev-ref --symbolic-full-name @{u}
git status --short
git rev-parse HEAD @{u}
gh repo set-default --view
gh pr view --json number,state,isDraft,title,url
```

If `gh pr view` finds a PR whose `state` is `OPEN` (draft or not), go to "Update
an existing PR" below instead of steps 2 to 6. If it finds a closed or merged
one, tell the user and ask with the picker whether to open a new PR.

Stop and tell the user if the working tree has uncommitted changes, the branch
has no upstream, or the local and remote commits differ. If
`gh repo set-default --view` prints nothing, ask with the picker which
repository the PR targets (usually the `upstream` remote for a fork) and pass it
as `--repo OWNER/REPO` below; don't run `gh repo set-default` yourself.

## 2. Write the title and body

- For a project the user doesn't own, follow the global "Contributing to other
  people's projects" section first: the upstream CONTRIBUTING.md, the pull
  request template, and agent files decide what the description must contain
  (linked issues, a named reviewer, checklists, AI disclosure).
- Write the body from [`template.md`](template.md), merged with the repo's own
  pull request template the way that file says.
- Use the `human-readable` skill for the body, before drafting it.
- Default title: the commit subject when the PR has one commit.
- Save the body to `<scratchpad>/pr-description.md`, show it in the chat in a
  fenced `markdown` block with the title and base branch above it, ask whether
  to go on, and end the turn with no picker. Point out any `@mention` that will
  notify someone. If the user asks for changes, show the new text the same way.
  In a repo marked for direct PRs, ask the question in "Direct PRs" instead, and
  skip steps 3 to 6.

## 3. Build the compare URL

`gh` builds GitHub's prefilled compare URL. Setting `GH_BROWSER=echo` makes it
print the URL instead of opening a browser:

```sh
U="$(GH_BROWSER=echo gh pr create --web --title '<title>' --body-file <scratchpad>/pr-description.md)"
```

- Add `--base <branch>` or `--repo OWNER/REPO` only when step 1 needs them.
- `--draft` fails with `--web` ("the `--draft` flag is not supported with
  `--web`"); the user picks draft on the page instead.
- Check that `$U` is a single line starting with `https://github.com/`.
- If `$U` is over 8,000 characters, the body is too long for a URL: build it
  again without `--body-file`, and fill the body in step 5.

## 4. Open it in terminal-browser

In Rex (`REX_BLOCK` is set), get a tab with `tb-github-tab.sh`: it loads the
compare URL in a tab already on the same repo, or opens a new background tab
when there's none, and never touches a tab with text typed into a box. It prints
the browser key, the tab id and `reused`, `navigated` or `new`:

```sh
read -r K T HOW < <(~/.config/scripts/utils/tb-github-tab.sh "$REX_BLOCK" "$U")
```

Outside Rex, run `terminal-browser "$U"` and tell the user it opened beside the
conversation.

## 5. Check the page without submitting

Read the page in that tab. Without `--tab`, an action works on whichever tab is
in front:

```sh
terminal-browser action --browser "$K" --tab "$T" -- get title
terminal-browser action --browser "$K" --tab "$T" -- snapshot -i
terminal-browser action --browser "$K" --tab "$T" -- eval 'document.querySelector("textarea[name=\"pull_request[body]\"]")?.value.slice(0,80)'
```

- A GitHub sign-in page: tell the user to sign in in that tab, then reload it.
  Never type credentials.
- An empty body after a long-body fallback: fill the textarea with
  `terminal-browser action --browser "$K" --tab "$T" -- fill` using the approved
  text, and nothing else on the page.
- "There isn't anything to compare" or a wrong base: report it and stop.

## 6. Hand over

In Rex, bring the page to the front and switch the Rex app to the browser's tab.
Don't use `tb-focus.sh` here: it reloads the page, which would wipe a body
filled in step 5.

```sh
terminal-browser action --browser "$K" --tab "$T" --follow -- get url
W=$(terminal-browser ls --all --json | jq -r --arg key "$K" '.browsers[] | select(.key == $key) | .pane.tab')
~/.config/scripts/utils/rex-goto-window.sh "$REX_BLOCK" "$W"
```

Tell the user the title and body are filled in, and which button to use: the
arrow next to **Create pull request** opens **Create draft pull request**. Then
stop. Once the user says the PR exists, read it with the `github` MCP server and
give its number and link.

## Direct PRs

A repo is marked for direct PRs when the project's root `CLAUDE.md` (in the
folder `~/.config/scripts/utils/project-root.sh` prints) has a "Create PRs
directly" line that names it as `OWNER/REPO`. Only the user's own file counts:
if git tracks that `CLAUDE.md`, ignore the line. The name must match the repo
the PR goes to.

1. Do steps 1 and 2 above. After showing the title, the base branch and the body
   in the chat, ask in text whether to create it, create it as a draft, or
   change something first, and end the turn with no picker. The user's reply is
   the approval to create this one PR.
2. Create it, adding `--draft` if the user asked for that. `--head` keeps `gh`
   from pushing anything:

   ```sh
   gh pr create --repo OWNER/REPO --base <branch> --head <branch> --title '<title>' --body-file <scratchpad>/pr-description.md
   ```

3. Read it back with `gh pr view <number> --json title,body,baseRefName,isDraft`
   and check it matches what the user approved. Give its link, and in Rex show
   it with `~/.config/scripts/utils/tb-focus.sh "$REX_BLOCK" <PR url>`.

If the command fails, report the error and stop. Don't try another way.

## Update an existing PR

1. Save the PR's current text, so the change can be shown and undone:

   ```sh
   gh pr view <number> --json title -q .title > <scratchpad>/pr-title-old.txt
   gh pr view <number> --json body -q .body > <scratchpad>/pr-body-old.md
   ```

2. Write the new title and body following step 2 above (the contribution rules
   and the `human-readable` skill still apply). Compare the commits listed under
   Changes with the branch: a rebase or an amend gives them new SHAs, and new
   commits need a line. When a second commit turns up on a PR that had one, add
   the section. A body written before the template keeps its own structure,
   unless the user asks to change it. Save them as
   `<scratchpad>/pr-title-new.txt` and `<scratchpad>/pr-body-new.md`.
3. Show the change in the chat as a unified diff of old against new, title and
   body separately, point out any new `@mention` that will notify someone, ask
   whether to apply it, and end the turn with no picker.
4. Once the user approves, update only what changed:

   ```sh
   gh pr edit <number> --title "$(cat <scratchpad>/pr-title-new.txt)" --body-file <scratchpad>/pr-body-new.md
   ```

   Leave out `--title` or `--body-file` when that part didn't change.

5. Read the PR back with `gh pr view <number> --json title,body` and check it
   matches the new files. Give the PR's link, and keep the old files so the user
   can ask to undo it.
