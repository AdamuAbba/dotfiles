#!/bin/bash
# Carries the Rex app's settings (the Settings window: font, theme, cursor, tabs,
# panes) between Macs. Rex keeps them only in its macOS preferences, so this
# copies the shared Workspace.* keys to rex/settings.plist in the dotfiles and back.
#   rex-settings.sh export   save this Mac's settings into the dotfiles
#   rex-settings.sh import   apply the saved settings (quit Rex first)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/helpers.sh"

domain="${REX_DEFAULTS_DOMAIN:-com.superlogical.rex}"
file="${REX_SETTINGS_FILE:-$HOME/Documents/dotfiles/rex/settings.plist}"
# Per-Mac state that lives next to the settings but shouldn't travel
skip="Workspace.lastFocusedSession Workspace.programActivitySeen"

# Copies the Workspace.* keys, minus $skip, from plist $1 into plist $2. With a
# third argument, $2 keeps its other keys (a merge); without, it holds only those.
copy_keys() {
  /usr/bin/python3 -I - "$1" "$2" "$skip" "${3:-}" <<'EOF'
import plistlib, sys
src, dst, skip, merge = sys.argv[1], sys.argv[2], sys.argv[3].split(), sys.argv[4]
with open(src, "rb") as f:
    keys = {k: v for k, v in plistlib.load(f).items() if k.startswith("Workspace.") and k not in skip}
out = {}
if merge:
    with open(dst, "rb") as f:
        out = plistlib.load(f)
out.update(keys)
with open(dst, "wb") as f:
    plistlib.dump(out, f, sort_keys=True)
print(len(keys))
EOF
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

case "${1:-}" in
  export)
    defaults export "$domain" "$tmp/current.plist" || { error "Couldn't read $domain"; exit 1; }
    count=$(copy_keys "$tmp/current.plist" "$file") || exit 1
    success "Saved $count settings to $file"
    ;;
  import)
    [ -f "$file" ] || { error "No saved settings at $file"; exit 1; }
    # Rex ignores preferences changed while it runs and later saves over them
    if [ "$domain" = "com.superlogical.rex" ] && pgrep -qf 'Rex\.app/Contents/MacOS/Rex$'; then
      error "Quit Rex first (the server and your sessions keep running), then run this again."
      exit 1
    fi
    defaults export "$domain" "$tmp/current.plist" 2>/dev/null ||
      plutil -create xml1 "$tmp/current.plist"
    count=$(copy_keys "$file" "$tmp/current.plist" merge) || exit 1
    defaults import "$domain" "$tmp/current.plist" || { error "Couldn't write $domain"; exit 1; }
    success "Applied $count settings; open Rex to see them"
    ;;
  *)
    echo "usage: rex-settings.sh export|import" >&2
    exit 1
    ;;
esac
