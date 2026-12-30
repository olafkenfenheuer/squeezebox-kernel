/* fbtool muster            -> Testbild (Rahmen, Farbbalken, Graukeil) nach /dev/fb0
 * fbtool sende IP NAME     -> Bildspeicher an IP:8098 schicken
 * fbtool datei IP NAME F   -> Datei F (hoechstens 150 kB) schicken */
#include <arpa/inet.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
enum { W = 240, H = 320 };
static uint16_t p[W * H];
int main(int c, char **v) {
    int datei = c == 5, fd = open(datei ? v[4] : "/dev/fb0", datei ? O_RDONLY : O_RDWR); if (fd < 0) { perror("fb0"); return 1; }
    if (c == 2) {
        static const uint16_t f[8] = {0xffff, 0xffe0, 0x07ff, 0x07e0, 0xf81f, 0xf800, 0x001f, 0};
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
            int g = x * 32 / W; uint16_t q = y < 200 ? f[x * 8 / W] : (g << 11 | g << 6 | g);
            if (!x || !y || x == W - 1 || y == H - 1) q = 0xf800;
            p[y * W + x] = q; }
        return write(fd, p, sizeof p) != sizeof p;
    }
    ssize_t len = read(fd, p, sizeof p); if ((c != 4 && !datei) || len < 0) { perror("lesen"); return 1; }
    struct sockaddr_in a = {.sin_family = AF_INET, .sin_port = htons(8098)}; inet_pton(AF_INET, v[2], &a.sin_addr);
    int s = socket(AF_INET, SOCK_STREAM, 0); if (connect(s, (void *)&a, sizeof a)) { perror("connect"); return 1; }
    dprintf(s, "%s\n", v[3]);
    for (ssize_t n = 0; n < len;) { ssize_t r = write(s, (char *)p + n, len - n); if (r <= 0) return 1; n += r; }
    return 0;
}
