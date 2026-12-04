#!/usr/bin/env bash
# Warns when a Markdown walkthrough and the Cargo project next to it drift apart.
# PostToolUse (Edit|Write): after a .md or .rs edit, every ```rust block in a Markdown
# file must appear, line for line, in one of the .rs files of a Cargo project in the
# same folder. Comment-only and blank lines are ignored on both sides, so the app can
# carry extra comments. So are `use`/`mod` lines and a leading `pub`, so the app can split
# the Markdown's single listing into modules. Silent when everything matches; on drift,
# it warns the user and asks Claude to propose a fix.
set -u

file=$(jq -r '.tool_response.filePath // .tool_input.file_path // empty')
case "$file" in
  *.md | *.rs) ;;
  *) exit 0 ;;
esac

python3 - "$file" <<'EOF'
import json, pathlib, re, sys

edited = pathlib.Path(sys.argv[1])

def code_lines(text):
    """Lines that carry code, minus what a module split changes (imports, mod, pub)."""
    kept = []
    for line in text.split("\n"):
        bare = line.strip()
        if not bare or bare.startswith(("//", "use ", "mod ")):
            continue
        kept.append(re.sub(r"^(\s*)pub ", r"\1", line.rstrip()))
    return kept

def contains(haystack, needle):
    n = len(needle)
    return any(haystack[i:i + n] == needle for i in range(len(haystack) - n + 1))

# Find the folder that holds both the Markdown file and its Cargo project
if edited.suffix == ".md":
    folder = edited.parent
else:
    crate = next((p for p in edited.parents if (p / "Cargo.toml").exists()), None)
    if crate is None:
        sys.exit(0)
    folder = crate.parent

crates = [d for d in folder.iterdir() if (d / "Cargo.toml").exists()]
docs = [edited] if edited.suffix == ".md" else sorted(folder.glob("*.md"))
if not crates:
    sys.exit(0)

sources = {}
for crate in crates:
    for rs in sorted((crate / "src").rglob("*.rs")):
        sources[rs] = code_lines(rs.read_text())

problems = []
for doc in docs:
    blocks = re.findall(r"```rust\n(.*?)```", doc.read_text(), re.S)
    for number, block in enumerate(blocks, 1):
        lines = code_lines(block)
        if lines and not any(contains(src, lines) for src in sources.values()):
            problems.append(f"{doc.name}: rust block {number} (starts '{lines[0].strip()[:50]}') "
                            f"doesn't match any of: {', '.join(str(p.relative_to(folder)) for p in sources)}")

if problems:
    message = "Code drift between Markdown and the Cargo project next to it:\n" + "\n".join("- " + p for p in problems)
    fix = ("Fix this drift now: work out which side is right (usually the file you just edited), "
           "draft the matching change to the other side, build and run the app if its code changes, "
           "and show the diff for approval before applying it.")
    print(json.dumps({
        "systemMessage": message + "\nClaude will propose a fix.",
        "hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": message + "\n" + fix},
    }))
EOF
