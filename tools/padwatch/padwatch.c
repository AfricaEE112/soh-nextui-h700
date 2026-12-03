/* padwatch: hang-proof quit for a pak.
 *
 *   padwatch <pid>
 *
 * Watches every input device for Select+Start held together for 2 seconds and then ends <pid>
 * (SIGTERM, then SIGKILL after 3 s). The game has its own, quicker Select+Start quit; this one
 * only matters when the game itself has stopped responding. Exits when <pid> is gone.
 */
#include <dirent.h>
#include <fcntl.h>
#include <linux/input.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>

#define MAX_DEV 16
#define HOLD_MS 2000

static long now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000L + ts.tv_nsec / 1000000L;
}

/* H700 NextUI pads report Select/Start as 310/311; standard pads as BTN_SELECT/BTN_START */
static int is_select(int code) { return code == 310 || code == BTN_SELECT; }
static int is_start(int code) { return code == 311 || code == BTN_START; }

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "usage: %s <pid>\n", argv[0]);
        return 2;
    }
    pid_t target = (pid_t)atoi(argv[1]);
    struct pollfd pfd[MAX_DEV];
    int n = 0;
    for (int i = 0; i < 32 && n < MAX_DEV; i++) {
        char path[64];
        snprintf(path, sizeof(path), "/dev/input/event%d", i);
        int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) continue;
        unsigned long keys[(KEY_MAX + 1) / (8 * sizeof(long)) + 1] = {0};
        ioctl(fd, EVIOCGBIT(EV_KEY, sizeof(keys)), keys);
#define HAS(k) ((keys[(k) / (8 * sizeof(long))] >> ((k) % (8 * sizeof(long)))) & 1)
        if (HAS(310) || HAS(311) || HAS(BTN_SELECT) || HAS(BTN_START)) {
            pfd[n].fd = fd;
            pfd[n].events = POLLIN;
            n++;
        } else {
            close(fd);
        }
    }
    printf("padwatch: watching %d input device(s) for pid %d\n", n, (int)target);
    fflush(stdout);

    int sel = 0, sta = 0;
    long since = 0;
    while (kill(target, 0) == 0) {
        poll(pfd, n, 250);
        for (int i = 0; i < n; i++) {
            struct input_event ev[32];
            ssize_t r;
            while ((r = read(pfd[i].fd, ev, sizeof(ev))) > 0) {
                for (int k = 0; k < (int)(r / sizeof(ev[0])); k++) {
                    if (ev[k].type != EV_KEY) continue;
                    if (is_select(ev[k].code)) sel = ev[k].value != 0;
                    if (is_start(ev[k].code)) sta = ev[k].value != 0;
                }
            }
        }
        if (sel && sta) {
            if (since == 0) since = now_ms();
            if (now_ms() - since >= HOLD_MS) {
                printf("padwatch: Select+Start held, ending pid %d\n", (int)target);
                fflush(stdout);
                kill(target, SIGTERM);
                for (int t = 0; t < 30 && kill(target, 0) == 0; t++) usleep(100000);
                if (kill(target, 0) == 0) kill(target, SIGKILL);
                return 0;
            }
        } else {
            since = 0;
        }
    }
    return 0;
}
