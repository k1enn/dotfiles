#!/bin/sh
# dwl status bar feed. One line per tick -> dwl reads stdin into stext.
# Items: [drawer: tray icons | battery | network | volume | power-profile | refresh | ime] toggle | caffeine | date-time
# The drawer is collapsed by default; hovering the toggle expands it to the left.
# Each component prints nothing if its source/tool is absent, so the bar
# degrades gracefully on machines missing a given tool.
#
# Clickable blocks: each block is prefixed with a signal byte (\001..\007).
# dwl's buttonpress maps a click on the status area back to that byte and runs
# `dwl-status.sh click <signal> <button>` (button: 1=left, 3=right). See the
# `click` dispatch below for what each block does.
# ponytail: pure shell + sysfs; externals are pamixer/nmcli/asusctl/wlr-randr,
# each guarded by command -v so a missing one just drops its block.
# Icons are Nerd Font glyphs (deps: a Nerd Font as the dwl bar font).

PIDFILE="$HOME/.cache/dwl-status.pid"
PROFILE_CACHE="$HOME/.cache/dwl-profile"
DRAWER="$HOME/.cache/dwl-drawer"  # "open" while the bar drawer is expanded, empty = collapsed
TRAY="$HOME/.cache/dwl-tray/items"  # "service path" per tray item, written by dwl-tray

# --- icons (Nerd Font: md range only; fa glyphs are absent post-NFv3 remap) ---
I_BAT_CHG="󰂄"; I_BAT_FULL="󰁹"; I_BAT_75="󰂀"
I_BAT_50="󰁾";  I_BAT_25="󰁻";  I_BAT_EMP="󰂎"
I_ETH="󰈀";  I_WIFI="󰤨";     I_NONET="󰤭"
I_VOL="󰕾"; I_VOL_MUTE="󰝟"
I_DRW_SHUT="󰅁"; I_DRW_OPEN="󰅂"
I_PROF="󰓅"; I_HZ="󰍹"
I_CLK="󰥔"; I_IME="󰌌"; I_CAF="󰅶"

# emit the signal byte for a block (octal -> raw control byte)
sigbyte() { printf "\\$(printf '%03o' "$1")"; }

# Battery icons in %
bat() {
	for b in /sys/class/power_supply/BAT*; do
		[ -r "$b/capacity" ] || continue
		cap=$(cat "$b/capacity")
		st=$(cat "$b/status" 2>/dev/null)
		if [ "$st" = Charging ]; then g=$I_BAT_CHG
		elif [ "$cap" -ge 90 ]; then g=$I_BAT_FULL
		elif [ "$cap" -ge 65 ]; then g=$I_BAT_75
		elif [ "$cap" -ge 40 ]; then g=$I_BAT_50
		elif [ "$cap" -ge 15 ]; then g=$I_BAT_25
		else g=$I_BAT_EMP; fi
		printf '%s %d%%' "$g" "$cap"
		return
	done
}

net() {
	# ethernet link from sysfs (nmcli cost 70ms); iwd owns wlan0 standalone
	for e in /sys/class/net/e*/operstate; do
		[ "$(cat "$e" 2>/dev/null)" = up ] && { printf '%s' "$I_ETH"; return; }
	done
	ssid=$(iw dev wlan0 link 2>/dev/null | sed -n 's/^[[:space:]]*SSID: //p')
	if [ -n "$ssid" ]; then printf '%s %s' "$I_WIFI" "$ssid"; else printf '%s' "$I_NONET"; fi
}

vol() {
	command -v pamixer >/dev/null 2>&1 || return
	v=$(pamixer --get-volume-human 2>/dev/null)  # "muted" or "NN%"
	if [ "$v" = muted ]; then printf '%s' "$I_VOL_MUTE"; else printf '%s %s' "$I_VOL" "$v"; fi
}

# ponytail: asusctl's "get current profile" output varies by version; grep the
# name out of `profile -p`, fall back to the last value we set (cache file).
pp_current() {
	c=$(asusctl profile get 2>/dev/null | grep -oE 'Quiet|Balanced|Performance' | head -1)
	[ -n "$c" ] && { printf '%s' "$c"; return; }
	cat "$PROFILE_CACHE" 2>/dev/null || printf 'Balanced'
}

I_PROF_Q="󰌪"; I_PROF_B="󰖡"; I_PROF_P="󰓅"
pp() {
      command -v asusctl >/dev/null 2>&1 || return
      case $(pp_current) in
              Quiet)       printf '%s Q' "$I_PROF_Q" ;;
              Balanced)    printf '%s B' "$I_PROF_B" ;;
              Performance) printf '%s P' "$I_PROF_P" ;;
      esac
}

# wlr-randr helpers (dwl is a wlroots compositor; xrandr would only see Xwayland)
wlr_out() { wlr-randr 2>/dev/null | awk 'NR==1{print $1; exit}'; }
wlr_res() { wlr-randr 2>/dev/null | awk '/current/{print $1; exit}'; }
wlr_hz()  { wlr-randr 2>/dev/null | awk '/current/{for(i=1;i<=NF;i++) if($i=="Hz"){print int($(i-1)); exit}}'; }

refresh() {
	command -v wlr-randr >/dev/null 2>&1 || return
	hz=$(wlr_hz)
	[ -n "$hz" ] && printf '%s %sHz' "$I_HZ" "$hz"
}

# fcitx5-remote state: 2 = active IM (e.g. Vietnamese), else plain keyboard
ime() {
	command -v fcitx5-remote >/dev/null 2>&1 || return
	if [ "$(fcitx5-remote 2>/dev/null)" = 2 ]; then printf '%s VI' "$I_IME"; else printf '%s EN' "$I_IME"; fi
}

# Caffeine: shown only while auto lock (swayidle) is off
caf() {
	pgrep -x swayidle >/dev/null || printf '%s' "$I_CAF"
}

# Toggle auto lock. Single owner of the swayidle cmd (autostart calls this too).
idle_toggle() {
	pkill -x swayidle && return
	# Idle: lock at 5min, screen off 30s later, lock before sleep (deps: swayidle, hyprlock, wlopm)
	swayidle -w \
		timeout 300 dwl-lock.sh \
		timeout 330 'wlopm --off "*"' resume 'wlopm --on "*"' \
		before-sleep 'dwl-lock.sh --no-fade-in' >/dev/null 2>&1 &
}

clk() {
	printf '%s %s' "$I_CLK" "$(date '+%d/%m/%y %H:%M')"
}

# Drawer toggle. Status is right aligned, so the drawer blocks grow to its
# left and the toggle stays under the cursor.
drw() { if [ "$d" = open ]; then printf '%s' "$I_DRW_OPEN"; else printf '%s' "$I_DRW_SHUT"; fi; }

# Tray items: signal 11+n, then \037 = dwl draws item n's icon there (max 20)
tray() {
	[ -r "$TRAY" ] || return
	n=11; sep=
	while [ $n -le 30 ] && read -r svc path; do
		printf '%s%s\037' "$sep" "$(sigbyte $n)"
		n=$((n + 1)); sep='  '
	done < "$TRAY"
}

# "func:signal" list -> blocks joined by 2 spaces; signal byte lets clicks route back to the right block
blocks() {
	o=
	for spec in $1; do
		s=$(${spec%%:*})
		[ -n "$s" ] && o="${o}${o:+  }$(sigbyte "${spec##*:}")$s"
	done
	printf '%s' "$o"
}
add() { [ -n "$1" ] && out="${out}${out:+  }$1"; }

# Drawer blocks cost ~60ms of tools (iw, pamixer, asusctl): fetch() fills
# $cache only while the drawer is open, so a closed bar stays cheap. A hover
# (USR2) prints the cache at once, then fresh values follow one fetch later.
fetch() { cache=$(blocks "bat:1 net:2 vol:3 pp:4 refresh:5 ime:7"); }

build() {
	out=; d=$(cat "$DRAWER" 2>/dev/null)
	[ "$d" = open ] && { out=$(tray); add "$cache"; }
	add "$(blocks "drw:9 caf:8 clk:6")"
	printf '%s\n' "$out"
}

# --- click actions (run via: dwl-status.sh click <signal> <button>) ---
net_click() {
	foot -e impala &
}

vol_click() {
	command -v pamixer >/dev/null 2>&1 || return
	case $1 in
		1) pamixer -t ;;                                            # left: mute toggle
		3) command -v pavucontrol >/dev/null 2>&1 && pavucontrol & ;; # right: mixer
	esac
}

pp_set() {
	command -v asusctl >/dev/null 2>&1 || return
	asusctl profile set "$1" 2>/dev/null && printf '%s' "$1" > "$PROFILE_CACHE"
}

pp_click() {
	case $(pp_current) in
		Quiet)    pp_set Balanced ;;
		Balanced) pp_set Performance ;;
		*)        pp_set Quiet ;;
	esac
}

refresh_click() {
	command -v wlr-randr >/dev/null 2>&1 || return
	out=$(wlr_out); res=$(wlr_res)
	[ -n "$out" ] && [ -n "$res" ] || return
	# Full-precision rates: wlr-randr only matches the exact mode value, so
	# 60 != 60.061001 and `--mode res@60` silently no-ops. Keep the floats.
	cur=$(wlr-randr 2>/dev/null | awk '/current/{for(i=1;i<=NF;i++) if($i=="Hz"){print $(i-1); exit}}')
	rates=$(wlr-randr 2>/dev/null | awk -v r="$res" \
		'$1==r{for(i=1;i<=NF;i++) if($i=="Hz") print $(i-1)}')
	# next rate after the current one (listed order), wrapping to the first
	next=$(printf '%s\n' "$rates" | awk -v c="$cur" \
		'{a[NR]=$1} END{for(i=1;i<=NR;i++) if(a[i]==c){print (i<NR)?a[i+1]:a[1]; exit}}')
	[ -n "$next" ] || next=$(printf '%s\n' "$rates" | head -1)
	[ -n "$next" ] && wlr-randr --output "$out" --mode "${res}@${next}" 2>/dev/null
}

# tray item of signal $1 (line $1-10 of $TRAY): left = Activate, right = its menu
tray_click() {
	set -- $(sed -n "$(($1 - 10))p" "$TRAY" 2>/dev/null) "$2"
	[ -n "$2" ] || return
	if [ "$3" = 3 ]; then dwl-tray menu "$1" "$2"
	else busctl --user call "$1" "$2" org.kde.StatusNotifierItem Activate ii 0 0; fi
}

# $1: USR1 = refetch blocks (click, volume keys), USR2 = reprint only (hover)
nudge() { kill -"${1:-USR1}" "$(cat "$PIDFILE" 2>/dev/null)" 2>/dev/null; }

# dwl runs `hover <signal>` when the hovered block changes (0 = pointer left).
# Opening needs the toggle; drawer blocks are only hoverable while open.
if [ "$1" = hover ]; then
	case $2 in
		1|2|3|4|5|7|9|1[1-9]|2[0-9]|30) d=open ;;  # toggle, drawer or tray block
		*) d= ;;
	esac
	[ "$d" = "$(cat "$DRAWER" 2>/dev/null)" ] && exit 0
	printf '%s' "$d" > "$DRAWER"
	nudge USR2
	exit 0
fi

if [ "$1" = click ]; then
	case $2 in
		2) net_click ;;
		3) vol_click "$3" ;;
		4) pp_click ;;
		5) refresh_click ;;
		7) fcitx5-remote -t ;;
		8) idle_toggle ;;
		1[1-9]|2[0-9]|30) tray_click "$2" "$3" ;;
		# 1 (battery) and 6 (clock) are display-only
	esac
	nudge  # so the bar reflects the change immediately
	exit 0
fi

[ "$1" = once ] && { fetch; build; exit 0; }
[ "$1" = bat ] && { bat; exit 0; }  # lock screen label (hyprlock.conf)

# Signal-driven refresh: USR1 forces an immediate rebuild so volume keypresses
# update the bar instantly instead of waiting out the 2s poll. `sleep & wait`
# lets the signal interrupt the sleep. Volume keybinds send USR1 to the pid we
# drop here. Fixed $HOME path (not XDG_RUNTIME_DIR) so the keybind's shell
# resolves the same pidfile regardless of its environment.
mkdir -p "$HOME/.cache"
echo $$ > "$PIDFILE"
: > "$DRAWER"  # a drawer left open by a previous session must not stick
# traps just interrupt the wait; the loop then rebuilds once (no double build).
trap 'fast=' USR1
trap 'fast=1' USR2  # hover: print cached drawer before fetching
# fcitx5 toggles via its own hotkey (and per window), so the bar can't see it:
# poll the 4ms fcitx5-remote at 0.5s and nudge the feed on change. Exits with the feed.
command -v fcitx5-remote >/dev/null 2>&1 && (
	p=$(fcitx5-remote 2>/dev/null)
	while kill -0 $$ 2>/dev/null; do
		s=$(fcitx5-remote 2>/dev/null)
		[ "$s" != "$p" ] && { p=$s; kill -USR1 $$; }
		sleep 0.5
	done
) &
# wait $! only: bare `wait` also blocks on the fcitx poller above, which never exits
fetch  # warm cache: the first open shows values at once too
while :; do
	[ -n "$fast" ] && build
	fast=
	[ "$(cat "$DRAWER" 2>/dev/null)" = open ] && fetch
	build
	sleep 2 & wait $!
done
