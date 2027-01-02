#!/bin/sh
# Laeuft auf dem Radio (aus zurueckspielen.sh): GROESSE MD5 [--wirklich]
exec 2>&1; G=$1 M=$2; PATH=/usr/sbin:/usr/bin:/sbin:/bin
echo "$(uname -r), Volume $(cat /sys/class/ubi/ubi0_5/name)"
[ -c /dev/ubi0_5 ] || mknod /dev/ubi0_5 c $(tr : " " < /sys/class/ubi/ubi0_5/dev)   # fehlt je nach udev-Cache
dd if=/dev/ubi0_5 bs=$G count=1 2>/dev/null > /tmp/z.gz
[ "$(md5sum < /tmp/z.gz | cut -d" " -f1)" = "$M" ] || { echo "SICHERUNG UNLESBAR"; rm -f /tmp/z.gz; exit 1; }
echo "Sicherung lesbar, $(gzip -dc /tmp/z.gz | tar t | wc -l) Eintraege"
[ "$3" = --wirklich ] || { rm -f /tmp/z.gz; echo "nur geprueft"; exit 0; }
[ "$(uname -r)" = 2.6.26.8-rt16 ] || { echo "nur im alten Kernel"; exit 1; }
# Ueber den RAM: vorhandene .wh-Dateien (unionfs) lassen sich nicht ueberschreiben, die Logitech-Oberflaeche bleibt
rm -rf /tmp/p; mkdir /tmp/p && cd /tmp/p && gzip -dc /tmp/z.gz | tar x || { echo "Auspacken fehlgeschlagen"; exit 1; }
rm -f /tmp/z.gz; rm -rf etc/squeezeplay; find . -name ".wh*" -type f | xargs rm -f
# /mnt/storage zeigt hier durch unionfs, Schreiben landete eine Ebene zu tief: den Bereich direkt einbinden
R=/tmp/r; mkdir -p $R; mount -t ubifs -o noatime ubi0:ubifs $R || { echo "Einbinden fehlgeschlagen"; exit 1; }
[ -f $R/etc/squeezeos.version ] || { echo "unerwarteter Inhalt"; umount $R; exit 1; }
[ -f $R/mnt/storage/etc/sendspin-url ] && rm -rf $R/mnt && echo "falsche Kopie entfernt"
cp -a . $R/ || { echo "Kopieren fehlgeschlagen"; exit 1; }
sync; for f in $(find . -type f); do
	[ "$(md5sum < $f)" = "$(md5sum < $R/$f)" ] || { echo "ABWEICHUNG $f"; exit 1; }
done; echo "$(find . -type f | wc -l) Dateien gleich"
cd / && rm -rf /tmp/p; cd $R/etc/neu-kernel && [ "$(md5sum < start.ko | cut -d" " -f1)" = "$(cat start.md5)" ] &&
	printf "SBK0--------" | ./pmem w 0x7801c010 12 && { sync; echo "zurueckgespielt, Neustart"; (sleep 1; reboot) >/dev/null 2>&1 </dev/null & }
