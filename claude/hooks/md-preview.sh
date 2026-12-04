#!/usr/bin/env bash
# Live-reloading browser preview for edited Markdown files (gh-markdown-preview).
# PostToolUse (Edit|Write): md-preview.sh [folder ...]
#   Starts one preview server per file, the first time it is edited. With folder
#   arguments (relative to the project root), only files under them are previewed.
#   Drafts kept under a folder named "preview" that mirrors the project layout
#   (.../preview/<folder>/<file>.md) share a tab with the real file: when the real
#   file is previewed, the draft's tab switches to it.
# SessionEnd: md-preview.sh stop
#   Shuts down every preview server this hook started and closes their tabs.
#
# In Rex (REX_BLOCK set), each preview opens as a background tab in the session's
# terminal-browser (tb-open.sh), which gets a Rex tab of its own the first time.
# Elsewhere, every preview opens as a tab in one Safari window the hook creates, so
# new tabs never land in a named tab group by accident.
set -u

previewer="$HOME/.local/share/gh/extensions/gh-markdown-preview/gh-markdown-preview"
# tb-open.sh and tb-close.sh open and close preview tabs in the session's terminal-browser
utils="$HOME/.config/scripts/utils"
rex_session=$("$utils/rex-session.sh")
state="${TMPDIR:-/tmp}/claude-md-preview"
mkdir -p "$state"

# Closes every Safari tab whose URL starts with one of the given URLs
close_tabs() {
  osascript - "$@" > /dev/null 2>&1 <<'EOF'
on run urls
  if application "Safari" is not running then return
  tell application "Safari"
    set wids to id of every window
    repeat with wid in wids
      try
        set ts to tabs of window id wid
        repeat with i from (count of ts) to 1 by -1
          repeat with u in urls
            if URL of item i of ts starts with u then
              close item i of ts
              exit repeat
            end if
          end repeat
        end repeat
      end try
    end repeat
  end tell
end run
EOF
}

# Prints the browser key and tab id of the terminal-browser tab showing a URL that
# starts with $1
tab_showing() {
  terminal-browser ls --all --json 2>/dev/null |
    jq -r --arg url "$1" 'first(.browsers[] | .key as $key | .tabs[]
      | select(.url | startswith($url)) | "\($key) \(.id)") // empty'
}

if [ "${1:-}" = "stop" ]; then
  urls=()
  for pidfile in "$state"/*.pid; do
    [ -e "$pidfile" ] || continue
    base="${pidfile%.pid}"
    session=""
    [ -f "$base.rex" ] && read -r session _ < "$base.rex"
    # A preview in another Rex session belongs to that session's own stop
    if [ -n "$session" ] && [ -n "${REX_BLOCK:-}" ] && [ "$session" != "$rex_session" ]; then
      continue
    fi
    kill "$(cat "$pidfile")" 2>/dev/null
    if [ -n "$session" ]; then
      tab=""
      [ -f "$base.port" ] && tab=$(tab_showing "http://localhost:$(cat "$base.port")/")
      # shellcheck disable=SC2086 # tab holds the key and the tab id
      [ -n "$tab" ] && "$utils/tb-close.sh" $tab
    elif [ -f "$base.port" ]; then
      urls+=("http://localhost:$(cat "$base.port")/")
    fi
    rm -f "$pidfile" "$base.port" "$base.key" "$base.rex" "$base.file"
  done
  [ "${#urls[@]}" -gt 0 ] && close_tabs "${urls[@]}"
  rm -f "$state/window"
  exit 0
fi

file=$(jq -r '.tool_response.filePath // .tool_input.file_path // empty')
case "$file" in
  *.md) ;;
  *) exit 0 ;;
esac
# Agent instruction files get edited often and don't need a preview tab
case "$(basename "$file")" in
  CLAUDE.md|AGENTS.md|SKILL.md) exit 0 ;;
esac
# Same for anything in a .claude folder: memory, skills, agents, commands
case "$file" in
  */.claude/*) exit 0 ;;
esac
# No preview for the dotfiles repo: its files, files reached through a symlink into
# it, and drafts made by a session working there
dotfiles="$HOME/Documents/dotfiles"
case "${CLAUDE_PROJECT_DIR:-}" in "$dotfiles" | "$dotfiles"/*) exit 0 ;; esac
case "$(cd "$(dirname "$file")" 2>/dev/null && pwd -P)/" in "$dotfiles"/*) exit 0 ;; esac

# The file's path relative to the project, which a draft and its real file share
case "$file" in
  */preview/*) key="${file##*/preview/}" ;;
  "${CLAUDE_PROJECT_DIR:-}"/*) key="${file#"$CLAUDE_PROJECT_DIR"/}" ;;
  *) key="$file" ;;
esac

# Keep only files under the folders passed as arguments, if any were given
if [ "$#" -gt 0 ]; then
  wanted=no
  for folder in "$@"; do
    case "$key" in
      "$folder"/*) wanted=yes ;;
    esac
  done
  [ "$wanted" = yes ] || exit 0
fi

# Already previewing this file? Live reload shows the new edit, so don't open another tab.
base="$state/$(printf '%s' "$file" | shasum | cut -c1-16)"
if [ -f "$base.pid" ] && kill -0 "$(cat "$base.pid")" 2>/dev/null; then
  exit 0
fi

# A preview of another copy of the same file (its draft, say) hands over its tab.
# Its server keeps running until the new one is up, so the two never share a port.
old_url=""
old_base=""
for keyfile in "$state"/*.key; do
  [ -e "$keyfile" ] && [ "$keyfile" != "$base.key" ] || continue
  [ "$(cat "$keyfile")" = "$key" ] || continue
  old_base="${keyfile%.key}"
  [ -f "$old_base.port" ] && old_url="http://localhost:$(cat "$old_base.port")/"
done

# In Rex, a preview in this session whose file was renamed or deleted hands over its tab too
if [ -z "$old_base" ] && [ -n "$rex_session" ]; then
  for filefile in "$state"/*.file; do
    [ -e "$filefile" ] || continue
    candidate="${filefile%.file}"
    [ -e "$(cat "$filefile")" ] && continue
    session=""
    [ -f "$candidate.rex" ] && read -r session _ < "$candidate.rex"
    [ "$session" = "$rex_session" ] || continue
    old_base="$candidate"
    [ -f "$old_base.port" ] && old_url="http://localhost:$(cat "$old_base.port")/"
    break
  done
fi

# Pick the first free port from 3333, the previewer's default
port=3333
while lsof -nP -iTCP:"$port" -sTCP:LISTEN > /dev/null 2>&1; do
  port=$((port + 1))
done

# Detach into its own session (setsid via perl, since macOS has no setsid command)
# so the server outlives the hook process.
perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV' "$previewer" --disable-auto-open -p "$port" "$file" > /dev/null 2>&1 < /dev/null &
echo $! > "$base.pid"
echo "$port" > "$base.port"
printf '%s' "$key" > "$base.key"
printf '%s' "$file" > "$base.file"

# Wait up to 3 seconds for the server before pointing a tab at it
url="http://localhost:$port/"
for _ in $(seq 30); do
  curl -s -o /dev/null "$url" && break
  sleep 0.1
done

if [ -n "$rex_session" ]; then
  old_tab=""
  [ -f "$old_base.rex" ] && [ -n "$old_url" ] && old_tab=$(tab_showing "$old_url")
  "$utils/tb-open.sh" "$rex_session" "$url" > /dev/null && echo "$rex_session" > "$base.rex"
  # The old copy's tab gives way to this one. Closing it after opening this one
  # keeps the browser from running out of tabs and closing its Rex tab.
  # shellcheck disable=SC2086 # old_tab holds the key and the tab id
  [ -n "$old_tab" ] && "$utils/tb-close.sh" $old_tab
  if [ -n "$old_base" ]; then
    kill "$(cat "$old_base.pid" 2>/dev/null)" 2>/dev/null
    rm -f "$old_base.pid" "$old_base.port" "$old_base.key" "$old_base.rex" "$old_base.file"
  fi
  exit 0
fi

# Reuse the old copy's tab if there is one, else add a tab to the preview window,
# else create that window. Prints the preview window's id.
osascript - "$url" "$old_url" "$(cat "$state/window" 2>/dev/null)" > "$state/window.new" 2> /dev/null <<'EOF'
on run {newURL, oldURL, windowID}
  tell application "Safari"
    if oldURL is not "" then
      set wids to id of every window
      repeat with wid in wids
        try
          repeat with t in (tabs of window id wid)
            if URL of t starts with oldURL then
              set URL of t to newURL
              return windowID
            end if
          end repeat
        end try
      end repeat
    end if
    try
      set w to window id (windowID as integer)
      if not (visible of w) then error "preview window was closed"
      tell w to set current tab to (make new tab with properties {URL:newURL})
      return id of w
    on error
      make new document with properties {URL:newURL}
      return id of front window
    end try
  end tell
end run
EOF
mv "$state/window.new" "$state/window"

if [ -n "$old_base" ]; then
  kill "$(cat "$old_base.pid" 2>/dev/null)" 2>/dev/null
  rm -f "$old_base.pid" "$old_base.port" "$old_base.key" "$old_base.file"
fi
