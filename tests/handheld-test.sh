#!/bin/sh
# handheld = true: each new window lands alone on the first empty workspace,
# which is shown (status prints workspaces from 0). Headless, never touches the live session.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/gluewc-hh.XXXXXX")
PID=
trap 'kill $PID 2>/dev/null; rm -rf "$W"' EXIT
wayland-scanner client-header /usr/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml "$W/touchlog-xdg-protocol.h"
wayland-scanner private-code /usr/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml "$W/touchlog-xdg-protocol.c"
cc -w -I"$W" -o "$W/win" "$SRC/tests/touchlog.c" "$W/touchlog-xdg-protocol.c" -lwayland-client || exit 1

fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1 ($ST)"; fails=$((fails+1)); fi; }

run() { # CONFIG [STARTUP]
	mkdir -p "$W/cfg/gluewc" "$W/state"
	printf 'remember_layout = false\nanimations = false\n%s\n' "$1" > "$W/cfg/gluewc/config.conf"
	before=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | sort)
	XDG_CONFIG_HOME="$W/cfg" XDG_STATE_HOME="$W/state" WLR_BACKENDS=headless WLR_RENDERER=pixman \
		WLR_LIBINPUT_NO_DEVICES=1 WAYLAND_DISPLAY= DISPLAY= "$SRC/gluewc" -d ${2:+-s "$2"} >"$W/gw.log" 2>&1 &
	PID=$!
	SOCK=
	for i in $(seq 100); do
		SOCK=$(sed -n "s/.*Running compositor on wayland display '\(wayland-[0-9]*\)'.*/\1/p" "$W/gw.log")
		[ -n "$SOCK" ] && break
		sleep 0.1
	done
	[ -n "$SOCK" ] && [ "$SOCK" != wayland-0 ] || { echo "bad socket '$SOCK'"; exit 1; }
	echo "$before" | grep -qx "$SOCK" && { echo "socket $SOCK is not new"; exit 1; }
}
st() { WAYLAND_DISPLAY=$SOCK "$SRC/gluewc-msg" status 2>/dev/null | head -1; }
win() { WAYLAND_DISPLAY=$SOCK "$W/win" >/dev/null 2>&1 & sleep 0.6; ST=$(st); }
stop() { kill $PID 2>/dev/null; wait $PID 2>/dev/null; PID=; }

run "handheld = true"
win; ok "first window stays on workspace 1"  'echo "$ST" | grep -q " 0 1,0,0,0,0,0,0,0,0 "'
win; ok "second window opens on workspace 2" 'echo "$ST" | grep -q " 1 1,1,0,0,0,0,0,0,0 "'
win; ok "third window opens on workspace 3"  'echo "$ST" | grep -q " 2 1,1,1,0,0,0,0,0,0 "'
WAYLAND_DISPLAY=$SOCK "$SRC/gluewc-msg" workspace 2 >/dev/null 2>&1; sleep 0.3
win; ok "next one fills the first gap after the shown workspace" 'echo "$ST" | grep -q " 3 1,1,1,1,0,0,0,0,0 "'
kill -0 $PID 2>/dev/null; ok "compositor alive" '[ $? -eq 0 ]'
stop

# a fixed-size X11 game (min = max, so floating) still gets its own workspace, not the shown one;
# started by gluewc so it sees Xwayland's DISPLAY
run "handheld = true
fullscreen_apps = steam_app_*" "$W/win & sleep 0.8; GDK_BACKEND=x11 exec python3 -I $SRC/tests/fixedgame.py steam_app_42"
sleep 4; ST=$(st)
ok "fixed-size X11 game opens alone on workspace 2" 'echo "$ST" | grep -q " 1 1,1,0,0,0,0,0,0,0 "'
stop

run "handheld = false"
win; win; ok "without handheld windows share the workspace" 'echo "$ST" | grep -q " 0 2,0,0,0,0,0,0,0,0 "'
stop

[ $fails -eq 0 ] && echo "all passed"
exit $fails
