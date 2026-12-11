#!/bin/bash
export LC_NUMERIC=C
# Claude Code status line: model | ctx% | dir | git | cost | time | rate limits
i=$(cat)
j() { jq -r "$1 // empty" <<<"$i"; }
model=$(j .model.display_name)
eff=$(jq -r '(.effort.level? // .effort? // empty) | strings' <<<"$i"); eff=${eff:-$CLAUDE_EFFORT}; [ -n "$eff" ] && model="$model ($eff)"
ctx=$(j .context_window.used_percentage); ctx=${ctx%%.*}
used=$(jq -r '.context_window.current_usage // {} | (.input_tokens//0)+(.cache_creation_input_tokens//0)+(.cache_read_input_tokens//0)' <<<"$i")
size=$(j .context_window.context_window_size)
tok=" $((${used:-0}/1000))k/$((${size:-0}/1000))k"
dir=$(j .workspace.current_dir); dir=${dir/#$HOME/\~}
cost=$(j .cost.total_cost_usd)
ms=$(j .cost.total_duration_ms)
# "label pct% ↻Xh Ym" or nothing when Claude Code omits that window
lim() {
  local pct=$(j ".rate_limits.$1.used_percentage") at=$(j ".rate_limits.$1.resets_at")
  [ -n "$pct" ] || return
  local s=$(( ${at:-0} - $(date +%s) )) r=""
  [ "$s" -gt 0 ] && r=$(printf ' ↻%dh%02dm' $((s/3600)) $((s%3600/60)))
  [ "$s" -ge 86400 ] && r=$(printf ' ↻%dd%dh' $((s/86400)) $((s%86400/3600)))
  printf ' | %s %s%%%s' "$2" "${pct%%.*}" "$r"
}
git=$(git -C "$(j .workspace.current_dir)" symbolic-ref --short HEAD 2>/dev/null)
if [ -n "$git" ]; then
  [ -n "$(git -C "$(j .workspace.current_dir)" status --porcelain 2>/dev/null)" ] && git="$git*"
  git=" | $git"
fi
R=$'\e[0m' C=$'\e[36m' B=$'\e[34m' M=$'\e[35m' Y=$'\e[33m' D=$'\e[2m'
c=${ctx:-0}; K=$'\e[32m'; [ "$c" -ge 50 ] && K=$Y; [ "$c" -ge 80 ] && K=$'\e[31m'
printf "${C}%s${R} | ${K}ctx %s%%%s${R} | ${B}%s${R}${M}%s${R} | ${Y}\$%.2f${R} | ${D}%dm%s%s${R}\n" "$model" "$c" "$tok" "$dir" "$git" "${cost:-0}" $(( ${ms:-0} / 60000 )) "$(lim five_hour 5h)" "$(lim seven_day wk)"
