---
name: secret-scan
description:
  Check staged changes for secrets (API keys, tokens, passwords, private keys)
  with betterleaks before committing. Use every time before running git commit
  or git push for the user, before writing files to GitHub with the github MCP
  tools, and when the user asks to scan for secrets. It never gives permission
  to commit or push.
---

# Secret scan

The user must have asked for the commit or push: this skill only checks it.

1. Stage only the files the user's request covers, by name. Never `git add -A`
   or `git add .`. If a file that usually holds secrets is among them (`.env*`,
   `*.pem`, `*.key`, `id_*`, `.netrc`, `credentials*`, a wallet or seed file),
   stop and ask before staging it, whatever the scan says.
2. Read the staged diff yourself (`git diff --cached --stat`, then the files
   that could hold secrets). The scan matches known patterns, so a password in
   plain words or a seed phrase can pass it.
3. Run `~/.config/scripts/git/secret-scan.sh`. No output and exit 0 means clean.
4. Commit or push as asked. The hooks in `git/config` scan again, on the exact
   content.

When something is found:

- Stop. Give the user the rule, file and line, with the value redacted. Never
  print the value, and never turn on `--validation`, which sends it to the
  provider.
- Ask in the picker what to do: take it out, or treat it as a false positive.
  Only the user decides, and only they ask for a `betterleaks:allow` comment or
  a `.betterleaksignore` entry.
- Never skip the scan (`--no-verify`, unsetting `CLAUDECODE`, changing the hooks
  in `git/config`).
- A secret in a commit that isn't pushed yet is still in history after a later
  commit removes it. Say so, and leave rewriting history to the user. If it was
  pushed, tell them to revoke it.
- If the scan can't run, the commit is blocked. Tell the user instead of looking
  for another way.
