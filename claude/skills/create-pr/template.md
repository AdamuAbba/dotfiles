# Default pull request description

`create-pr` fills this in for step 2 and merges it with the repo's own template.
Edit the block below to change what every PR starts from.

```text
<Closes #N. or Follow-up to #N., when there is one.> <What was wrong and what happens now, in two to four sentences, with the number that matters most if there is one.>

## Changes

- <commit-sha>: <What this commit does, in one or two sentences.>
- <commit-sha>: <...>

<Only what a reviewer can't see from the diff: a known gap, a tradeoff or a question. Leave it out when there is none.>

<What the repo asks for: a named reviewer, AI disclosure, its checklist.>
```

## Filling it in

- Keep it short: about 100 words before the repo's checklist. No Problem or
  Testing headings, unless the repo's template has them.
- With one commit, leave out the whole Changes section. The opening already says
  it.
- With several, list every commit, oldest first, with 8-character SHAs:
  `git log --reverse --abbrev=8 --format='%h %s' <base>..HEAD`. Say what the
  commit does for the reader instead of repeating its subject.
- Write the SHA bare, with nothing attached in front and no backticks, so GitHub
  turns it into a link: `46a6be13:` works, `commit-46a6be13:` doesn't.
- Write each paragraph and bullet on one line. GitHub shows a line break inside
  a paragraph as a line break.

## Merging it with the repo's template

- The repo's template wins: keep its headings, their order, its checklists and
  its wording.
- Put the opening under its matching heading, such as Description or Summary,
  and the commit list under Changes or What changed. A part with no matching
  heading goes above the repo's template.
- Fill in the repo's other sections briefly. Never leave its placeholder text
  in.
- Tick a checkbox only when it's true. Ask the user about any you can't check.
- With several templates (`.github/PULL_REQUEST_TEMPLATE/`), ask the user which
  one fits.
