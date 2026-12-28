#!/bin/bash
# List Claude Code session transcripts in Rex's command palette and delete the
# ones you tick.
#
# Sessions live as one JSONL transcript per conversation under
# ~/.claude/projects/<slugified-cwd>/<session-uuid>.jsonl. There is no built-in
# command to remove them, so this lists them the way `claude --resume` does and
# deletes whatever you pick.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/../../../../scripts/utils/helpers.sh"

PROJECTS_DIR="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}"
CURRENT_ID="${CLAUDE_CODE_SESSION_ID:-}"
DRY_RUN=0
SHOW_ALL=0

# Claude records the session title, message count and git branch as it goes, so
# the newest values sit at the end of the transcript. Reading the last 50 lines
# is enough and avoids scanning files that run to several megabytes.
session_meta() {
    tail -n 50 "$1" 2>/dev/null | jq -rs '
        def clean: if . == null then "" else tostring | gsub("[\n\t]"; " ") end;
        ([.[] | .aiTitle // empty] | last | clean),
        (([.[] | .gitBranch // empty] | last | clean) | if . == "" then "-" else . end)
    ' 2>/dev/null || printf '\n-\n'
}

# Sessions too short to have earned a title fall back to their opening prompt.
first_prompt() {
    head -n 300 "$1" 2>/dev/null | jq -rs '
        def text: if type == "string" then .
                  else [.[]? | select(.type == "text") | .text] | join(" ") end;
        [ .[]
          | select(.type == "user" and (.isMeta // false) == false)
          | select((.message.content | text | ltrimstr(" ")) | startswith("<") | not)
        ] | (.[0].message.content | text) // ""
    ' 2>/dev/null || printf ''
}

# The working directory is read from the JSON rather than decoded from the
# directory name, because the slug replaces "/" with "-" and that is ambiguous
# for paths that already contain hyphens.
session_cwd() {
    head -n 300 "$1" 2>/dev/null | jq -rs '[.[] | .cwd // empty] | first // "?"' 2>/dev/null || printf '?'
}

# `claude -p` runs (scripts, tests, other tools) are recorded with the
# "sdk-cli" entrypoint. They are hidden unless --all is passed.
is_headless() {
    grep -q '"entrypoint":"sdk-cli"' < <(head -n 20 "$1" 2>/dev/null)
}

# The list items rex.ui.pick takes, as a JSON array: grouped by project, newest
# first, with the transcript path as the id. Only transcripts sitting directly in
# a project folder are sessions: subagent transcripts live deeper, under
# <session-uuid>/subagents/, and belong to their parent session.
build_items() {
    find "$PROJECTS_DIR" -mindepth 2 -maxdepth 2 -type f -name '*.jsonl' -print0 |
        while IFS= read -r -d '' file; do
            local id title branch proj
            id="$(basename "$file" .jsonl)"
            [ "$id" = "$CURRENT_ID" ] && continue
            [ "$SHOW_ALL" -eq 0 ] && is_headless "$file" && continue
            { read -r title; read -r branch; } < <(session_meta "$file")
            [ -n "$title" ] || title="$(first_prompt "$file")"
            [ -n "$title" ] || title="(untitled)"
            title="$(printf '%s' "$title" | tr '\n\t' '  ' | cut -c1-120)"
            proj="$(basename "$(session_cwd "$file")")"
            printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
                "$proj" "$(stat -f '%m' "$file")" "$(stat -f '%Sm' -t '%b %e' "$file")" \
                "$branch" "$title" "$file"
        done | sort -t$'\t' -k1,1 -k2,2nr |
        jq -Rn '[inputs | split("\t") | {
            id: .[5], title: .[4], subtitle: "\(.[0]) · \(.[3])", detail: .[2], icon: "code"
        }]'
}

pick() {
    "$SCRIPT_DIR/../../../../scripts/utils/rex-pick.sh" "$1"
}

# A session can also have a <session-uuid>/ folder beside its transcript
# (subagent transcripts, saved tool output). It goes with the transcript.
remove_sessions() {
    local file targets=()
    for file in "$@"; do
        targets+=("$file")
        [ -d "${file%.jsonl}" ] && targets+=("${file%.jsonl}")
    done
    if command -v trash >/dev/null 2>&1; then
        trash "${targets[@]}"
        success "Moved $# session(s) to Trash"
    else
        rm -rf -- "${targets[@]}"
        success "Deleted $# session(s)"
    fi
}

main() {
    local items count noun prompt picked_ids answer line arg
    local picked=()

    for arg in "$@"; do
        case "$arg" in
            -n | --dry-run) DRY_RUN=1 ;;
            -a | --all) SHOW_ALL=1 ;;
        esac
    done

    if [ ! -d "$PROJECTS_DIR" ]; then
        error "No sessions directory at $PROJECTS_DIR"
        exit 1
    fi

    items="$(build_items)"
    if [ "$items" = "[]" ]; then
        warning "No sessions found under $PROJECTS_DIR"
        exit 0
    fi

    prompt="$(jq -c '{
        title: "Delete Claude sessions", placeholder: "Filter sessions",
        multiple: true, confirm: "Delete ticked", items: .
    }' <<<"$items")"
    # rex-pick.sh exits 1 when closed without an answer, which is no error here
    picked_ids="$(pick "$prompt")" || exit $(($? - 1))
    while IFS= read -r line; do
        [ -z "$line" ] || picked+=("$line")
    done <<<"$picked_ids"

    count="${#picked[@]}"
    if [ "$count" -eq 0 ]; then
        info "Nothing ticked"
        exit 0
    fi
    noun="sessions"
    [ "$count" -gt 1 ] || noun="session"

    info "Ticked $count $noun:"
    jq -r '.[] | select(.id | IN($ARGS.positional[])) | "    \(.title)  (\(.subtitle))"' \
        --args "${picked[@]}" <<<"$items"

    if [ "$DRY_RUN" -eq 1 ]; then
        info "Dry run - nothing removed"
        exit 0
    fi

    # "Keep" comes first, so pressing Enter again deletes nothing
    prompt="$(jq -nc --arg what "$count $noun" '{
        title: "Delete \($what)?",
        items: [{id: "keep", title: "Keep"}, {id: "delete", title: "Delete \($what)"}]
    }')"
    answer="$(pick "$prompt")" || [ $? -eq 1 ] || exit 1
    if [ "$answer" = "delete" ]; then
        remove_sessions "${picked[@]}"
    else
        info "Nothing deleted"
    fi
}

main "$@"
