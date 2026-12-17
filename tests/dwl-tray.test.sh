#!/bin/sh
# dwl-tray watcher on a private session bus, fake HOME.
# Run: dbus-run-session -- sh tests/dwl-tray.test.sh
T_="$(dirname "$0")/../.local/bin/dwl-tray"
HOME=$(mktemp -d); export HOME; mkdir -p "$HOME/.cache"
ITEMS="$HOME/.cache/dwl-tray/items"
fail=0
ok() { if "$@"; then echo "ok   $T"; else echo "FAIL $T"; fail=1; fi; }
not() { ! "$@"; }
# wait up to 2s for a condition
until_() { i=0; while [ $i -lt 20 ]; do "$@" && return 0; sleep 0.1; i=$((i + 1)); done; return 1; }
listed() { grep -q "$1" "$ITEMS" 2>/dev/null; }

python3 "$T_" & W=$!
trap 'kill $W $A 2>/dev/null; rm -rf "$HOME"' EXIT
until_ busctl --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1

# fake app: registers an item path, stays alive until killed
python3 -c '
import gi; from gi.repository import Gio, GLib
b = Gio.bus_get_sync(Gio.BusType.SESSION)
b.call_sync("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher",
  "RegisterStatusNotifierItem", GLib.Variant("(s)", ("/fake/Item",)), None, 0, -1)
print(b.get_unique_name(), flush=True)
GLib.MainLoop().run()' > "$HOME/app" & A=$!
until_ test -s "$HOME/app"; U=$(cat "$HOME/app")

T="registered item listed with its sender"; ok until_ listed "^$U /fake/Item$"
kill $A
T="item dropped when app exits";           ok until_ not listed "/fake/Item"

exit $fail
