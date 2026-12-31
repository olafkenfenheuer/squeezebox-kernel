/* ssiwacht SEKUNDEN : beobachtet SSI1 bei laufender Wiedergabe, Zeitpunkte der FIFO-Unterlaeufe (Sekunden, CLOCK_MONOTONIC) */
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
static double jetzt(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
int main(int c, char **v) {
    int m = open("/dev/mem", O_RDWR | O_SYNC); volatile uint32_t *r = mmap(0, 4096, PROT_READ | PROT_WRITE, MAP_SHARED, m, 0x50034000);
    if (r == MAP_FAILED) return 1;
    double a = jetzt(), l = a, luecke = 0; int s = c > 1 ? atoi(v[1]) : 10; unsigned n = 0, k = 0, h[16] = { 0 }, stopp = 0;
    r[5] = 0x100;
    while (l - a < s) {
        usleep(1000); double j = jetzt(); if (j - l > luecke) luecke = j - l; l = j;
        if (!(r[4] & 1)) { stopp++; continue; }
        k++; h[(r[11] >> 8) & 15]++;
        if (r[5] & 0x100) { r[5] = 0x100; if (n++ < 80) printf("%.3f ", j); }
    }
    printf("\n%u Unterlaeufe in %d s, %u Proben, %u bei Stopp, laengste Pause %.0f ms, FIFO", n, s, k, stopp, luecke * 1000);
    for (int i = 0; i < 16; i++) printf(" %u", h[i]); puts(""); return 0;
}
