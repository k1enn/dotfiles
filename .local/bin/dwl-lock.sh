#!/bin/sh
# Lock the screen; returns once locked (hyprlock never forks), nonzero if it failed.
# Args go to hyprlock. (deps: hyprlock)
pidof -q hyprlock && exit

log="$XDG_RUNTIME_DIR/hyprlock.log"
hyprlock "$@" >"$log" 2>&1 &
until grep -q 'onLockLocked called' "$log"; do
	kill -0 $! 2>/dev/null || exit 1
	sleep 0.05
done
