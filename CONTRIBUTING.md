# Contributing

This repo is just for me. These are my personal dotfiles, and this file is here
so I don't forget how I want my own commits to look. I don't accept pull
requests from anybody, and I'm not going to start.

If you open one anyway, I'll assume it's an attempt to steal my sweet innocence
and my virginity, and I'll close it as fast as a teenager closes a laptop when
their mum walks in. Alright alright, that's enough, let's get back to the rules.

## Commit messages

Every commit follows the seven rules from Chris Beams'
[How to Write a Git Commit Message](https://cbea.ms/git-commit/#seven-rules):

1. Separate the subject from the body with a blank line.
2. Keep the subject to 50 characters.
3. Capitalize the subject.
4. Don't end the subject with a period.
5. Write the subject in the imperative mood: "Add eza config", not "Added eza
   config". A good subject finishes the sentence "If applied, this commit will
   ...".
6. Wrap the body at 72 characters.
7. Use the body to explain what changed and why. The diff already shows how.

Every commit is also signed off with `git commit -s`, which adds a
`Signed-off-by:` line.

The older history uses prefixes like `chore: add ...`. A lowercase prefix breaks
rule 3, so new commits start with the capitalized verb instead.

```text
Capitalize the subject and keep it short

Say what the commit changes and why, wrapped at 72 characters. Leave
the how to the diff.
```
