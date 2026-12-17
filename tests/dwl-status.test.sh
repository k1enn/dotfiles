#!/bin/sh
# Bar drawer behavior via the script's CLI (hover <sig>, once), with a fake HOME.
# Run: sh tests/dwl-status.test.sh
S="$(dirname "$0")/../.local/bin/dwl-status.sh"
HOME=$(mktemp -d); export HOME; mkdir -p "$HOME/.cache"
trap 'rm -rf "$HOME"' EXIT
fail=0
# has <sig>: the bar line contains that block's signal byte
has() { sh "$S" once | grep -q "$(printf "\\$(printf '%03o' "$1")")"; }
ok()  { if "$@"; then echo "ok   $T"; else echo "FAIL $T"; fail=1; fi; }
not() { ! "$@"; }

T="collapsed by default: network hidden";  ok not has 2
T="collapsed by default: clock shown";     ok has 6

sh "$S" hover 9
T="hover toggle: network shown";           ok has 2

sh "$S" hover 3
T="hover a drawer block: stays open";      ok has 2

sh "$S" hover 6
T="hover outside drawer: collapses";       ok not has 2

sh "$S" hover 9; sh "$S" hover 0
T="pointer leaves status: collapses";      ok not has 2

# tray: dwl-tray writes one "service path" line per registered item
mkdir -p "$HOME/.cache/dwl-tray"
printf ':1.42 /StatusNotifierItem\n:1.43 /org/ayatana/NotificationItem/x\n' > "$HOME/.cache/dwl-tray/items"
sh "$S" hover 0
T="tray hidden while collapsed";           ok not has 12
sh "$S" hover 9
T="tray item per line when open";          ok has 12
sh "$S" hover 12
T="hover a tray item: stays open";         ok has 12

# clicks: fake busctl / dwl-tray on PATH log their args
mkdir -p "$HOME/bin"
for c in busctl dwl-tray; do printf '#!/bin/sh\necho "%s $*" >> "$HOME/calls"\n' "$c" > "$HOME/bin/$c"; chmod +x "$HOME/bin/$c"; done
PATH="$HOME/bin:$PATH"
called() { grep -qxF "$1" "$HOME/calls" 2>/dev/null; }
sh "$S" click 12 1
T="left click tray item: Activate";        ok called "busctl --user call :1.43 /org/ayatana/NotificationItem/x org.kde.StatusNotifierItem Activate ii 0 0"
sh "$S" click 11 3
T="right click tray item: menu";           ok called "dwl-tray menu :1.42 /StatusNotifierItem"

# live feed loop (what dwl reads): fake slow iw, fake pamixer volume from a file
printf '#!/bin/sh\nsleep "$(cat "$HOME/iw_delay" 2>/dev/null || echo 0)"; echo "	SSID: testnet"\n' > "$HOME/bin/iw"
cat > "$HOME/bin/pamixer" <<'EOF'
#!/bin/sh
case $1 in
	--get-mute) echo false ;;
	--get-volume) cat "$HOME/vol" ;;
	--get-volume-human) echo "$(cat "$HOME/vol")%" ;;
esac
EOF
chmod +x "$HOME/bin/iw" "$HOME/bin/pamixer"
echo 30 > "$HOME/vol"; echo 1 > "$HOME/iw_delay"; : > "$HOME/.cache/dwl-drawer"
sh "$S" > "$HOME/feed" & L=$!
trap 'kill $L 2>/dev/null; rm -rf "$HOME"' EXIT
until [ -s "$HOME/feed" ]; do sleep 0.1; done
last() { tail -n1 "$HOME/feed" | grep -qF "$1"; }

sh "$S" hover 9; sleep 0.5
T="drawer opens within 0.5s (slow iw)";    ok last "$(printf "\002")"

echo 0 > "$HOME/iw_delay"; sleep 1  # let the slow fetch from the open finish
echo 70 > "$HOME/vol"
sh "$S" click 3 1; sleep 0.5
T="click refreshes volume within 0.5s";    ok last "70%"

exit $fail
