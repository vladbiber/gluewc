/* gluewc-dim OUTPUT LEVEL|down|up: scale one output's brightness through its
 * gamma table while running; the compositor restores the old table on exit.
 * A new run replaces the previous one on that output; LEVEL 1 just stops it. */
#define _GNU_SOURCE
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>

#include "wlr-gamma-control-unstable-v1-client-protocol.h"

struct out {
	struct wl_output *o;
	char *name;
	struct out *next;
};

static struct out *outs;
static struct zwlr_gamma_control_manager_v1 *mgr;
static uint32_t gsize;
static int failed;

static void ogeom(void *d, struct wl_output *o, int32_t x, int32_t y,
		int32_t pw, int32_t ph, int32_t sub, const char *make,
		const char *model, int32_t tr) {}
static void omode(void *d, struct wl_output *o, uint32_t f, int32_t w,
		int32_t h, int32_t r) {}
static void odone(void *d, struct wl_output *o) {}
static void oscale(void *d, struct wl_output *o, int32_t s) {}
static void odesc(void *d, struct wl_output *o, const char *desc) {}
static void
oname(void *data, struct wl_output *o, const char *name)
{
	((struct out *)data)->name = strdup(name);
}

static const struct wl_output_listener olis = {
	.geometry = ogeom, .mode = omode, .done = odone,
	.scale = oscale, .name = oname, .description = odesc,
};

static void
gsz(void *data, struct zwlr_gamma_control_v1 *g, uint32_t size)
{
	gsize = size;
}

static void
gfail(void *data, struct zwlr_gamma_control_v1 *g)
{
	failed = 1;
}

static const struct zwlr_gamma_control_v1_listener glis = { .gamma_size = gsz, .failed = gfail };

static void
global(void *data, struct wl_registry *r, uint32_t id, const char *iface, uint32_t ver)
{
	if (!strcmp(iface, wl_output_interface.name) && ver >= 4) {
		struct out *n = calloc(1, sizeof(*n));
		n->o = wl_registry_bind(r, id, &wl_output_interface, 4);
		n->next = outs;
		outs = n;
		wl_output_add_listener(n->o, &olis, n);
	} else if (!strcmp(iface, zwlr_gamma_control_manager_v1_interface.name)) {
		mgr = wl_registry_bind(r, id, &zwlr_gamma_control_manager_v1_interface, 1);
	}
}

static void gremove(void *d, struct wl_registry *r, uint32_t id) {}

static const struct wl_registry_listener rlis = { .global = global, .global_remove = gremove };

static const double steps[] = { 1, 0.7, 0.5, 0.35, 0.25, 0.15, 0.1, 0.05 };
#define NSTEPS (sizeof steps / sizeof steps[0])

/* next step below (dir > 0: above) cur */
static double
step(double cur, int dir)
{
	size_t i;

	if (dir < 0) {
		for (i = 0; i < NSTEPS; i++)
			if (steps[i] < cur - 1e-6)
				return steps[i];
		return steps[NSTEPS - 1];
	}
	for (i = NSTEPS; i-- > 0;)
		if (steps[i] > cur + 1e-6)
			return steps[i];
	return 1;
}

/* stop the instance recorded in the pidfile if it is still a gluewc-dim;
 * returns its level, 1 when none was running */
static double
stopold(const char *pidf)
{
	char comm[64] = "", path[64];
	double lv = 1;
	FILE *f;
	int pid = 0, i;

	if (!(f = fopen(pidf, "r")))
		return 1;
	if (fscanf(f, "%d %lf", &pid, &lv) != 2)
		pid = 0;
	fclose(f);
	if (pid <= 0 || pid == getpid())
		return 1;
	snprintf(path, sizeof path, "/proc/%d/comm", pid);
	if (!(f = fopen(path, "r")))
		return 1;
	if (!fgets(comm, sizeof comm, f))
		comm[0] = 0;
	fclose(f);
	if (strcmp(comm, "gluewc-dim\n"))
		return 1;
	kill(pid, SIGTERM);
	for (i = 0; i < 100 && !kill(pid, 0); i++)
		usleep(10000);
	return lv;
}

/* ramp[i] for one channel: identity scaled by level */
static uint16_t
rampval(uint32_t i, uint32_t n, double level)
{
	return (uint16_t)(65535.0 * i / (n - 1) * level + 0.5);
}

int
main(int argc, char *argv[])
{
	struct wl_display *dpy;
	struct out *o;
	struct zwlr_gamma_control_v1 *g;
	double level = 1, cur;
	char pidf[256];
	FILE *pf;
	uint16_t *t;
	size_t len;
	uint32_t i;
	int fd, try;

	/* self-check of the ramp and step math */
	if (rampval(0, 256, 0.4) != 0 || rampval(255, 256, 0.4) != 26214 || rampval(255, 256, 1) != 65535
			|| step(1, -1) != 0.7 || step(0.05, -1) != 0.05 || step(0.7, 1) != 1
			|| step(1, 1) != 1 || step(0.4, -1) != 0.35 || step(0.4, 1) != 0.5)
		return 3;
	if (argc != 3 || (strcmp(argv[2], "down") && strcmp(argv[2], "up")
			&& ((level = atof(argv[2])) < 0.05 || level > 1))) {
		fprintf(stderr, "usage: gluewc-dim OUTPUT LEVEL|down|up   (LEVEL 0.05..1, e.g. gluewc-dim DP-1 0.4;\n"
			"       down/up step from the current level; Ctrl+C or LEVEL 1 restores)\n");
		return 2;
	}
	snprintf(pidf, sizeof pidf, "%s/gluewc-dim-%s.pid",
		getenv("XDG_RUNTIME_DIR") ? getenv("XDG_RUNTIME_DIR") : "/tmp", argv[1]);
	cur = stopold(pidf);
	if (!strcmp(argv[2], "down") || !strcmp(argv[2], "up"))
		level = step(cur, argv[2][0] == 'u' ? 1 : -1);
	if (level >= 1) {
		unlink(pidf);
		return 0;
	}
	if (!(dpy = wl_display_connect(NULL))) {
		fprintf(stderr, "gluewc-dim: no Wayland display\n");
		return 1;
	}
	wl_registry_add_listener(wl_display_get_registry(dpy), &rlis, NULL);
	wl_display_roundtrip(dpy);
	wl_display_roundtrip(dpy);
	if (!mgr) {
		fprintf(stderr, "gluewc-dim: compositor has no gamma control\n");
		return 1;
	}
	for (o = outs; o && (!o->name || strcmp(o->name, argv[1])); o = o->next);
	if (!o) {
		fprintf(stderr, "gluewc-dim: no output %s; outputs:", argv[1]);
		for (o = outs; o; o = o->next)
			fprintf(stderr, " %s", o->name ? o->name : "?");
		fputc('\n', stderr);
		return 1;
	}
	/* the old instance's control may take a moment to be released */
	for (try = 0; try < 10; try++) {
		failed = 0;
		g = zwlr_gamma_control_manager_v1_get_gamma_control(mgr, o->o);
		zwlr_gamma_control_v1_add_listener(g, &glis, NULL);
		wl_display_roundtrip(dpy);
		if (!failed && gsize)
			break;
		zwlr_gamma_control_v1_destroy(g);
		usleep(50000);
	}
	if (failed || !gsize) {
		fprintf(stderr, "gluewc-dim: %s refused gamma control (another gluewc-dim or night-light already running?)\n", argv[1]);
		return 1;
	}
	len = gsize * 3 * sizeof(uint16_t);
	if ((fd = memfd_create("gluewc-dim", MFD_CLOEXEC)) < 0 || ftruncate(fd, len) < 0
			|| (t = mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0)) == MAP_FAILED) {
		perror("gluewc-dim");
		return 1;
	}
	for (i = 0; i < gsize; i++)
		t[i] = t[gsize + i] = t[2 * gsize + i] = rampval(i, gsize, level);
	munmap(t, len);
	zwlr_gamma_control_v1_set_gamma(g, fd);
	close(fd);
	wl_display_roundtrip(dpy);
	if (failed) {
		fprintf(stderr, "gluewc-dim: %s rejected the gamma table\n", argv[1]);
		return 1;
	}
	if ((pf = fopen(pidf, "w"))) {
		fprintf(pf, "%d %g\n", (int)getpid(), level);
		fclose(pf);
	}
	printf("%s at %d%%, Ctrl+C restores\n", argv[1], (int)(level * 100 + 0.5));
	fflush(stdout);
	/* shortcut: exits when the output goes away, rerun after replugging */
	while (!failed && wl_display_dispatch(dpy) != -1);
	fprintf(stderr, "gluewc-dim: %s gone, gamma released\n", argv[1]);
	return 1;
}
