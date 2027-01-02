#!/bin/bash
# Packt fest/start.ko (gebaut mit FEST=schreiben) als Release in dist/. Laeuft im Container sbkernel unter /w.
# Enthaelt nur eigene und freie Software; die WLAN-Firmware holt das Radio beim Start aus seinem eigenen System.
set -e; cd /w; D=dist/squeezebox-kernel; rm -rf dist; mkdir -p $D/licenses
cp fest/start.ko ramboot/pmem board/fest/neu-kernel.sh README.md README.de.md LICENSE $D/
cp linux-6.18.71/COPYING $D/licenses/linux-COPYING; cp linux-6.18.71/LICENSES/preferred/GPL-2.0 $D/licenses/
tar xOf quellen/busybox-1.36.1.tar.bz2 busybox-1.36.1/LICENSE > $D/licenses/busybox-LICENSE
tar xOf quellen/wpa_supplicant-2.11.tar.gz wpa_supplicant-2.11/COPYING > $D/licenses/wpa_supplicant-COPYING
cp /usr/share/doc/libc6-dev-armel-cross/copyright $D/licenses/glibc-copyright; cp /usr/share/common-licenses/LGPL-2.1 $D/licenses/
cat > $D/SOURCES <<X
Linux 6.18.71      https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.71.tar.xz, changes in board/ of this project
busybox 1.36.1     https://busybox.net/downloads/busybox-1.36.1.tar.bz2, configuration in board/busybox.config
wpa_supplicant 2.11  https://w1.fi/releases/wpa_supplicant-2.11.tar.gz
glibc (static)     Debian package $(dpkg-query -W -f '${Package} ${Version}' libc6-dev-armel-cross), source: https://snapshot.debian.org
Own programs and build scripts: https://github.com/olafkenfenheuer/squeezebox-kernel
The sources of busybox and wpa_supplicant are attached to the release as well.
X
# nichts Privates und keine Atheros-Datei ausliefern
if grep -rqaE "/home/|192\.168\.12[0-9]\.|kenfenheuer\.net" $D; then echo "Private Daten"; exit 1; fi
python3 - $D/start.ko initrd/radiotest.cpio <<'X'
import glob, sys
for p in sys.argv[1:]:
    b = open(p, 'rb').read()
    for f in glob.glob('/w/fwroot/lib/atheros*/*'):
        d = open(f, 'rb').read()
        if any(len(set(d[i:i+32])) > 8 and d[i:i+32] in b for i in range(0, len(d), max(32, len(d)//64))): sys.exit(f'{f} steckt in {p}')
    if p.endswith('.ko') and (b.count(b'ath6kl_core.mac=00:04:20:00:00:00') != 1 or b'mxc_nand.readonly=1' in b): sys.exit('falsche Variante')
X
grep -q SCHREIBEN=1 <(cpio -i --to-stdout --quiet einstellungen < initrd/radiotest.cpio) || { echo "nicht die schreibende Variante"; exit 1; }
cp quellen/busybox-1.36.1.tar.bz2 quellen/wpa_supplicant-2.11.tar.gz dist/
tar --owner=0 --group=0 -czf dist/squeezebox-kernel.tar.gz -C dist squeezebox-kernel; (cd dist; sha256sum squeezebox-kernel.tar.gz > squeezebox-kernel.tar.gz.sha256); ls -l dist
