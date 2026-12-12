#!/bin/sh
# "dispatch hidecursor" on the hypr socket hides the pointer; moving it brings it back.
# Headless, never touches the live session.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/gluewc-cur.XXXXXX")
PID=
trap 'kill $PID 2>/dev/null; rm -rf "$W"' EXIT
make -s -C "$SRC/tests" wshot vptr || exit 1
mkdir -p "$W/cfg/gluewc" "$W/state"
printf 'remember_layout = false\nanimations = false\n' > "$W/cfg/gluewc/config.conf"
XDG_CONFIG_HOME="$W/cfg" XDG_STATE_HOME="$W/state" WLR_BACKENDS=headless WLR_RENDERER=pixman \
	WLR_LIBINPUT_NO_DEVICES=1 WAYLAND_DISPLAY= DISPLAY= "$SRC/gluewc" -d >"$W/gw.log" 2>&1 &
PID=$!
SOCK=
for i in $(seq 100); do
	SOCK=$(sed -n "s/.*Running compositor on wayland display '\(wayland-[0-9]*\)'.*/\1/p" "$W/gw.log")
	[ -n "$SOCK" ] && break
	sleep 0.1
done
[ -n "$SOCK" ] && [ "$SOCK" != wayland-0 ] || { echo "bad socket '$SOCK'"; exit 1; }
sleep 0.5

fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
shot() { WAYLAND_DISPLAY=$SOCK WSHOT_CURSOR=1 "$SRC/tests/wshot" "$W/$1.ppm" >/dev/null 2>&1; }
move() { WAYLAND_DISPLAY=$SOCK "$SRC/tests/vptr" abs "$1" "$2" >/dev/null 2>&1; sleep 0.3; }
hypr() { python3 -c 'import socket,sys; s=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.sendall(sys.argv[2].encode()); print(s.recv(99).decode())' \
	"$XDG_RUNTIME_DIR/hypr/gluewc-$SOCK/.socket.sock" "$1"; }

env -u WSHOT_CURSOR sh -c "WAYLAND_DISPLAY=$SOCK '$SRC/tests/wshot' '$W/none.ppm'" >/dev/null 2>&1
move 0.5 0.5; shot shown
ok "the pointer is drawn"              '! cmp -s "$W/none.ppm" "$W/shown.ppm"'
ok "hidecursor is a dispatcher"        '[ "$(hypr "dispatch hidecursor")" = ok ]'
sleep 0.3; shot hidden
ok "hidecursor takes it off"           'cmp -s "$W/none.ppm" "$W/hidden.ppm"'
move 0.4 0.4; shot back
ok "moving the mouse brings it back"   '! cmp -s "$W/none.ppm" "$W/back.ppm"'
hypr "dispatch hidecursor" >/dev/null; hypr "dispatch hidecursor" >/dev/null; sleep 0.3; shot twice
move 0.6 0.6; shot back2
ok "hidden twice: still off, a move still brings it back" 'cmp -s "$W/none.ppm" "$W/twice.ppm" && ! cmp -s "$W/none.ppm" "$W/back2.ppm"'

[ $fails = 0 ] && echo "all passed"
exit $fails
