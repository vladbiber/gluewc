/* viture-3d [toggle|on|off|status] - switch VITURE glasses between 2D and 3D
 * SBS over USB, like holding their mode button.  Needs libglasses.so from
 * XRLinuxDriver.  Exit 0 on success, 1 on error, 2 if no glasses.
 * cc -O2 -o ~/.local/bin/viture-3d tools/viture-3d.c -L$L -lglasses -Wl,-rpath,$L
 *   with L=~/.local/share/xr_driver/lib */
#include <stdio.h>
#include <string.h>

typedef void *XRDeviceProviderHandle;
XRDeviceProviderHandle xr_device_provider_create(int product_id);
int xr_device_provider_initialize(XRDeviceProviderHandle h, const char *cfg, const char *cache);
int xr_device_provider_start(XRDeviceProviderHandle h);
int xr_device_provider_stop(XRDeviceProviderHandle h);
int xr_device_provider_shutdown(XRDeviceProviderHandle h);
void xr_device_provider_destroy(XRDeviceProviderHandle h);
int xr_device_provider_is_product_id_valid(int product_id);
int xr_device_provider_get_display_mode(XRDeviceProviderHandle h);
int xr_device_provider_set_display_mode(XRDeviceProviderHandle h, int mode);
void xr_device_provider_set_log_level(int level);

#define MODE_2D 0x34 /* 1920x1080@120, 0x31 is the 60 Hz fallback */
#define MODE_3D 0x32 /* 3840x1080@60 SBS */

static int
productid(void)
{
	FILE *f;
	char p[128];
	unsigned v, pid;
	int i, j;

	for (i = 1; i < 16; i++)
		for (j = 1; j < 16; j++) {
			snprintf(p, sizeof p, "/sys/bus/usb/devices/%d-%d/uevent", i, j);
			if (!(f = fopen(p, "r")))
				continue;
			while (fgets(p, sizeof p, f))
				if (sscanf(p, "PRODUCT=%x/%x/", &v, &pid) == 2 && v == 0x35ca
						&& xr_device_provider_is_product_id_valid(pid)) {
					fclose(f);
					return pid;
				}
			fclose(f);
		}
	return -1;
}

static int
is3d(int mode)
{
	return mode == 0x32 || mode == 0x35 || mode == 0x42 || mode == 0x45;
}

int
main(int argc, char *argv[])
{
	const char *cmd = argc > 1 ? argv[1] : "toggle";
	XRDeviceProviderHandle h;
	int pid, mode, want, rc = 1;

	xr_device_provider_set_log_level(0);
	if ((pid = productid()) < 0) {
		fprintf(stderr, "viture-3d: no VITURE glasses\n");
		return 2;
	}
	if (!(h = xr_device_provider_create(pid)))
		return 1;
	if (xr_device_provider_initialize(h, NULL, NULL) || xr_device_provider_start(h)) {
		fprintf(stderr, "viture-3d: cannot open the glasses\n");
		goto out;
	}
	if ((mode = xr_device_provider_get_display_mode(h)) < 0) {
		fprintf(stderr, "viture-3d: cannot read the mode (%d)\n", mode);
		goto stop;
	}
	if (!strcmp(cmd, "status")) {
		printf("%s 0x%02x\n", is3d(mode) ? "3d" : "2d", mode);
		rc = 0;
		goto stop;
	}
	want = !strcmp(cmd, "on") ? 1 : !strcmp(cmd, "off") ? 0 : !is3d(mode);
	if (want == is3d(mode))
		rc = 0;
	else if ((rc = xr_device_provider_set_display_mode(h, want ? MODE_3D : MODE_2D))
			&& (want || (rc = xr_device_provider_set_display_mode(h, 0x31))))
		fprintf(stderr, "viture-3d: the glasses refused (%d)\n", rc);
	rc = rc != 0;
stop:
	xr_device_provider_stop(h);
	xr_device_provider_shutdown(h);
out:
	xr_device_provider_destroy(h);
	return rc;
}
