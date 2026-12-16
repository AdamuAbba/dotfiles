#!/bin/bash
# Browse Claude Code session transcripts in fzf and delete the ones you select.
#
# Sessions live as one JSONL transcript per conversation under
# ~/.claude/projects/<slugified-cwd>/<session-uuid>.jsonl. There is no built-in
# command to remove them, so this lists them the way `claude --resume` does and
# deletes whatever you pick.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/../utils/helpers.sh"

DRACULA_GREEN="#404F3C"
DRACULA_WHITE="#ffffff"

PROJECTS_DIR="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}"
CURRENT_ID="${CLAUDE_CODE_SESSION_ID:-}"
DRY_RUN=0
SHOW_ALL=0
IN_POPUP=0

# A popup started by Rex gets the login shell's environment, not zsh's, so
# point fzf at the shared options file the way tmux/scripts/session-picker.sh does.
export FZF_DEFAULT_OPTS_FILE="${FZF_DEFAULT_OPTS_FILE:-$HOME/.config/fzf/fzfrc}"

# Terminal width, read from the controlling tty so it stays correct even when
# the script's own stdout is captured in a command substitution. Falls back to a
# conservative 100 columns when there is no tty (piped, cron, CI).
term_width() {
    local w=""
    w="$( { stty size </dev/tty; } 2>/dev/null | cut -d' ' -f2 )" || w=""
    [ -n "$w" ] || w="$(tput cols 2>/dev/null)" || w=""
    case "$w" in
        '' | *[!0-9]*) w=100 ;;
    esac
    printf '%s' "$w"
}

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

# One row per session, newest first: display columns followed by the transcript
# path as a hidden trailing field for fzf to hand back. Only transcripts sitting
# directly in a project folder are sessions: subagent transcripts live deeper,
# under <session-uuid>/subagents/, and belong to their parent session.
build_index() {
    find "$PROJECTS_DIR" -mindepth 2 -maxdepth 2 -type f -name '*.jsonl' -print0 |
        while IFS= read -r -d '' file; do
            local id mtime title branch proj
            id="$(basename "$file" .jsonl)"
            [ "$id" = "$CURRENT_ID" ] && continue
            [ "$SHOW_ALL" -eq 0 ] && is_headless "$file" && continue
            { read -r title; read -r branch; } < <(session_meta "$file")
            [ -n "$title" ] || title="$(first_prompt "$file")"
            [ -n "$title" ] || title="(untitled)"
            title="$(printf '%s' "$title" | tr '\n\t' '  ' | cut -c1-"$TITLE_WIDTH")"
            proj="$(basename "$(session_cwd "$file")")"
            mtime="$(stat -f '%m' "$file")"
            printf '%s\t%s\t%-20s %-22s %s\t%s\n' \
                "$proj" \
                "$mtime" \
                "$(printf '%s' "$proj" | cut -c1-20)" \
                "$(printf '%s' "$branch" | cut -c1-22)" \
                "$title" \
                "$file"
        done | sort -t$'\t' -k1,1 -k2,2nr | cut -f3-
}

# Styled like the branch picker in scripts/git/delete-branch.sh. Marked rows get
# a red background so it is clear what enter will delete.
select_sessions() {
    printf '%s\n' "$1" |
        fzf --multi \
            --delimiter=$'\t' --with-nth=1 \
            --height=100% \
            --margin=1,2 \
            --info=hidden \
            --padding=0,0,0,1.5% \
            --border=rounded \
            --border-label=" Delete Claude sessions " \
            --border-label-pos=3 \
            --list-border=none \
            --input-border \
            --prompt=' ' \
            --pointer='>' \
            --gutter=' ' \
            --marker='*' \
            --footer='tab: mark  ctrl-a: all  ctrl-d: none  enter: delete' \
            --footer-border=none \
            --bind='ctrl-a:select-all,ctrl-d:deselect-all' \
            --color=label:bold:"$DRACULA_WHITE" \
            --color=border:bold:"$DRACULA_WHITE" \
            --color=input-border:"$DRACULA_WHITE",input-label:"$DRACULA_WHITE" \
            --color=bg+:"$DRACULA_GREEN",fg+:"$DRACULA_WHITE" \
            --color="selected-bg:#5c2b2b,selected-fg:$DRACULA_WHITE,marker:#ff5555" |
        cut -f2
}

# Inside Rex, run the picker in a floating pane over the current tab, the way
# delete-branch.sh uses a tmux popup. The pane runs this script again with
# --in-popup and closes when it exits. Rex's CLI has no float option, so this
# goes through its Lua API, like the ctrl+g>f scratch shell in rex/keys.lua.
open_rex_popup() {
    local args
    args="$(jq -cn --arg script "$SCRIPT_DIR/$(basename "$0")" --arg cwd "$PWD" \
        '{command: (["/bin/bash", $script, "--in-popup"] + $ARGS.positional), cwd: $cwd}' --args "$@")"
    rex "do" -e '
        local _, err = rex.session.new_layer({
            layout = rex.layout.block({
                flavor = "com.superlogical.terminal.shell",
                options = { command = rex.args.command, cwd = rex.args.cwd },
            }),
            bounds = { 0.15, 0.15, 0.7, 0.7 },
            focus = true,
        })
        if err ~= nil then error(err, 0) end
    ' --args "$args" >/dev/null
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
    local tool index line reply arg
    local picked=()

    # Fixed columns consume 44 chars (project + branch); fzf's pointer and
    # multi-select gutter take a few more. Reserve 50, rest goes to the title.
    TITLE_WIDTH=$(($(term_width) - 50))
    [ "$TITLE_WIDTH" -ge 24 ] || TITLE_WIDTH=24

    for arg in "$@"; do
        case "$arg" in
            -n | --dry-run) DRY_RUN=1 ;;
            -a | --all) SHOW_ALL=1 ;;
            --in-popup) IN_POPUP=1 ;;
        esac
    done

    if [ "$IN_POPUP" -eq 0 ] && [ -n "${REX_BLOCK:-}" ] && command -v rex >/dev/null 2>&1; then
        open_rex_popup "$@"
        exit 0
    fi

    for tool in fzf jq; do
        command -v "$tool" >/dev/null 2>&1 || {
            error "'$tool' is required but not installed"
            exit 1
        }
    done

    if [ ! -d "$PROJECTS_DIR" ]; then
        error "No sessions directory at $PROJECTS_DIR"
        exit 1
    fi

    index="$(build_index)"
    if [ -z "$index" ]; then
        warning "No sessions found under $PROJECTS_DIR"
        exit 0
    fi

    while IFS= read -r line; do
        picked+=("$line")
    done < <(select_sessions "$index")

    if [ "${#picked[@]}" -eq 0 ]; then
        info "Nothing selected"
        exit 0
    fi

    info "About to delete ${#picked[@]} session(s):"
    printf '    %s\n' "${picked[@]}"

    if [ "$DRY_RUN" -eq 1 ]; then
        info "Dry run - nothing removed"
        exit 0
    fi

    read -r -p "Delete these? [y/N] " reply
    case "$reply" in
        [yY]) remove_sessions "${picked[@]}" ;;
        *) info "Aborted" ;;
    esac

    # Leave the result on screen for a moment before the popup closes.
    [ "$IN_POPUP" -eq 0 ] || sleep 1.5
}

main "$@"
