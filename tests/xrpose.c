/* xrpose FILE - stands in for XRLinuxDriver: publishes a head pose in the
 * same SysV segments, turning the head to the yaw in degrees read from FILE
 * ("off" sets the driver's disabled flag). Removes the segments on SIGTERM. */
#include <math.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/ipc.h>
#include <sys/shm.h>

static const char *names[] = {"pose_orientation", "disabled"};
static int ids[2];
static volatile sig_atomic_t quit;

static void *
seg(int i, size_t size)
{
	char path[64];
	void *p;

	snprintf(path, sizeof path, "/tmp/shader_runtime_%s", names[i]);
	close(open(path, O_CREAT, 0600));
	if ((ids[i] = shmget(ftok(path, 0), size, 0600 | IPC_CREAT)) == -1
			|| (p = shmat(ids[i], NULL, 0)) == (void *)-1)
		return NULL;
	return p;
}

static void
onterm(int sig)
{
	(void)sig;
	quit = 1;
}

int
main(int argc, char **argv)
{
	float *pose, yaw = 0, t = 0;
	unsigned char *off;
	char line[32], path[64];
	FILE *f;
	int i;

	if (argc < 2 || !(pose = seg(0, 16 * sizeof(float))) || !(off = seg(1, 1)))
		return 1;
	signal(SIGTERM, onterm);
	signal(SIGINT, onterm);
	while (!quit) {
		*off = 0;
		if ((f = fopen(argv[1], "r"))) {
			if (fgets(line, sizeof line, f) && !(*off = !strncmp(line, "off", 3)))
				yaw = strtof(line, NULL);
			fclose(f);
		}
		memset(pose, 0, 16 * sizeof(float));
		/* NWU, rotation about up: positive yaw turns the head left */
		pose[2] = sinf(yaw * 3.14159265f / 360);
		pose[3] = cosf(yaw * 3.14159265f / 360);
		pose[12] = t += 5;
		usleep(5000);
	}
	for (i = 0; i < 2; i++) {
		shmctl(ids[i], IPC_RMID, NULL);
		snprintf(path, sizeof path, "/tmp/shader_runtime_%s", names[i]);
		unlink(path);
	}
	return 0;
}
