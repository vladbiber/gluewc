#!/bin/sh
# XR band: headless output forced into XR, tests/xrpose plays XRLinuxDriver.
# Three coloured windows on workspaces 1-3; turning the head must slide the band
# and hand focus to the workspace looked at. Never touches the live session.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/gluewc-xr.XXXXXX")
PID= POSE=
[ -e /tmp/shader_runtime_pose_orientation ] && { echo "a real XR driver is running"; exit 1; }
trap 'kill $POSE $PID 2>/dev/null; rm -rf "$W"' EXIT
cc -O1 -o "$W/xrpose" "$SRC/tests/xrpose.c" -lm || exit 1

fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1 ($ST)"; fails=$((fails+1)); fi; }

mkdir -p "$W/cfg/gluewc" "$W/state"
printf 'remember_layout = false\nanimations = false\nxr_output = HEADLESS-1\nxr_size = 80\n' > "$W/cfg/gluewc/config.conf"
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

st() { WAYLAND_DISPLAY=$SOCK "$SRC/gluewc-msg" status 2>/dev/null | head -1; }
key() { WAYLAND_DISPLAY=$SOCK "$SRC/tests/vkbd" "$@" >/dev/null 2>&1; sleep 0.3; }
win() { WAYLAND_DISPLAY=$SOCK foot -o colors.background="$1" -o colors.alpha=1 sh -c 'sleep 600' >/dev/null 2>&1 & sleep 1; }
yaw() { echo "$1" > "$W/yaw"; sleep 0.4; ST=$(st); }
# colour runs along the middle row: "r:0-131 g:192-1727 ..."
row() {
	WAYLAND_DISPLAY=$SOCK "$SRC/tests/wshot" "$W/s.ppm" >/dev/null 2>&1
	python3 -I - "$W/s.ppm" <<'PY'
import sys
d=open(sys.argv[1],'rb').read()
p=d.split(b'\n',3); w,h=map(int,p[1].split()); px=p[3]
y=h//2; runs=[]; 
for x in range(w):
	b,g,r=px[(y*w+x)*3:(y*w+x)*3+3]
	c='r' if r>150 and g<80 and b<80 else 'g' if g>150 and r<80 and b<80 else 'b' if b>150 and r<80 and g<80 else '.'
	if runs and runs[-1][0]==c: runs[-1][2]=x
	else: runs.append([c,x,x])
print(f'w:0-{w}', ' '.join(f'{c}:{a}-{b}' for c,a,b in runs if c!='.' and b-a>3))
PY
}
first() { echo "$1" | tr ' ' '\n' | grep "^$2:" | head -1 | sed 's/.*:\([0-9]*\)-.*/\1/'; }
last() { echo "$1" | tr ' ' '\n' | grep "^$2:" | tail -1 | sed 's/.*-//'; }

win cc0000; key M+2; win 00cc00; key M+3; win 0000cc; key M+2
ST=$(st)
ok "three windows on workspaces 1-3, workspace 2 shown" 'echo "$ST" | grep -q " 1 1,1,1,0,0,0,0,0,0 "'

R=$(row); echo "fixed:   $R"; WD=$(last "$R" w)
ok "no driver: green card in the middle, red and blue peek at the edges" \
	'[ "$(first "$R" r)" = 0 ] && [ "$(last "$R" b)" = $((WD - 1)) ] && [ "$(first "$R" g)" -gt $((WD / 10)) ] && [ "$(last "$R" g)" -lt $((WD * 9 / 10)) ]'

echo 0 > "$W/yaw"
"$W/xrpose" "$W/yaw" & POSE=$!
G0=$(first "$R" g); E0=$(last "$R" g)
sleep 2; R=$(row); echo "yaw 0:   $R"; ST=$(st)
ok "driver live at yaw 0 recenters on workspace 2" 'echo "$ST" | grep -q " 1 1,1,1," && [ "$(first "$R" r)" = 0 ] && [ "$(first "$R" g)" = "$G0" ]'

yaw -10; R=$(row); echo "yaw -10: $R"
G1=$(last "$R" g)
# 10 degrees of a 39.2 degree wide view
PX=$((WD * 100 / 392))
ok "turning right 10 degrees slides the band left by a tenth of the fov" '[ $((E0 - G1)) -gt $((PX - 20)) ] && [ $((E0 - G1)) -lt $((PX + 20)) ]'
ok "still on workspace 2 below the switch point" 'echo "$ST" | grep -q " 1 1,1,1,"'

yaw -25; R=$(row); echo "yaw -25: $R"
ok "looking past half of the next card focuses workspace 3" 'echo "$ST" | grep -q " 2 1,1,1,"'
ok "the band does not jump when focus moves" '[ -n "$(first "$R" b)" ] && [ "$(first "$R" b)" -lt $((WD / 2)) ]'

yaw -15; ok "hysteresis: half way back keeps workspace 3" 'echo "$ST" | grep -q " 2 1,1,1,"'
yaw -3; ok "looking back focuses workspace 2 again" 'echo "$ST" | grep -q " 1 1,1,1,"'

yaw 0; key M+1; ST=$(st); R=$(row); echo "M+1:     $R"
ok "Mod+1 swings workspace 1 in front without turning the head" \
	'echo "$ST" | grep -q " 0 1,1,1," && [ "$(first "$R" r)" = "$G0" ]'
yaw 0; ok "and the head at rest does not pull focus back" 'echo "$ST" | grep -q " 0 1,1,1,"'
key M+2; yaw 0

yaw -10; key M+x; R=$(row)
ok "Mod+X makes where the head points the new straight ahead" '[ "$(first "$R" g)" = "$G0" ] && echo "$ST" | grep -q " 1 1,1,1,"'
yaw 0; key M+x
yaw off; R=$(row); echo "off:     $R"
ok "driver disabled: back to the fixed view" '[ "$(first "$R" r)" = 0 ] && [ "$(first "$R" g)" = "$G0" ]'

key M+S+x; R=$(row); echo "xr off:  $R"
ok "Mod+Shift+X turns the band off: green fills the screen" '[ "$(first "$R" g)" -lt 40 ] && [ -z "$(first "$R" r)" ]'
key M+S+x; R=$(row)
ok "and on again" '[ "$(first "$R" r)" = 0 ]'

key M+S+f; R=$(row); echo "full:    $R"
ok "a fullscreen window is head-locked, nothing beside it" '[ -z "$(first "$R" r)" ] && [ -z "$(first "$R" b)" ]'
key M+S+f

kill -0 $PID 2>/dev/null; ok "compositor alive" '[ $? -eq 0 ]'
kill $POSE; wait $POSE 2>/dev/null; POSE=
kill $PID; wait $PID 2>/dev/null; PID=
[ $fails -eq 0 ] && echo "all passed"
exit $fails
