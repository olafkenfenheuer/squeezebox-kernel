/* tonprobe SEKUNDEN PEGEL [PERIODE PERIODEN BLOCK DELAY] : links 3000 Hz, rechts 250 Hz, dazu Unterlaeufe des SSI1 mit Zeitstempel.
 * Tauschen die Kanaele, spielt der Tieftoener (rechts) den hohen Ton: mit dem Mikrofon sofort zu sehen. */
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <poll.h>
#include <sound/asound.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
static void ival(struct snd_pcm_hw_params *p, int k, unsigned v) {
    struct snd_interval *i = &p->intervals[k - SNDRV_PCM_HW_PARAM_FIRST_INTERVAL]; i->min = i->max = v; i->integer = 1; }
static void mask(struct snd_pcm_hw_params *p, int k, unsigned v) {
    struct snd_mask *m = &p->masks[k - SNDRV_PCM_HW_PARAM_FIRST_MASK]; memset(m, 0, sizeof *m); m->bits[v >> 5] = 1u << (v & 31); }
static double jetzt(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
int main(int c, char **v) {
    int sek = c > 1 ? atoi(v[1]) : 10, peg = c > 2 ? atoi(v[2]) : 1500, per = c > 3 ? atoi(v[3]) : 256, pers = c > 4 ? atoi(v[4]) : 48;
    int blk = c > 5 ? atoi(v[5]) : 0, del = c > 6 ? atoi(v[6]) : 0;
    int fd = open("/dev/snd/pcmC0D0p", O_RDWR | O_NONBLOCK); if (fd < 0) { perror("pcm"); return 1; }
    struct snd_pcm_hw_params p; memset(&p, 0, sizeof p);
    memset(p.masks, 0xff, sizeof p.masks); for (unsigned i = 0; i < sizeof p.intervals / sizeof *p.intervals; i++) p.intervals[i].max = ~0u;
    p.rmask = p.info = ~0u;
    mask(&p, SNDRV_PCM_HW_PARAM_ACCESS, SNDRV_PCM_ACCESS_RW_INTERLEAVED); mask(&p, SNDRV_PCM_HW_PARAM_FORMAT, SNDRV_PCM_FORMAT_S16_LE);
    mask(&p, SNDRV_PCM_HW_PARAM_SUBFORMAT, SNDRV_PCM_SUBFORMAT_STD); ival(&p, SNDRV_PCM_HW_PARAM_CHANNELS, 2);
    ival(&p, SNDRV_PCM_HW_PARAM_RATE, 44100); ival(&p, SNDRV_PCM_HW_PARAM_PERIOD_SIZE, per); ival(&p, SNDRV_PCM_HW_PARAM_PERIODS, pers);
    if (ioctl(fd, SNDRV_PCM_IOCTL_HW_PARAMS, &p) < 0 || ioctl(fd, SNDRV_PCM_IOCTL_PREPARE) < 0) { perror("setup"); return 1; }
    static int16_t t[44100 * 2]; for (int i = 0; i < 44100; i++) { t[2 * i] = peg * sin(2 * M_PI * 3000 * i / 44100.); t[2 * i + 1] = peg * sin(2 * M_PI * 250 * i / 44100.); }
    int m = open("/dev/mem", O_RDWR | O_SYNC); volatile uint32_t *r = mmap(0, 4096, PROT_READ | PROT_WRITE, MAP_SHARED, m, 0x50034000);
    if (r == MAP_FAILED) { perror("mem"); return 1; }
    if (blk) {                                /* wie der Player: grosse Bloecke blockierend schreiben, danach DELAY */
        fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) & ~O_NONBLOCK);
        if (!fork()) {
            double a = jetzt(); unsigned q = 0;
            while (jetzt() - a < sek) {
                static int16_t b[2 * 8192]; for (int i = 0; i < blk; i++) { b[2 * i] = t[2 * ((q + i) % 44100)]; b[2 * i + 1] = t[2 * ((q + i) % 44100) + 1]; }
                struct snd_xferi x = { 0, b, blk }; if (ioctl(fd, SNDRV_PCM_IOCTL_WRITEI_FRAMES, &x) < 0) ioctl(fd, SNDRV_PCM_IOCTL_PREPARE); else q = (q + x.result) % 44100;
                snd_pcm_sframes_t d; if (del) ioctl(fd, SNDRV_PCM_IOCTL_DELAY, &d);
            }
            _exit(0);
        }
    }
    double a = jetzt(); unsigned pos = 0, xrun = 0, tue = 0, leer = 0, n = 0;
    while (jetzt() - a < sek) {
        struct snd_xferi x = { 0, t + 2 * pos, 256 }; if (pos + 256 > 44100) x.frames = 44100 - pos;
        if (blk) usleep(4000); else if (ioctl(fd, SNDRV_PCM_IOCTL_WRITEI_FRAMES, &x) < 0) { if (errno == EPIPE) { xrun++; ioctl(fd, SNDRV_PCM_IOCTL_PREPARE); } }
        else pos = (pos + x.result) % 44100;
        if (r[4] & 1) {                       /* SCR.SSIEN: nur anfassen, wenn der Takt laeuft */
            n++; unsigned f = (r[11] >> 8) & 15; leer += f < 3;
            if (r[5] & 0x100) { r[5] = 0x100; if (jetzt() - a > 0.1 && tue++ < 40) printf("%.3f ", jetzt() - a); }
        }
        if (!blk) { struct pollfd pf = { fd, POLLOUT, 0 }; poll(&pf, 1, 4); }
    }
    printf("\n%d s: %u Unterlaeufe, %u xrun, FIFO fast leer %u von %u, SIER %08x SFCSR %08x\n", sek, tue, xrun, leer, n, r[6], r[11]);
    return 0;
}
