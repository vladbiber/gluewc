#!/bin/sh
# output rgb=: good values load, a bad one is a config error; on a non-DRM
# output the Broadcast RGB lookup is skipped. Headless, never touches the live session.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/gluewc-rgb.XXXXXX")
PID=
trap 'kill $PID 2>/dev/null; rm -rf "$W"' EXIT
mkdir -p "$W/cfg/gluewc" "$W/state" "$W/bin"
# config errors would otherwise pop up on the real desktop
printf '#!/bin/sh\necho "$*" >> %s/notified\n' "$W" > "$W/bin/notify-send"
chmod +x "$W/bin/notify-send"
printf 'animations = false\noutput = HEADLESS-1 rgb=full\noutput = HEADLESS-2 rgb=limited\noutput = * rgb=auto\noutput = HEADLESS-3 rgb=sideways\n' \
	> "$W/cfg/gluewc/config.conf"
before=$(ls "$XDG_RUNTIME_DIR" | grep '^wayland-[0-9]*$' | sort)
PATH="$W/bin:$PATH" XDG_CONFIG_HOME="$W/cfg" XDG_STATE_HOME="$W/state" WLR_BACKENDS=headless \
	WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WAYLAND_DISPLAY= DISPLAY= \
	"$SRC/gluewc" -d >"$W/gw.log" 2>&1 &
PID=$!
SOCK=
for i in $(seq 100); do
	SOCK=$(sed -n "s/.*Running compositor on wayland display '\(wayland-[0-9]*\)'.*/\1/p" "$W/gw.log")
	[ -n "$SOCK" ] && break
	sleep 0.1
done
[ -n "$SOCK" ] && [ "$SOCK" != wayland-0 ] || { echo "bad socket '$SOCK'"; exit 1; }
echo "$before" | grep -qx "$SOCK" && { echo "socket $SOCK is not new"; exit 1; }
sleep 0.5

fails=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails+1)); fi; }
ok "auto, full and limited are accepted" '! grep -q "unknown key .rgb.\|bad rgb .\(auto\|full\|limited\)." "$W/gw.log"'
ok "a bad value is a config error"       'grep -q "bad rgb .sideways." "$W/gw.log"'
ok "the output came up"                  'XDG_STATE_HOME="$W/state" "$SRC/gluewc-msg" outputs | grep -q "name=HEADLESS-1.*enabled=1"'
kill -0 $PID 2>/dev/null; ok "compositor alive" '[ $? -eq 0 ]'
[ $fails -eq 0 ] && echo "all passed"
exit $fails
