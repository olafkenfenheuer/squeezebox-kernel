#!/bin/sh
# Laeuft beim Start des alten Systems (aus rcS.local) und startet den neuen Kernel aus dem RAM.
# Rueckfall: Ein Zaehler im internen Speicher ueberlebt Neustarts, aber keinen Stromausfall. Er wird vor jedem
# Versuch erhoeht, das neue System setzt ihn nach 3 Minuten fehlerfreiem Betrieb auf 0. Nach 3 Fehlversuchen
# bleibt das Radio im alten System, bis es stromlos war. Abschalten: touch /etc/neu-kernel/aus
V=${V:-/etc/neu-kernel} PROT=${PROT:-/etc/sendspin-ereignisse.log} SYM=${SYM:-/proc/kallsyms} Z=0x7801c010
# Das zuletzt geschriebene Wort geht bei einem Neustart verloren, deshalb immer zwei Fuellworte hinterher
setze() { printf "SBK$1--------" | $V/pmem w $Z 12; }
ev() { echo "$(date '+%Y-%m-%d %H:%M:%S') Neuer Kernel: $*" >> $PROT; }
[ "$(uname -r)" = 2.6.26.8-rt16 ] || exit 0
[ -f $V/start.ko ] && [ -x $V/pmem ] && [ ! -f $V/aus ] || exit 0
n=$($V/pmem r $Z 4 | tr -cd 'SBK0-9')
case "$n" in SBK[0-9]) n=${n#SBK};; *) n=0;; esac
if [ $n -ge 3 ]; then
	[ $n = 3 ] && ev "3 Versuche ohne Erfolg, bleibe im alten System" && setze 4
	exit 0
fi
# Das Modul springt feste Adressen an: nur im bekannten Kernel laden
for a in "c0073fd4 T __get_free_pages" "c0073614 T free_pages" "c002ce00 T setup_mm_for_reboot" \
	"c002e004 T cpu_arm926_proc_fin" "c002e040 T cpu_arm926_reset"; do
	grep -q "^$a" $SYM || { ev "unbekannter Kernel ($a)"; exit 0; }
done
[ "$(md5sum < $V/start.ko | cut -d' ' -f1)" = "$(cat $V/start.md5)" ] || { ev "Datei beschaedigt"; exit 0; }
setze $((n + 1))
[ "$($V/pmem r $Z 4)" = SBK$((n + 1)) ] || { ev "Zaehler nicht beschreibbar"; exit 0; }
[ $n -gt 0 ] && ev "Versuch $((n + 1))"
killall wpa_cli wpa_supplicant udhcpc 2>/dev/null
ifconfig eth1 down; ifconfig eth0 down; sync; sleep 1
insmod $V/start.ko
# nur bei einem Fehler geht es hier weiter: neu starten, der Zaehler begrenzt die Versuche
ev "Modul nicht gestartet"; sync; reboot; sleep 60
