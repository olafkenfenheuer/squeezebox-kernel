#!/bin/sh
# Bedient den Watchdog, solange Player und WLAN-Geraet da sind. Nach 3 Minuten gilt der Start als gelungen
# (Zaehler 0, siehe neu-kernel.sh). Fehlt eines von beiden 10 Minuten lang, startet das Radio neu.
# Ein fehlendes Netz zaehlt nicht: dafuer kann der Kernel nichts.
P=${P:-pmem} NETZ=${NETZ:-/sys/class/net/eth1} T=${T:-15}
n=0 schlecht=0 gut=
while [ $schlecht -lt 40 ]; do
	$P w16 0x53fdc002 0x5555; $P w16 0x53fdc002 0xaaaa
	sleep $T; n=$((n + 1))
	if pidof sendspin-radio >/dev/null && [ -d $NETZ ]; then
		schlecht=0
		[ -z "$gut" ] && [ $n -ge 12 ] && gut=1 && printf 'SBK0--------' | $P w 0x7801c010 12
	else
		schlecht=$((schlecht + 1))
	fi
done
echo "Player oder WLAN fehlt seit 10 Minuten, starte neu" > /dev/kmsg; sync
