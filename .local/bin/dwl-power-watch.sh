#!/bin/sh
# Power: follow the charger. Started by dwl-autostart.sh.
# Battery -> 60 Hz, panel overdrive off, kbd light off, dim to 40%. AC -> 144 Hz, overdrive on, old brightness back.
# deps: upower, wlr-randr, brightnessctl, asusctl
# shortcut: modes are hardcoded for the TUF A15 panel, derive them from wlr-randr if this runs on another machine
# panel name flips between eDP-1 and eDP-2 across boots (GPU probe order), so look it up
out=$(wlr-randr | awk '/^eDP/{print $1; exit}')

last=
# upower prints a banner line at start, so the first pass applies the current state.
# stdbuf -oL: upower block-buffers into a pipe, events would arrive late or never
stdbuf -oL upower --monitor | while read -r _; do
	ac=$(cat /sys/class/power_supply/ACAD/online) || continue
	[ "$ac" = "$last" ] && continue
	last=$ac
	if [ "$ac" = 1 ]; then
		wlr-randr --output "$out" --mode 1920x1080@144.063004Hz
		asusctl armoury set panel_overdrive 1
		brightnessctl -q -r # back to the level saved when the charger was pulled
	else
		wlr-randr --output "$out" --mode 1920x1080@60.061001Hz
		asusctl armoury set panel_overdrive 0
		asusctl leds set off
		brightnessctl -q -s set 40%
	fi >/dev/null 2>&1
done
