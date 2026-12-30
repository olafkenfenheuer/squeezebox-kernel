/* pmem r ADDR LEN      -> rohe Bytes nach stdout
 * pmem fill ADDR LEN S -> Muster schreiben (32 Bit, Startwert S)
 * pmem check ADDR LEN S-> Muster pruefen, je 4K-Seite
 * pmem w ADDR LEN      -> LEN Bytes von stdin schreiben (Rest 0)
 * pmem w16 ADDR WERT   -> ein 16-Bit-Register schreiben
 * pmem set ADDR UND ODER -> 32-Bit-Register: (alt & UND) | ODER */
#define _FILE_OFFSET_BITS 64
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
int main(int c, char **v) {
    if (c < 4) return 2;
    uint32_t a = strtoul(v[2], 0, 0), n = strtoul(v[3], 0, 0), s = c > 4 ? strtoul(v[4], 0, 0) : 0;
    uint32_t val = n; int w16 = !strcmp(v[1], "w16"); if (w16) n = 2;
    int set = !strcmp(v[1], "set"); if (set) n = 4;
    uint32_t base = a & ~4095u, off = a - base, len = (off + n + 4095) & ~4095u;
    int fd = open("/dev/mem", O_RDWR | O_SYNC); if (fd < 0) { perror("/dev/mem"); return 1; }
    volatile uint8_t *m = mmap(0, len, PROT_READ | PROT_WRITE, MAP_SHARED, fd, base);
    if (m == MAP_FAILED) { perror("mmap"); return 1; }
    volatile uint32_t *p = (volatile uint32_t *)(m + (off & ~3u));
    if (w16) { *(volatile uint16_t *)(m + off) = val; return 0; }
    if (set) { *p = (*p & val) | s; return 0; }
    if (!strcmp(v[1], "r")) for (uint32_t i = 0; i < n / 4; i++) { uint32_t x = p[i]; fwrite(&x, 4, 1, stdout); }
    else if (!strcmp(v[1], "w")) for (uint32_t i = 0; i < n / 4; i++) { uint32_t x = 0; fread(&x, 1, 4, stdin); p[i] = x; }
    else if (!strcmp(v[1], "fill")) for (uint32_t i = 0; i < n / 4; i++) p[i] = (s + i) * 2654435761u;
    else if (!strcmp(v[1], "check")) for (uint32_t g = 0; g < n; g += 4096) {
        int bad = 0; for (uint32_t i = g / 4; i < (g + 4096) / 4 && i < n / 4; i++) bad += p[i] != (s + i) * 2654435761u;
        printf("%08x %s %d\n", a + g, bad ? "FALSCH" : "ok", bad); }
    return 0;
}
