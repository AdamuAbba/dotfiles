---
name: pr-review
description:
  Review a GitHub PR hands-on in two phases. Phase 1 checks it out, runs tests,
  validates the behavior for real and reports what the PR does and what was
  found. Phase 2 drafts review comments (tACK/ACK/NACK) for the user to post,
  only when the user asks for them. Use whenever the user asks to review a PR,
  and again for phase 2. With no PR number or URL, reviews the currently
  checked-out branch as the PR.
---

# PR review

The user wants reviews grounded in evidence, not a read of the diff. Every
review checks out the PR, runs it, and validates what it claims to do.

It runs in two phases. Phase 1 (steps 0 to 6) ends with the report, so the user
can understand the PR and ask about it first. Phase 2 (step 7) drafts the
comments to post, and starts only when the user asks for them.

## 0. Identify the PR

- With a PR number or URL: use it as given and follow every step as written.
- Without one: the PR branch is already checked out locally. Review `HEAD` of
  the current branch and find its PR in this order:
  1. `gh pr view --json number,url,headRefOid` (works when the branch tracks a
     PR, e.g. after `gh pr checkout`).
  2. Otherwise
     `gh pr list --repo <upstream owner/repo> --head <branch> --state all --json number,url,headRefOid,headRepositoryOwner`,
     using the `upstream` remote if there is one, else `origin`. Branch names
     collide across forks, so accept a result only if its `headRefOid` equals
     `git rev-parse HEAD`. If a name match exists with a different SHA, tell the
     user the local branch differs from the PR head and ask whether to continue.
  3. If no PR matches, continue anyway: review the branch against
     `git merge-base HEAD <upstream>/master` (fetch first), take title and
     author from the commits, and say there's no GitHub PR attached.
- Tell the user which PR (or bare branch) and which head SHA you're reviewing
  before going further.
- In Rex (`REX_BLOCK` is set), open the PR page as a background tab in the
  session's browser once you have its URL:
  `~/.config/scripts/utils/tb-open.sh "$REX_BLOCK" <PR url>`. It prints the
  browser key and the tab id. Leave the tab open for the user, who closes it. To
  read or scroll the page yourself, use
  `terminal-browser action --browser <key> --tab <id> -- snapshot` (or `scroll`,
  `click`, `eval`); without `--tab` the action works on whichever tab is in
  front. Skip this when there's no GitHub PR or you're not in Rex.

## 1. Gather

- Read the PR with the `github` MCP tool `pull_request_read`, one method per
  call and small pages: `get`, `get_commits`, `get_check_runs` (CI),
  `get_reviews`, `get_review_comments` (inline threads, with resolved state) and
  `get_comments`. Note the CI status and what other reviewers already said.
- Save the diff with `gh pr diff <n> > <scratchpad file>`, and list files with
  `gh pr view <n> --json files`. `get_diff` and `get_files` would put the patch
  text in context (49 KB on #1392).
- On a re-review, compare the head with the `commit_id` of your last review in
  `get_reviews`. If the history was rewritten, the old ACK no longer covers it,
  so test again before re-ACKing.
- With no PR found in step 0, use `git log` and `git diff <merge-base>...HEAD`
  instead, and skip CI and reviewer notes.

## 2. Check out

- Confirm the working tree is clean. If it isn't, stop and ask.
- `gh pr checkout <n>` (the user's review request authorizes this checkout
  only).
- Don't switch back afterward. Tell the user which branch they're on.
- With no PR number given, skip the checkout and stay on the current branch. The
  clean-tree check still applies.
- In Rex, open the diff for the user in a background Rex tab named "Diff":
  `rex window new "Diff" -c "$(git rev-parse --show-toplevel)" --focus=false -- ~/.config/scripts/git/view-diff.sh`.
  It shows codediff in Neovim with language servers on the changed side. Skip
  this outside Rex.
- In Rex, once the code is checked out, build a visual overview with the
  `visual-explainer:diff-review` skill (Skill tool, args `PR #<n>`, or the
  merge-base range when there's no GitHub PR) and show it in a second background
  tab after the PR page tab, as "Visual explainer pages" in the global
  instructions describes: no `--open`, opened with `tb-open.sh`. Treat the fixes
  it suggests as notes for the review comments in step 7; never apply them to
  the PR's code. Skip this outside Rex.

## 3. Understand

- Separate mechanical changes (version bumps, renames) from logic changes. Spend
  the effort on the logic.
- Read every changed function in full, plus its callers (use LSP where
  available).
- Flag any behavior change that the PR description or commits don't mention.

## 4. Run checks

- Type check and the tests for the affected areas, run the way the project runs
  them.
- Run the full suite when the change is broad.
- If a lot of tests fail at once, check your invocation against a known-good
  baseline before reporting failures.
- For multi-commit PRs, also run the type check and affected tests at each
  commit (so `git bisect` works), then return to the PR branch head. Report one
  line per commit.

## 5. Validate the behavior for real

- Exercise the changed behavior against real software (binaries, containers, the
  app), not only mocks. Include the "before" case when it shows why the change
  is needed.
- Write throwaway scripts in the scratchpad. Clean up images and containers
  afterward.
- Be explicit about anything that couldn't be validated, and why.
- Test every fix you plan to suggest before drafting it (inline suggestions,
  diffs in the main comment, test additions). Save pristine copies of the
  touched files to the scratchpad, apply the fix, add or update specs so new
  branches are covered, then run the specs with coverage, `tsc`, eslint,
  prettier, and the same real-app scenario that exposed the problem. Restore the
  files from the pristine copies and confirm they match (checksums,
  `git status`). A partial check (e.g. the RPC via `bitcoin-cli` but not Polar's
  code) doesn't count as tested.

## 6. Report (follow the CLAUDE.md explanation style)

- What the PR does in real-world terms, then a table of what was run and the
  result.
- Use tables for any comparison or status (per-node results, pulled vs built,
  before vs after), with only the prose needed to explain them. Keep the report
  short; put long detail only where a finding needs it.
- Findings ranked by importance, with evidence. Suggested code changes as diffs
  with real line numbers.
- Known gaps.
- End phase 1 here, without drafting any comment. Open the picker in its own
  message after the report, with "Draft the review comments (Recommended)" first
  and an option for each follow-up the report suggests (dig into a finding, test
  another case). Answer questions about the PR in the meantime.

## 7. Phase 2: draft comments for the user to post

- Start only when the user asks for the comments, in the picker or in words. If
  the PR's head moved since phase 1, say so and rerun steps 4 and 5 on the new
  commits first.
- Fold in what came up while the user asked about the PR: drop or reword a
  finding they disagreed with, and test a new one like the rest.
- Main comment's first line is a short thank-you to the PR author by GitHub
  handle (e.g. "Thanks @author for putting this together!").
- Next comes one of: `tACK <short sha>:` (tested), `ACK <short sha>:` (reviewed
  but not run), `Concept ACK`, or `NACK`, followed by what was tested and how,
  then notes.
- ACK the head commit's hash once per PR (it covers every commit beneath it).
  For multi-commit PRs, add a per-commit breakdown under it as a plain bulleted
  list (never a table): each short hash with what was tested at that commit. If
  the author force-pushes, the hash changes and a re-ACK with the new hash is
  needed.
- Inline comments with `file:line`, labeled "Nit" or "non-blocking" where that
  applies.
- Only suggest changes that passed step 5's fix testing, and say briefly in the
  comment how each was verified. Inline comments only work on files the PR
  changes; put other fixes in the main comment.
- Write them in plain first-person prose with no em dashes. Never post them; the
  user does. Only when the user asks for a pending review, put them on the PR as
  one, as the "Using GitHub" section of the global instructions says, and leave
  submitting to the user. Never call `submit_pending`.
- No tables in comments. Tables belong only in the chat report (step 6).
- Present the main comment in its own ```markdown code block, never as a `>`
  blockquote, so the user can copy it without picking up quote markers.
- Present inline comments in the chat like this:
  - Say how many there are, then give each its own heading,
    `## Comment N of M: post on <path>:<line>`, with the path in backticks, from
    the repo root, and the line on the PR head (`<start>-<end>` when the
    suggestion replaces several lines, which the user selects on GitHub before
    pasting).
  - Put each comment in one ````markdown block that the user copies whole and
    pastes as one GitHub comment: the prose first, then each suggested change as
    a ```suggestion block inside it.
  - Above the block, outside it, a bold label for the user only:
    **`<path>:<start>-<end>`**: what the change does. Use the repo-root path and
    the PR-head lines it replaces, or for a pure insertion the neighbouring line
    the suggestion repeats. Never put a label or an explanation meant for the
    user inside a block.
  - A suggested change can only edit lines of the file the comment is posted on.
    Never give a suggestion that creates a new file or touches another file. Ask
    for it in the prose instead, naming the path and putting the file's content
    in its own fenced block inside the comment block.
  - GitHub replaces the selected lines with a suggestion block's contents
    exactly as written, so use no `+`/`-` markers or hunk headers, never a
    `diff` code block, and keep the file's indentation. An empty block deletes
    the lines. To add a line, post on a neighbouring line and repeat it in the
    block next to the new one.
  - Separate comments with headings only: the terminal prints `---` as literal
    text.

## Project notes: Polar

- Tests: `CI=true yarn -s test --watchAll=false <paths>`. Bare `npx jest` skips
  the TS transform and fails every suite.
- Installed apps read `docker/nodes.json` from master, so check every new image
  tag with the `docker-hub` tool `getRepositoryTag` (namespace
  `polarlightning`). `images[].architecture` should list both `amd64` and
  `arm64`; ignore the small `unknown` entries. If Docker isn't running, ask in a
  picker whether to start it, and use `curl` on the Hub API if the user says no.
- When images aren't published, test node binaries directly. If `docker build`
  can't download them, download on the host and mount them into
  `debian:stable-slim`.
- For version bumps, runtime-test in the app: build the images under their
  `polarlightning/<repo>:<tag>` names, run `yarn dev`, and drive Polar with the
  `polar` MCP server tools (installed globally, user scope; if they aren't
  loaded, ask the user to restart with `claude --continue`). Fall back to
  `POST localhost:37373/api/mcp/execute` only if the tools are unavailable.
  Check that nodes start, open channels, and send and receive payments. Test the
  newest and oldest version of each range, and compare against the currently
  published version.
- Polar dev uses the real `~/.polar` (overriding `HOME` doesn't isolate Electron
  on macOS). Back up `networks.json` first, ask before creating networks, and
  delete test networks afterwards.
- Always `docker rmi` the locally built `polarlightning/*` images when done, or
  the user's installed Polar will silently use them instead of pulling the
  official ones.
- Test on the user's architecture and note it. Apple Silicon is arm64, and some
  bugs are arm64-only.
