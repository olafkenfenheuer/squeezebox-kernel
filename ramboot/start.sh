#!/bin/bash
# start.sh IP : laedt ramboot-go.ko, startet den Testkernel, wartet auf Rueckkehr, holt das Protokoll
cd "$(dirname "$0")"; IP=$1
timeout 60 python3 rr.py $IP put pmem /tmp/pmem && timeout 60 python3 rr.py $IP put ramboot-go.ko /tmp/go.ko || exit 1
timeout 30 python3 rr.py $IP run 'grep -q "^c0073fd4 T __get_free_pages" /proc/kallsyms && grep -q "^c002ce00 T setup_mm_for_reboot" /proc/kallsyms && grep -q "^c002e004 T cpu_arm926_proc_fin" /proc/kallsyms && grep -q "^c002e040 T cpu_arm926_reset" /proc/kallsyms || { echo ADRESSEN FALSCH; exit; }
/tmp/pmem fill 0x78014000 0x8004 5; [ $(wc -c < /etc/wpa_supplicant.conf) -lt 3584 ] && [ $(wc -c < /etc/.sendspin.json) -lt 512 ] || { echo ZU GROSS; exit; }; /tmp/pmem w 0x78012000 0xe00 < /etc/wpa_supplicant.conf; /tmp/pmem w 0x78012e00 0x200 < /etc/.sendspin.json; sync
(sleep 1; killall sendspin-radio.sh sendspin-radio; sleep 2; ifconfig eth1 down; ifconfig eth0 down; sync; sleep 1; insmod /tmp/go.ko; sleep 5; reboot) >/dev/null 2>&1 </dev/null & echo gestartet'
echo "$(date +%T) los"; sleep 12
for i in $(seq ${WARTEN:-60}); do ping -c1 -W1 $IP >/dev/null && timeout 10 python3 rr.py $IP run 'uname -r; uptime' 2>/dev/null | grep -A1 '^2.6.26' && break; sleep ${PAUSE:-1}; done; echo "$(date +%T)"
timeout 30 python3 rr.py $IP put pmem /tmp/pmem && timeout 30 python3 rr.py $IP run '/tmp/pmem r 0x78014000 0x8000' > iram.bin
timeout 30 python3 rr.py $IP run '/tmp/pmem fill 0x78012000 0x1000 1; /tmp/pmem r 0x7801c000 4 | hexdump -C | head -1'
python3 -I ../board/logdekode.py iram.bin > log-$(date +%H%M%S).txt; ls -t log-* | head -1
