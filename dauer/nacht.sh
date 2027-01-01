#!/bin/sh
# Nachtlauf unter dem Testkernel: Player + Display ohne Ton, jede Minute 2 MB, je Stunde 5 min Musik-Datenrate.
# LAUT=1: Musik ueber den Lautsprecher, zaehlt Minuten mit Unterlauf des Tonanschlusses. Vorzeitiges Ende: Phase "stop".
# Ohne Netz: Zustand sichern, erst neu verbinden (A), dann WLAN-Chip neu starten (B). Klappt nichts: zurueck ins alte System.
. /etc/dauer.conf; gw=$1; ENDE=${NACHT:-57000}; IP=${PC#http://}; IP=${IP%%:*}; W="wpa_cli -p/var/run/wpa_supplicant -ieth1"
echo 2 > /proc/cpu/alignment; mount -t debugfs d /sys/kernel/debug 2>/dev/null
up() { cut -d. -f1 /proc/uptime; }
frist() { s=$1; shift; "$@" & p=$!; ( sleep $s; kill $p ) >/dev/null 2>&1 & k=$!; wait $p; r=$?; kill $k 2>/dev/null; return $r; }
senden() {
	while [ -s /tmp/offen ]; do
		frist 10 wget -q -O /dev/null "$PC/log?$(head -n 1 /tmp/offen)" 2>/dev/null || return 1
		tail -n +2 /tmp/offen > /tmp/offen2; mv /tmp/offen2 /tmp/offen
	done
}
merke() { echo "$(up)s $*" | cut -c1-330 | tr ' ' '+' | tr -d '#&?%"' >> /tmp/offen; echo "NACHT: $(up)s $*" | cut -c1-200 > /dev/kmsg; }
melde() { merke "$@"; senden; }
geheim() { sed -e "s/SSID='[^']*'/SSID=***/g" -e 's/ssid=.*/ssid=***/'; }
cpu() { awk '/^cpu /{print $2+$3+$4+$6+$7+$8, $2+$3+$4+$5+$6+$7+$8}' /proc/stat; }
netz() { ping -c 1 $gw >/dev/null 2>&1 || ping -c 2 $gw >/dev/null 2>&1; }
stopp() { for q in /proc/[0-9]*; do case " $* " in *" $(cat $q/comm 2>/dev/null) "*) kill ${q#/proc/} 2>/dev/null;; esac; done; }   # kein killall im Mini-System
dhcp() { stopp udhcpc; udhcpc -i eth1 -b -t 4 -T 2 -s /etc/dhcp.sh >/dev/null 2>&1; }
warte_netz() { i=0; while [ $i -lt $1 ]; do netz && return 0; sleep 3; i=$((i+3)); done; return 1; }
zustand() {
	$W status 2>&1 | grep wpa_state | while read l; do merke "Z $l"; done; merke "Z funk $(tail -n 1 /proc/net/wireless)"
	merke "Z irq $(grep mmc /proc/interrupts | tr -s ' ')"; tail -n 4 /tmp/w.log | geheim | while read l; do merke "Z wpa $l"; done
	dmesg | grep -v "NACHT:\|TEST:" | tail -n 8 | cut -c1-150 | while read l; do merke "Z kern $l"; done
	$W scan >/dev/null 2>&1; sleep 8; merke "Z gesehene Netze: $($W scan_results 2>/dev/null | tail -n +2 | wc -l)"
}
chip_neu() {
	D=/sys/bus/platform/drivers/sdhci-esdhc-imx; stopp wpa_supplicant udhcpc; sleep 2; ifconfig eth1 down 2>/dev/null
	echo 53fb4000.mmc > $D/unbind; sleep 2; echo 53fb4000.mmc > $D/bind
	j=0; while [ ! -d /sys/class/net/wlan0 ] && [ $j -lt 20 ]; do sleep 1; j=$((j+1)); done; [ -d /sys/class/net/wlan0 ] || { merke "B wlan0 fehlt"; return 1; }
	sleep 1; ifconfig wlan0 down; ip link set wlan0 name eth1; ifconfig eth1 up
	wpa_supplicant -Dwext -ieth1 -c/tmp/w.conf > /tmp/w.log 2>&1 &
	i=0; while [ $i -lt 20 ]; do $W status 2>/dev/null | grep -q "wpa_state=COMPLETED" && break; sleep 1; i=$((i+1)); done
	[ $i -lt 20 ] || return 1; dhcp; warte_netz 30
}
reparatur() {
	haenger=$((haenger+1)); t0=$(up); merke "HAENGER $haenger beginnt"; zustand
	netz && { melde "HAENGER $haenger von selbst vorbei nach $(( $(up)-t0 ))s"; return 0; }
	$W reassociate >/dev/null 2>&1
	warte_netz 60 && { melde "HAENGER $haenger behoben durch A (neu verbinden) nach $(( $(up)-t0 ))s"; return 0; }
	for v in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
		merke "B Versuch $v"; chip_neu && { melde "HAENGER $haenger behoben durch B (Chip-Neustart $v) nach $(( $(up)-t0 ))s"; return 0; }
		dmesg | grep -v "NACHT:\|TEST:" | tail -n 5 | cut -c1-150 | while read l; do merke "B kern $l"; done; [ $v -lt 8 ] && sleep 10 || sleep 120
	done
	merke "HAENGER $haenger NICHT behoben, zurueck ins alte System"; return 1
}
amp() { pmem r 0x53fcc000 4 | hexdump -v -e '1/4 "%08x"'; }
amp_ist_an() { case $(amp) in [159d]*) return 0;; esac; return 1; }   # Bit 28 an, Bit 29 aus
# Endstufe und Kopfhoererbuchse schaltet der Kernel; hier nur pruefen
kopfhoerer() { amixer cget iface=CARD,name='Headphone Jack' 2>/dev/null | grep -q "values=on"; }
buchse() { kh=; while :; do if kopfhoerer; then k=an; else k=aus; fi
	if [ "$k" != "$kh" ]; then kh=$k; sleep 1; merke "KOPFHOERER $k, gpio $(amp)"; fi; sleep 2; done; }
spielt() { case $(grep '^10' /sys/kernel/debug/regmap/50034000.ssi/registers) in *[13579bdf]) return 0;; esac; return 1; }
# Das Unterlauf-Bit bleibt stehen, bis es geloescht wird: einmal je Runde lesen reicht. Start/Ende eines Titels zaehlt mit.
ton() {
	if ! spielt; then stumm=$((stumm+1)); frisch=1; return; fi
	v=$(pmem r 0x50034014 4 | hexdump -v -e '1/4 "%08x"'); pmem set 0x50034014 0 0x300
	if [ "$frisch" = 1 ]; then frisch=0; else gespielt=$((gespielt+1)); case $v in *[13579bdf]??) luecken=$((luecken+1));; esac; fi
	[ -n "$LAUT" ] && [ ! -e /tmp/leise ] && ! amp_ist_an && ! kopfhoerer && { ampneu=$((ampneu+1)); merke "VERSTAERKER aus trotz Musik ($(amp))"; }
}
mx() { amixer -q cset name="$1" "$2" 2>&1 | head -n 1; }
stumm=0; gespielt=0; luecken=0; ampneu=0; frisch=1; unter=0
haenger=0; dhcp; warte_netz 30; melde "NACHT START $(uname -r) bis ${ENDE}s"
frist 40 wget -q -O /tmp/t.tar $PC/ton.tar && tar xf /tmp/t.tar -C /; frist 40 wget -q -O /tmp/t.tar $PC/schrift.tar && tar xf /tmp/t.tar -C /; rm -f /tmp/t.tar
M=$(mx 'PCM Playback Volume' 127,127; mx 'Line DAC Playback Volume' 118,118; mx 'Line Playback Switch' on,on; mx 'Line Playback Volume' 0,0
mx 'Left DAC Mux' 0; mx 'Right DAC Mux' 0; mx 'Left Line Mixer DACL1 Switch' on; mx 'Right Line Mixer DACR1 Switch' on
mx 'Left HP Mixer DACL1 Switch' on; mx 'Right HP Mixer DACR1 Switch' on; mx 'HP DAC Playback Volume' 118,118; mx 'HP Playback Switch' on,on; mx 'HP Playback Volume' 0,0); merke "MIXER fehler=[$M]"
frist 40 wget -q -O /tmp/player $PC/player; chmod +x /tmp/player; export HOME=/tmp TZ=CET-1CEST,M3.5.0,M10.5.0/3; echo 9 > /tmp/.sendspin.vol
start_player() { /tmp/player -u "$URL" "$NAME" > /tmp/player.log 2>&1 & pp=$!; }
buchse & start_player; neustarts=0; melde "PLAYER gestartet"
( cs=; while :; do frist 8 wget -q -O /tmp/cmd $PC/cmd 2>/dev/null; z=$(head -n 1 /tmp/cmd 2>/dev/null)
  if [ -n "$z" ] && [ "$z" != "$cs" ]; then cs=$z; sh /tmp/cmd > /tmp/cmd.aus 2>&1; fbtool datei $IP "cmd${z#\#}" /tmp/cmd.aus; fi; sleep 20; done ) &
n=0; falsch=0; ab=0; aus=0; c0=$(cpu); ts=$(up)
while [ $(up) -lt $ENDE ]; do
	n=$((n+1)); ton; [ "$(frist 5 wget -q -O - $PC/phase 2>/dev/null)" = stop ] && { melde "STOP vom Laptop"; break; }
	if frist 45 wget -q -O /tmp/d $PC/daten 2>/dev/null; then
		[ "$(md5sum < /tmp/d | cut -c1-32)" = "$SUMME" ] || { falsch=$((falsch+1)); merke "FALSCHE DATEN lauf $n"; }; aus=0
	else ab=$((ab+1)); if netz; then aus=0; merke "Laptop nicht erreichbar, Netz ok"; else aus=$((aus+1)); merke "kein Netz ($aus)"; fi; fi
	rm -f /tmp/d
	if [ $aus -ge 3 ]; then reparatur || break; aus=0; fi
	if ! kill -0 $pp 2>/dev/null; then wait $pp; rc=$?; neustarts=$((neustarts+1)); melde "PLAYER ENDE rc=$rc $(tail -n 2 /tmp/player.log | tr '\n' ' ' | cut -c1-180)"; start_player; fi
	[ $(wc -c < /tmp/player.log) -gt 1000000 ] && { unter=$((unter+$(grep -c underrun /tmp/player.log))); : > /tmp/player.log; }
	[ $(wc -c < /tmp/w.log) -gt 1000000 ] && : > /tmp/w.log
	if [ $(( $(up)-ts )) -ge 600 ] || [ $n = 2 ]; then
		ts=$(up); c1=$(cpu); pl=$(echo "$c0 $c1" | awk '{d=$4-$2; if(d>0) printf "%d", ($3-$1)*100/d}'); c0=$c1
		melde "STAND laeufe=$n falsch=$falsch abbruch=$ab haenger=$haenger player_neu=$neustarts last=$pl musik=$gespielt luecken=$luecken stumm=$stumm verstaerker_neu=$ampneu player_luecken=$((unter+$(grep -c underrun /tmp/player.log))) frei=$(awk '/MemFree/{print $2}' /proc/meminfo)k dbm=$(tail -n 1 /proc/net/wireless | awk '{print $4}') mma=$(netstat -tn | grep ESTABLISHED | grep -c :8927) trennungen=$(grep -c DISCONNECTED /tmp/w.log) irq=$(dmesg | grep -c 'spurious interrupts') warnungen=$(dmesg | grep -cE 'WARNING:|BUG|Oops|nobody cared') hell=$(cat /sys/class/backlight/*/brightness)"
	fi
	[ -s /tmp/offen ] && senden
	[ $(( $(up) % 3600 )) -lt 300 ] && sleep 6 || sleep 55
done
melde "ENDE laeufe=$n falsch=$falsch abbruch=$ab haenger=$haenger player_neu=$neustarts musik=$gespielt luecken=$luecken"; kill $pp
