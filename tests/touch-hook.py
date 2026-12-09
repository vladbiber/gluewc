#!/usr/bin/env python3
"""Adds a fake touchscreen to a COPY of gluewc.c: GLUEWC_FAKETOUCH names a script
played one line per tick. Lines: d ID X Y | m ID X Y | u ID | c ID | f | w MS | p LABEL"""
import sys
p = sys.argv[1]; s = open(p).read()
s = s.replace('#include <wlr/types/wlr_touch.h>\n',
    '#include <wlr/types/wlr_touch.h>\n#include <wlr/interfaces/wlr_touch.h>\n', 1)
hook = r'''
static struct wlr_touch ft;
static const struct wlr_touch_impl ft_impl = { .name = "fake-touch" };
static FILE *ft_script;
static struct wl_event_source *ft_timer;
static uint32_t ft_time = 1000;
static int ft_tick(void *data)
{
	char line[128], label[64];
	int id, wait = 16;
	double x, y;

	ft_time += 16;
	if (!fgets(line, sizeof line, ft_script)) {
		fprintf(stderr, "FT done\n");
		return 0;
	}
	if (sscanf(line, "d %d %lf %lf", &id, &x, &y) == 3) {
		struct wlr_touch_down_event e = { &ft, ft_time, id, x, y };
		wl_signal_emit_mutable(&ft.events.down, &e);
	} else if (sscanf(line, "m %d %lf %lf", &id, &x, &y) == 3) {
		struct wlr_touch_motion_event e = { &ft, ft_time, id, x, y };
		wl_signal_emit_mutable(&ft.events.motion, &e);
	} else if (sscanf(line, "u %d", &id) == 1) {
		struct wlr_touch_up_event e = { &ft, ft_time, id };
		wl_signal_emit_mutable(&ft.events.up, &e);
	} else if (sscanf(line, "c %d", &id) == 1) {
		struct wlr_touch_cancel_event e = { &ft, ft_time, id };
		wl_signal_emit_mutable(&ft.events.cancel, &e);
	} else if (line[0] == 'f') {
		wl_signal_emit_mutable(&ft.events.frame, NULL);
	} else if (sscanf(line, "w %d", &wait) == 1) {
	} else if (sscanf(line, "p %63s", label) == 1) {
		fprintf(stderr, "FT %s ws=%u overview=%d visible=%d fingers=%d gesture=%d emu=%d cursor=%.0f,%.0f pts0=%.0f,%.0f focus=%s caps=%u\n",
			label, selmon ? selmon->ws : 99, overview_active, overview_visible, touch_n,
			touch_gesture, touch_emu, cursor->x, cursor->y, touch_pts[0].x, touch_pts[0].y,
			focustop(selmon) ? client_get_title(focustop(selmon)) : "-", seat->capabilities);
	}
	wl_event_source_timer_update(ft_timer, wait);
	return 0;
}
static void ft_start(void)
{
	const char *path = getenv("GLUEWC_FAKETOUCH");

	if (!path || !(ft_script = fopen(path, "r")))
		return;
	wlr_touch_init(&ft, &ft_impl, "fake-touch");
	inputdevice(NULL, &ft.base);
	ft_timer = wl_event_loop_add_timer(wl_display_get_event_loop(dpy), ft_tick, NULL);
	wl_event_source_timer_update(ft_timer, 2500);
}
'''
s = s.replace('\nvoid\nrun(char *startup_cmd)\n', hook + '\nvoid\nrun(char *startup_cmd)\n', 1)
a = 'void\nrun(char *startup_cmd)\n{\n'
assert s.count(a) == 1
s = s.replace(a, a + '\tft_start();\n', 1)
open(p, 'w').write(s)
