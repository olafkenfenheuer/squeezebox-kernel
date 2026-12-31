/* mii: liest die 32 Register des Netzwerkchips an eth0 ueber den Kernel; mii w REG WERT schreibt eins */
#include <net/if.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
int main(int c, char **v) {
    struct ifreq r; memset(&r, 0, sizeof r); strcpy(r.ifr_name, "eth0");
    uint16_t *d = (uint16_t *)&r.ifr_data; int s = socket(AF_INET, SOCK_DGRAM, 0);
    if (ioctl(s, 0x8947, &r) < 0) { perror("SIOCGMIIPHY"); d[0] = 1; } else printf("phy %d\n", d[0]);
    if (c == 4) { d[1] = strtoul(v[2], 0, 0); d[2] = strtoul(v[3], 0, 0); if (ioctl(s, 0x8949, &r) < 0) perror("SIOCSMIIREG"); return 0; }
    for (int i = 0; i < 32; i++) { d[1] = i; if (ioctl(s, 0x8948, &r) < 0) { perror("SIOCGMIIREG"); return 1; } printf("%02d:%04x%s", i, d[3], i % 8 == 7 ? "\n" : " "); }
}
