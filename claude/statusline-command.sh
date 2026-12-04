#!/bin/bash
input=$(cat)

MODEL=$(echo "$input" | jq -r '.model.display_name')
DIR=$(echo "$input" | jq -r '.workspace.current_dir')
PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)

CYAN='\033[36m'; GREEN='\033[32m'; YELLOW='\033[33m'; RED='\033[31m'; RESET='\033[0m'

if [ "$PCT" -ge 90 ]; then PCT_COLOR="$RED"
elif [ "$PCT" -ge 70 ]; then PCT_COLOR="$YELLOW"
else PCT_COLOR="$GREEN"; fi

BRANCH=""
git --no-optional-locks rev-parse --git-dir > /dev/null 2>&1 && BRANCH=" ($(git --no-optional-locks branch --show-current 2>/dev/null))"
MERGED=$(bash "$HOME/.config/scripts/utils/branch-merged.sh" 2>/dev/null)
[ -n "$MERGED" ] && BRANCH="${BRANCH} ${GREEN}[${MERGED}]${RESET}"

LINE="${CYAN}[$MODEL]${RESET} ${DIR##*/}${BRANCH} | ctx ${PCT_COLOR}${PCT}%${RESET}"

CAVEMAN_SCRIPT="$HOME/.claude/plugins/marketplaces/caveman/src/hooks/caveman-statusline.sh"
if [ -f "$CAVEMAN_SCRIPT" ]; then
  BADGE=$(bash "$CAVEMAN_SCRIPT" 2>/dev/null)
  [ -n "$BADGE" ] && LINE="${LINE} | ${BADGE}"
fi

echo -e "$LINE"
