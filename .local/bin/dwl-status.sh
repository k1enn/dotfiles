#!/bin/sh
# dwl status bar feed. One line per tick -> dwl reads stdin into stext.
# Items: tray icons | battery | network | volume | power-profile | refresh | caffeine | date-time
# Always shown, so labels stay minimal: an icon alone where it says enough, no units.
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
TRAY="$HOME/.cache/dwl-tray/items"  # "service path" per tray item, written by dwl-tray

# --- icons (Nerd Font: md range only; fa glyphs are absent post-NFv3 remap) ---
I_BAT_CHG="󰂄"; I_BAT_FULL="󰁹"; I_BAT_75="󰂀"
I_BAT_50="󰁾";  I_BAT_25="󰁻";  I_BAT_EMP="󰂎"
I_ETH="󰈀";  I_WIFI="󰤨";     I_NONET="󰤭"
I_VOL="󰕾"; I_VOL_MUTE="󰝟"
I_HZ="󰍹"; I_CAF="󰅶"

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
		printf '%s %d' "$g" "$cap"
		return
	done
}

net() {
	# ethernet link from sysfs (nmcli cost 70ms); iwd owns wlan0 standalone
	for e in /sys/class/net/e*/operstate; do
		[ "$(cat "$e" 2>/dev/null)" = up ] && { printf '%s' "$I_ETH"; return; }
	done
	ssid=$(iw dev wlan0 link 2>/dev/null | sed -n 's/^[[:space:]]*SSID: //p')
	if [ -n "$ssid" ]; then printf '%s' "$I_WIFI"; else printf '%s' "$I_NONET"; fi
}

vol() {
	command -v pamixer >/dev/null 2>&1 || return
	v=$(pamixer --get-volume-human 2>/dev/null)  # "muted" or "NN%"
	if [ "$v" = muted ]; then printf '%s' "$I_VOL_MUTE"; else printf '%s %s' "$I_VOL" "${v%\%}"; fi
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
              Quiet)       printf '%s' "$I_PROF_Q" ;;
              Balanced)    printf '%s' "$I_PROF_B" ;;
              Performance) printf '%s' "$I_PROF_P" ;;
      esac
}

# wlr-randr helpers (dwl is a wlroots compositor; xrandr would only see Xwayland)
wlr_out() { wlr-randr 2>/dev/null | awk 'NR==1{print $1; exit}'; }
wlr_res() { wlr-randr 2>/dev/null | awk '/current/{print $1; exit}'; }
wlr_hz()  { wlr-randr 2>/dev/null | awk '/current/{for(i=1;i<=NF;i++) if($i=="Hz"){print int($(i-1)); exit}}'; }

refresh() {
	command -v wlr-randr >/dev/null 2>&1 || return
	hz=$(wlr_hz)
	[ -n "$hz" ] && printf '%s %s' "$I_HZ" "$hz"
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
	date '+%d/%m %H:%M'
}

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

build() {
	out=$(tray)
	add "$(blocks "bat:1 net:2 vol:3 pp:4 refresh:5 caf:8 clk:6")"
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

nudge() { kill -USR1 "$(cat "$PIDFILE" 2>/dev/null)" 2>/dev/null; }

if [ "$1" = click ]; then
	case $2 in
		2) net_click ;;
		3) vol_click "$3" ;;
		4) pp_click ;;
		5) refresh_click ;;
		8) idle_toggle ;;
		1[1-9]|2[0-9]|30) tray_click "$2" "$3" ;;
		# 1 (battery) and 6 (clock) are display-only
	esac
	nudge  # so the bar reflects the change immediately
	exit 0
fi

[ "$1" = once ] && { build; exit 0; }
[ "$1" = bat ] && { b=$(bat); [ -n "$b" ] && printf '%s%%' "$b"; exit 0; }  # lock screen label (hyprlock.conf)
[ $# -eq 0 ] || exit 2  # unknown command: never start a second feed

# Signal-driven refresh: USR1 forces an immediate rebuild so volume keypresses
# update the bar instantly instead of waiting out the 5s poll. `sleep & wait`
# lets the signal interrupt the sleep. Volume keybinds send USR1 to the pid we
# drop here. Fixed $HOME path (not XDG_RUNTIME_DIR) so the keybind's shell
# resolves the same pidfile regardless of its environment.
mkdir -p "$HOME/.cache"
echo $$ > "$PIDFILE"
# the trap just interrupts the wait; the loop then rebuilds once (no double build).
trap : USR1
while :; do
	build
	sleep 5 & wait $!
done
