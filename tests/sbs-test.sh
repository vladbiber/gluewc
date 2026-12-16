#!/bin/sh
# 3D SBS: a 3840x1080 headless output stands in for the glasses in 3D. A
# fullscreen half SBS frame (red | green) must fill both eyes, Mod+Shift+D
# (wm:sbs) must show it at native width. Never touches the live session.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/gluewc-sbs.XXXXXX")
PID= MPV=
trap 'kill $MPV $PID 2>/dev/null; [ -s "$W/drv.pid" ] && kill "$(cat "$W/drv.pid")" 2>/dev/null; rm -rf "$W"' EXIT

fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1 ($R)"; fails=$((fails+1)); fi; }

mkdir -p "$W/cfg/gluewc" "$W/state/gluewc"
printf '#!/bin/sh\necho $$ > "%s/drv.pid"\nexec sleep 600\n' "$W" > "$W/drv"
chmod +x "$W/drv"
echo 1 > "$W/state/gluewc/xr"
start() {
	printf 'remember_layout = false\nanimations = false\nxr_output = %s\nxr_driver = %s/drv\noutput = HEADLESS-1 mode=3840x1080\n' \
		"$1" "$W" > "$W/cfg/gluewc/config.conf"
	before=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | sort)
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
	echo "$before" | grep -qx "$SOCK" && { echo "socket $SOCK is not new"; exit 1; }
	# half SBS: left eye red, right eye green, 1920x1080 in all
	WAYLAND_DISPLAY=$SOCK mpv --no-config --vo=wlshm --fs --no-audio --no-osc --loop-file=inf \
		'av://lavfi:color=c=red:s=960x1080[l];color=c=lime:s=960x1080[r];[l][r]hstack' >/dev/null 2>&1 &
	MPV=$!
	sleep 3
}
stop() { kill $MPV $PID 2>/dev/null; wait $MPV $PID 2>/dev/null; MPV= PID=; }
# colour runs along the middle row: "w:0-3840 r:0-1919 g:1920-3839"
row() {
	WAYLAND_DISPLAY=$SOCK "$SRC/tests/wshot" "$W/s.ppm" >/dev/null 2>&1
	python3 -I - "$W/s.ppm" <<'PY'
import sys
d=open(sys.argv[1],'rb').read()
p=d.split(b'\n',3); w,h=map(int,p[1].split()); px=p[3]
y=h//2; runs=[]
for x in range(w):
	b,g,r=px[(y*w+x)*3:(y*w+x)*3+3]
	c='r' if r>150 and g<80 and b<80 else 'g' if g>150 and r<80 and b<80 else '.'
	if runs and runs[-1][0]==c: runs[-1][2]=x
	else: runs.append([c,x,x])
print(f'w:0-{w}', ' '.join(f'{c}:{a}-{b}' for c,a,b in runs if c!='.' and b-a>3))
PY
}
hypr() { HYPRLAND_INSTANCE_SIGNATURE=gluewc-$SOCK "$SRC/gluewc-hyprctl" "$@" >/dev/null; sleep 1; }
# runs within 8 px of where they should be (scaling rounds at the seams)
near() { echo "$R" | tr ' ' '\n' | grep -q "^$1:" && set -- "$1" $(echo "$R" | tr ' ' '\n' | grep "^$1:" | head -1 | tr ':-' '  ' | cut -d' ' -f2-) "$2" "$3" \
	&& [ $(( $2 - $4 )) -le 8 ] && [ $(( $4 - $2 )) -le 8 ] && [ $(( $3 - $5 )) -le 8 ] && [ $(( $5 - $3 )) -le 8 ]; }

start HEADLESS-1
R=$(row); echo "3d:      $R"
ok "output is 3840 wide" 'echo "$R" | grep -q "^w:0-3840"'
ok "half SBS fills both eyes: red left half, green right half" 'near r 0 1919 && near g 1920 3839'
ok "the band and its tracker stay off in 3D" '! [ -s "$W/drv.pid" ]'

hypr dispatch wm:sbs
R=$(row); echo "full:    $R"
ok "wm:sbs off: the frame keeps its aspect in the middle" 'near r 960 1919 && near g 1920 2879'
ok "the choice is saved" '[ "$(cat "$W/state/gluewc/sbs")" = 0 ]'

hypr dispatch wm:sbs
R=$(row); echo "back:    $R"
ok "wm:sbs on again stretches again" 'near r 0 1919 && near g 1920 3839'

hypr dispatch fullscreen
R=$(row); echo "tiled:   $R"
ok "leaving fullscreen undoes the stretch" '[ "$(echo "$R" | tr " " "\n" | grep "^r:" | head -1 | sed "s/r:\([0-9]*\)-.*/\1/")" -gt 800 ]'
stop

start HEADLESS-9
R=$(row); echo "other:   $R"
ok "a wide monitor that is not the glasses is never stretched" 'near r 960 1919 && near g 1920 2879'
stop

echo 0 > "$W/state/gluewc/sbs"
start HEADLESS-1
R=$(row); echo "kept:    $R"
ok "a restart keeps the stretch off" 'near r 960 1919 && near g 1920 2879'

[ "$fails" = 0 ] && echo "all passed" || echo "$fails failed"
[ "$fails" = 0 ]
