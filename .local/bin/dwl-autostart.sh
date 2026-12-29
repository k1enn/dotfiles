#!/bin/sh
# Runs once dwl is up (via `dwl -s`). WAYLAND_DISPLAY is available here.

# Wallpaper: first, so the slower services below don't delay it
swaybg -i "$HOME/Pictures/wallpapers/rose-pine-snow-night-moon.png" -m fill &

# Export wayland env to the user D-Bus + systemd --user so portals (screencast) work
dbus-update-activation-environment --systemd \
  WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP 2>/dev/null
# pam loads GTK_IM_MODULE from /etc/environment; drop it for D-Bus activated apps too (see start-dwl.sh)
systemctl --user unset-environment GTK_IM_MODULE
# dbus-update-activation-environment only fixes FUTURE activations. If the portal
# stack was already socket-activated at login (stale env, no WAYLAND_DISPLAY) OBS
# would talk to those and screencast fails. Restart them so they re-inherit the
# env above. Portal-only (not pipewire) — pipewire negotiates fds regardless and
# restarting it risks audio glitches. `|| true`: units absent on first login.
systemctl --user restart xdg-desktop-portal xdg-desktop-portal-wlr 2>/dev/null || true

# Secret Service: stores network-share / saved passwords so file managers
# (Thunar/Nautilus/Dolphin) and gvfs don't re-prompt every session. Best
# auto-unlocked by PAM at login (see README); this is the fallback start so the
# daemon at least exists. dep: gnome-keyring
if ! pgrep -f gnome-keyring-daemon >/dev/null; then
  eval "$(gnome-keyring-daemon --start --components=secrets,ssh,pkcs11 2>/dev/null)"
  export SSH_AUTH_SOCK
  dbus-update-activation-environment --systemd SSH_AUTH_SOCK 2>/dev/null
fi

# Polkit authentication agent: without it the session has nothing to authorize
# privileged actions, so mounting a drive (udisks2) — which Thunar does on open
# — fails or nags. Pair with the no-password mount rule in README. dep: polkit-gnome
pgrep -f polkit-gnome-authentication-agent-1 >/dev/null ||
  /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 &

# Scale 1 (sharp text) -> enlarge GTK fonts 1.25x
gsettings set org.gnome.desktop.interface text-scaling-factor 1.25

# Tray host for the bar (dwl-tray). Before fcitx5/apps so they find the watcher.
# restart: a watcher from the previous session would keep the bus name
pkill -f 'python3 .*dwl-tray$'; dwl-tray &

# Input method (Vietnamese/CJK). IM env lives in start-dwl.sh
# -r replaces a copy D-Bus activated early at login without WAYLAND_DISPLAY (dead IME)
fcitx5 -d -r &

# Idle auto lock (swayidle cmd lives in dwl-status.sh idle_toggle; MODKEY+Shift+c toggles)
pgrep -x swayidle >/dev/null || dwl-status.sh click 8

# Power: 60 Hz + dim on battery, 144 Hz on AC (see dwl-power-watch.sh)
# restart, not start-if-missing: a watcher from the previous session holds a stale env
pkill -f dwl-power-watch.sh; dwl-power-watch.sh &

# Notifications
# restart, not start-if-missing: a swaync from the previous dwl session hangs on the dead compositor
# reset-failed: it crash-loops into the start limit when the old compositor exits, and restart is then refused
# --no-block: it takes ~1s to start and nothing below needs it
systemctl --user reset-failed swaync.service 2>/dev/null
systemctl --user --no-block restart swaync.service

# Clipboard history (text + images) -> cliphist store; pick with MODKEY+v (see config.h)
wl-paste --type text --watch cliphist store &
wl-paste --type image --watch cliphist store &
# Copy notification (replaces previous one via sync hint; no sound and kept out of the panel, see swaync/config.json)
# empty check: the watcher fires once at login with an empty selection
wl-paste --type text --watch bash -c 's=$(head -c 400 | tr "\n" " "); [ -n "$s" ] && notify-send -a clipboard -t 1500 -h string:x-canonical-private-synchronous:clip "Copied" "${s:0:80}"' &
wl-paste --type image --watch sh -c 'cat >/dev/null; notify-send -a clipboard -t 1500 -h string:x-canonical-private-synchronous:clip "Copied" "image"' &

# Launcher: elephant backend + walker service (fast open on MODKEY+space)
pkill -x elephant; elephant &
pkill -x walker; walker --gapplication-service &

# Keyboard RGB: Rosé Pine rose (dep: asusctl)
command -v asusctl >/dev/null && asusctl aura effect static -c ebbcba &
