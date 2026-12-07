#!/bin/sh
# dwl status bar feed. One line per tick -> dwl reads stdin into stext.
# Items: battery | network | volume | power-profile | refresh | ime | caffeine | date-time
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

# --- icons (Nerd Font: md range only; fa glyphs are absent post-NFv3 remap) ---
I_BAT_CHG="󰂄"; I_BAT_FULL="󰁹"; I_BAT_75="󰂀"
I_BAT_50="󰁾";  I_BAT_25="󰁻";  I_BAT_EMP="󰂎"
I_ETH="󰈀";  I_WIFI="󰤨";     I_NONET="󰤭"
I_VOL="󰕾"; I_VOL_MUTE="󰝟"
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
	# NM owns ethernet, iwd owns wlan0 standalone (NM leaves it unmanaged)
	if nmcli -t -f TYPE,STATE device status 2>/dev/null | grep -qx 'ethernet:connected'; then
		printf '%s' "$I_ETH"; return
	fi
	ssid=$(iw dev wlan0 link 2>/dev/null | sed -n 's/^[[:space:]]*SSID: //p')
	if [ -n "$ssid" ]; then printf '%s %s' "$I_WIFI" "$ssid"; else printf '%s' "$I_NONET"; fi
}

vol() {
	command -v pamixer >/dev/null 2>&1 || return
	[ "$(pamixer --get-mute 2>/dev/null)" = true ] && { printf '%s' "$I_VOL_MUTE"; return; }
	printf '%s %s%%' "$I_VOL" "$(pamixer --get-volume 2>/dev/null)"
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
	# Idle: lock at 5min, screen off 30s later, lock before sleep (deps: swayidle, swaylock, wlopm)
	swayidle -w \
		timeout 300 'swaylock -f -c 000000' \
		timeout 330 'wlopm --off "*"' resume 'wlopm --on "*"' \
		before-sleep 'swaylock -f -c 000000' >/dev/null 2>&1 &
}

clk() {
	printf '%s %s' "$I_CLK" "$(date '+%d/%m/%y %H:%M')"
}

build() {
	out=
	# "func:signal" — signal byte lets clicks route back to the right block
	for spec in bat:1 net:2 vol:3 pp:4 refresh:5 ime:7 caf:8 clk:6; do
		f=${spec%%:*}; sig=${spec##*:}
		s=$($f)
		[ -n "$s" ] || continue
		out="${out}${out:+  }$(sigbyte "$sig")$s"
	done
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

pp_click() {
	command -v asusctl >/dev/null 2>&1 || return
	case $(pp_current) in
		Quiet)    next=Balanced ;;
		Balanced) next=Performance ;;
		*)        next=Quiet ;;
	esac
	asusctl profile set "$next" 2>/dev/null && printf '%s' "$next" > "$PROFILE_CACHE"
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

if [ "$1" = click ]; then
	case $2 in
		2) net_click ;;
		3) vol_click "$3" ;;
		4) pp_click ;;
		5) refresh_click ;;
		7) fcitx5-remote -t ;;
		8) idle_toggle ;;
		# 1 (battery) and 6 (clock) are display-only
	esac
	# nudge the running feed so the bar reflects the change immediately
	kill -USR1 "$(cat "$PIDFILE" 2>/dev/null)" 2>/dev/null
	exit 0
fi

[ "$1" = once ] && { build; exit 0; }

# Signal-driven refresh: USR1 forces an immediate rebuild so volume keypresses
# update the bar instantly instead of waiting out the 2s poll. `sleep & wait`
# lets the signal interrupt the sleep. Volume keybinds send USR1 to the pid we
# drop here. Fixed $HOME path (not XDG_RUNTIME_DIR) so the keybind's shell
# resolves the same pidfile regardless of its environment.
mkdir -p "$HOME/.cache"
echo $$ > "$PIDFILE"
# `:` noop just interrupts the wait; the loop then rebuilds once (no double build).
trap : USR1
# fcitx5 toggles via its own hotkey (and per window), so the bar can't see it:
# poll the 4ms fcitx5-remote at 0.2s and nudge the feed on change. Exits with the feed.
command -v fcitx5-remote >/dev/null 2>&1 && (
	p=$(fcitx5-remote 2>/dev/null)
	while kill -0 $$ 2>/dev/null; do
		s=$(fcitx5-remote 2>/dev/null)
		[ "$s" != "$p" ] && { p=$s; kill -USR1 $$; }
		sleep 0.2
	done
) &
while :; do build; sleep 2 & wait; done
