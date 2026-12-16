#!/bin/sh
# Glasses deband: a 1920x1080 headless output stands in for the glasses and
# shows a still image, a dark staircase (16..27, one code every 160 px) over
# hard black/white blocks. On, the step edges dissolve into dither while flat
# steps and hard edges stay exact; Mod+Shift+B (wm:deband) turns it off and
# is remembered. Never touches the live session.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/gluewc-deband.XXXXXX")
PID= MPV=
trap 'kill $MPV $PID 2>/dev/null; rm -rf "$W"' EXIT
make -s -C "$SRC/tests" wshot || exit 1

fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1 ($R)"; fails=$((fails+1)); fi; }

mkdir -p "$W/cfg/gluewc" "$W/state/gluewc"
echo 0 > "$W/state/gluewc/xr"
ffmpeg -loglevel error -f lavfi -i "nullsrc=s=1920x1080,format=gray,geq=lum='if(lt(Y,540),16+floor(X/160),255*mod(floor(X/8)+floor(Y/8),2))'" \
	-frames:v 1 -pix_fmt rgb24 "$W/img.png" || { echo "ffmpeg failed"; exit 1; }
start() {
	printf 'remember_layout = false\nanimations = false\nxr_output = %s\nxr_driver = /bin/true\noutput = HEADLESS-1 mode=1920x1080\n' \
		"$1" > "$W/cfg/gluewc/config.conf"
	before=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | sort)
	XDG_CONFIG_HOME="$W/cfg" XDG_STATE_HOME="$W/state" WLR_BACKENDS=headless \
		WLR_LIBINPUT_NO_DEVICES=1 WAYLAND_DISPLAY= DISPLAY= "$SRC/gluewc" -d >"$W/gw.log" 2>&1 &
	PID=$!
	SOCK=
	for i in $(seq 100); do
		SOCK=$(sed -n "s/.*Running compositor on wayland display '\(wayland-[0-9]*\)'.*/\1/p" "$W/gw.log")
		[ -n "$SOCK" ] && break
		sleep 0.1
	done
	[ -n "$SOCK" ] && [ "$SOCK" != wayland-0 ] || { echo "bad socket '$SOCK'"; exit 1; }
	echo "$before" | grep -qx "$SOCK" && { echo "socket $SOCK is not new"; exit 1; }
	WAYLAND_DISPLAY=$SOCK mpv --no-config --vo=wlshm --fs --no-audio --no-osc --osd-level=0 \
		--image-display-duration=inf "$W/img.png" >/dev/null 2>&1 &
	MPV=$!
	sleep 3
}
stop() { kill $MPV $PID 2>/dev/null; wait $MPV $PID 2>/dev/null; MPV= PID=; }
# hard: block pixels not pure black/white; flat: step middles off their value;
# jump: biggest change between neighbouring column means at a step edge;
# mix: share of the upper value one pixel left of an edge
look() {
	WAYLAND_DISPLAY=$SOCK "$SRC/tests/wshot" "$W/s.ppm" >/dev/null 2>&1
	python3 -I - "$W/s.ppm" <<'PY'
import sys
d=open(sys.argv[1],'rb').read()
p=d.split(b'\n',3); w,h=map(int,p[1].split()); px=p[3]
g=lambda x,y: px[(y*w+x)*3+1]
rows=range(100,440)
hard=sum(1 for y in range(600,1000,3) for x in range(0,w,3) if g(x,y) not in (0,255))
flat=sum(1 for k in range(11) for y in rows for x in range(160*k+48,160*k+112,4) if g(x,y)!=16+k)
mean=lambda x: sum(g(x,y) for y in rows)/len(rows)
jump=max(abs(mean(x+1)-mean(x)) for k in range(1,11) for x in range(160*k-24,160*k+24))
mix=sum(1 for k in range(1,11) for y in rows if g(160*k-1,y)==16+k)/(10*len(rows))
print(f'hard={hard} flat={flat} jump={jump:.2f} mix={mix:.2f}')
PY
}
val() { echo "$R" | tr ' ' '\n' | sed -n "s/^$1=//p"; }
smooth() { python3 -c "import sys; sys.exit(not (float('$(val jump)') < 0.6 and 0.05 < float('$(val mix)') < 0.95))"; }
stepped() { [ "$(val jump)" = 1.00 ] && [ "$(val mix)" = 0.00 ]; }
exact() { [ "$(val hard)" = 0 ] && [ "$(val flat)" = 0 ]; }
hypr() { HYPRLAND_INSTANCE_SIGNATURE=gluewc-$SOCK "$SRC/gluewc-hyprctl" "$@" >/dev/null; sleep 1; }

start HEADLESS-1
R=$(look); echo "on:      $R"
ok "on by default: step edges dissolve into dither" smooth
ok "flat steps and hard black/white edges stay exact" exact
ok "the shader compiled" '! grep -q "deband shader" "$W/gw.log"'

hypr dispatch wm:deband
R=$(look); echo "off:     $R"
ok "wm:deband off: the whole frame is redrawn plain" 'stepped && exact'
ok "the choice is saved" '[ "$(cat "$W/state/gluewc/deband")" = 0 ]'

hypr dispatch wm:deband
R=$(look); echo "on:      $R"
ok "wm:deband on again" 'smooth && exact'
stop

start HEADLESS-9
R=$(look); echo "other:   $R"
ok "a screen that is not the glasses is left alone" 'stepped && exact'
stop

echo 0 > "$W/state/gluewc/deband"
start HEADLESS-1
R=$(look); echo "kept:    $R"
ok "a restart keeps it off" 'stepped && exact'
stop

[ "$fails" = 0 ] && echo "all passed" || echo "$fails failed"
[ "$fails" = 0 ]
