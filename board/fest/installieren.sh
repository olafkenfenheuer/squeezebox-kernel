#!/bin/bash
# installieren.sh IP [--wirklich | --entfernen] : legt den neuen Kernel im Flash des Radios ab, neben das alte System.
# Ohne --wirklich wird nur geprueft. Es kommen nur Dateien unter /etc/neu-kernel dazu; Original-Kernel, cramfs und
# Bootloader bleiben unveraendert.
cd "$(dirname "$0")/../.."; IP=$1 WAS=$2; r() { timeout 60 python3 ramboot/rr.py $IP run "$1"; }
[ -n "$IP" ] || { sed -n 2,4p "$0"; exit 1; }
if [ "$WAS" = --entfernen ]; then r 'rm -rf /etc/neu-kernel; sync; [ ! -e /etc/neu-kernel ] && echo entfernt'; exit; fi
M=fest/start.ko; [ -f $M ] || { echo "$M fehlt: erst bauen"; exit 1; }
o=$(r 'echo "K=$(uname -r)"; echo "MAC=$(cat /sys/class/net/eth1/address)"; echo "FREI=$(df -k /mnt/storage | tail -n 1 | tr -s " " | cut -d" " -f4)"; echo "ALT=$(ls -l /etc/neu-kernel/start.ko 2>/dev/null | tr -s " " | cut -d" " -f5)"; echo "HAKEN=$(grep -c neu-kernel.sh /etc/init.d/rcS.local)"')
w() { echo "$o" | sed -n "s/^$1=//p" | head -1; }
[ "$(w K)" = 2.6.26.8-rt16 ] || { echo "Nicht im alten System ($(w K))"; exit 1; }
MAC=$(w MAC); [[ $MAC =~ ^([0-9a-f]{2}:){5}[0-9a-f]{2}$ ]] || { echo "MAC unlesbar"; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
python3 -I board/fest/mac.py $M $MAC "$T/start.ko" || exit 1
md5sum < "$T/start.ko" | cut -d' ' -f1 > "$T/start.md5"
brauch=$(( $(stat -c %s $M) / 1024 )) frei=$(( $(w FREI) + $(w ALT | grep . || echo 0) / 1024 ))
echo "Kernel $brauch KB, frei $frei KB, Reserve fuer Player-Updates danach $((frei - brauch)) KB (noetig 1800), Aufruf in rcS.local: $(w HAKEN)"
[ $((frei - brauch)) -ge 1800 ] || { echo "Zu wenig Platz"; exit 1; }
[ "$(w HAKEN)" -ge 1 ] || { echo "Zuerst den Player mit dem neuen rcS.local installieren"; exit 1; }
[ "$WAS" = --wirklich ] || { echo "Nur geprueft, nichts geschrieben"; exit 0; }
r 'mkdir -p /etc/neu-kernel; touch /etc/neu-kernel/aus; rm -f /etc/neu-kernel/start.*'   # aus, bis alles stimmt
for f in "$T/start.ko" "$T/start.md5" ramboot/pmem board/fest/neu-kernel.sh; do
	timeout 120 python3 ramboot/rr.py $IP put "$f" /etc/neu-kernel/$(basename $f) || exit 1
done
r 'cd /etc/neu-kernel; chmod 755 pmem neu-kernel.sh; sync; [ "$(md5sum < start.ko | cut -d" " -f1)" = "$(cat start.md5)" ] && rm aus && printf "SBK0--------" | ./pmem w 0x7801c010 12 && sync && echo "installiert, wirkt ab dem naechsten Neustart"'
