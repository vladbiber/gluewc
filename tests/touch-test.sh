#!/bin/sh
# Plays a fake touchscreen through a patched copy of gluewc, headless, and checks
# what the clients and the compositor did. Never touches the live session.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/gluewc-touch.XXXXXX")
trap 'kill $PID 2>/dev/null; rm -rf "$W"' EXIT
PID=
cp -a "$SRC"/* "$W"/ 2>/dev/null
rm -f "$W"/core.* "$W"/gluewc.o
python3 "$SRC/tests/touch-hook.py" "$W/gluewc.c"
make -C "$W" gluewc >/dev/null 2>&1 || { echo "build failed"; exit 1; }
wayland-scanner client-header /usr/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml "$W/touchlog-xdg-protocol.h"
wayland-scanner private-code /usr/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml "$W/touchlog-xdg-protocol.c"
cc -w -I"$W" -o "$W/touchlog" "$SRC/tests/touchlog.c" "$W/touchlog-xdg-protocol.c" -lwayland-client || exit 1

fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
# state LABEL KEY=VALUE: the compositor's state at a script checkpoint
state() { grep "^FT $1 " "$W/gw.log" | grep -q " $2\( \|$\)"; }

# four fingers start at 0.3..0.6 of the width; swipe DX DY in screen fractions
fingers() { for i in 0 1 2 3; do echo "d $i 0.$((3+i)) 0.5"; echo f; done; }
swipe() { python3 - "$1" "$2" <<'PY'
import sys
dx,dy=map(float,sys.argv[1:])
for s in range(1,17):
    for i in range(4): print(f"m {i} {0.3+i/10+dx*s/16:.4f} {0.5+dy*s/16:.4f}")
    print("f")
PY
}
lift() { for i in 0 1 2 3; do echo "u $i"; echo f; done; echo "w 500"; }

run() { # NAME CLIENTARGS CONFIG SCRIPT
	mkdir -p "$W/cfg/gluewc" "$W/state"
	printf 'remember_layout = false\n%s\n' "$3" > "$W/cfg/gluewc/config.conf"
	: > "$W/client.log"
	before=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | sort)
	XDG_CONFIG_HOME="$W/cfg" XDG_STATE_HOME="$W/state" WLR_BACKENDS=headless WLR_RENDERER=pixman \
		WLR_LIBINPUT_NO_DEVICES=1 GLUEWC_FAKETOUCH="$4" WAYLAND_DISPLAY= DISPLAY= \
		"$W/gluewc" -d -s "exec $W/touchlog $2 >$W/client.log 2>&1" >"$W/gw.log" 2>&1 &
	PID=$!
	for i in $(seq 100); do
		SOCK=$(sed -n "s/.*Running compositor on wayland display '\(wayland-[0-9]*\)'.*/\1/p" "$W/gw.log")
		[ -n "$SOCK" ] && break
		grep -q 'FT done' "$W/gw.log" && break
		sleep 0.1
	done
	[ -n "$SOCK" ] && [ "$SOCK" != wayland-0 ] || { echo "bad socket '$SOCK'"; exit 1; }
	echo "$before" | grep -qx "$SOCK" && { echo "socket $SOCK is not new"; exit 1; }
	for i in $(seq 200); do
		kill -0 $PID 2>/dev/null || { echo "FAIL $1: compositor died"; tail -5 "$W/gw.log"; fails=$((fails+1)); return; }
		grep -q 'FT done' "$W/gw.log" && break
		sleep 0.1
	done
	kill -0 $PID 2>/dev/null || { echo "FAIL $1: compositor died"; fails=$((fails+1)); }
	kill $PID 2>/dev/null; wait $PID 2>/dev/null; PID=
	[ -n "${TOUCH_VERBOSE:-}" ] && { grep '^FT' "$W/gw.log"; tail -30 "$W/client.log"; }
}

# 1. a touch-aware window: tap, drag, then the fourth finger takes the touches back
S=$W/s1
{ echo "w 1500"; echo "p start"; echo "d 0 0.5 0.5"; echo f; echo "m 0 0.51 0.5"; echo f; echo "u 0"; echo f; echo "p tap"
  fingers; echo "p four"; swipe -0.45 0; echo "p drag"; lift; echo "p ws2"
  fingers; swipe 0.45 0; lift; echo "p ws1"
  fingers; swipe 0 -0.2; lift; echo "p overview"
  echo "d 0 0.5 0.5"; echo f; echo "u 0"; echo f; echo "w 500"; echo "p overviewtap"
  fingers; echo "c 0"; echo f; echo "p cancelled"; lift; echo "p after"; } > "$S"
run touch "" "" "$S"
C=$W/client.log
ok "seat advertises touch"           'state start caps=7 || state start caps=5'
ok "client gets the tap"             'grep -q "touch down 0" "$C" && grep -q "touch up 0" "$C" && grep -q "touch motion 0" "$C"'
ok "no fake pointer click on client" '! grep -q "pointer button" "$C"'
ok "fourth finger cancels client"    'grep -q "touch cancel" "$C"'
ok "fourth finger starts the gesture" 'state four gesture=1 && state four fingers=4'
ok "client gets no fourth finger"    '! grep -q "touch down 3" "$C"'
ok "left swipe goes to workspace 2"  'state ws2 ws=1 && state ws2 gesture=0'
ok "right swipe comes back"          'state ws1 ws=0'
ok "up swipe opens the overview"     'state overview overview=1'
ok "tap reaches the overview"        'state overviewtap overview=0 || state overviewtap fingers=0'
ok "fingers are all released"        'state after fingers=0 && state after gesture=0 && state after emu=-1'

# 2. a window without touch support gets a mouse from the first finger only
S=$W/s2
{ echo "w 1500"; echo "d 0 0.5 0.5"; echo f; echo "p down"; echo "m 0 0.52 0.5"; echo f; echo "u 0"; echo f; echo "p up"; } > "$S"
run notouch notouch "" "$S"
ok "emulated press and release"      'grep -q "pointer button 272 1" "$C" && grep -q "pointer button 272 0" "$C"'
ok "emulated motion"                 'grep -q "pointer motion" "$C"'
ok "emulation ends"                  'state up emu=-1'

# 3. a rotated screen: the touch follows the rotation
S=$W/s3
{ echo "w 1500"; echo "p start"; echo "d 0 0.25 0.1"; echo f; echo "p down"; echo "u 0"; echo f; echo "p up"; } > "$S"
run rotated "" "output = * transform=90" "$S"
ok "first touch follows the rotation" 'state down pts0=648,320'

[ "$fails" = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }
