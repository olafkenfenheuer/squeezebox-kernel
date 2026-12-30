#!/bin/sh
# laeuft auf dem Radio unter dem Testkernel, nach dem Verbinden: dauer.sh GATEWAY
. /etc/dauer.conf; gw=$1; ENDE=1830
echo 2 > /proc/cpu/alignment
up() { cut -d. -f1 /proc/uptime; }
frist() { s=$1; shift; "$@" & p=$!; ( sleep $s; kill $p ) >/dev/null 2>&1 & k=$!; wait $p; r=$?; kill $k 2>/dev/null; return $r; }
melde() {  # erst puffern, dann senden: nichts geht bei einem Ausfall verloren
	echo "$(up)s $*" | tr ' ' '+' | tr -d '#&?%"' >> /tmp/offen
	while [ -s /tmp/offen ]; do
		frist 15 wget -q -O /dev/null "$PC/log?$(head -n 1 /tmp/offen)" 2>/dev/null || return 1
		tail -n +2 /tmp/offen > /tmp/offen2; mv /tmp/offen2 /tmp/offen
	done
}
cpu() { awk '/^cpu /{print $2+$3+$4+$6+$7+$8, $2+$3+$4+$5+$6+$7+$8}' /proc/stat; }
melde "START $(uname -r)"
frist 30 wget -q -O /tmp/player $PC/player; chmod +x /tmp/player; melde "player geladen $(md5sum < /tmp/player | cut -c1-8)"
export HOME=/tmp TZ=CET-1CEST,M3.5.0,M10.5.0/3
start_player() { /tmp/player -u "$URL" "$NAME" > /tmp/player.log 2>&1 & pp=$!; }
start_player; neustarts=0; n=0; schlecht=0; fehl=0; c0=$(cpu)
while [ $(up) -lt $ENDE ]; do
	n=$((n+1)); a=$(cut -d' ' -f1 /proc/uptime)
	if frist 40 wget -q -O /tmp/d $PC/daten 2>/dev/null; then
		b=$(cut -d' ' -f1 /proc/uptime); dt=$(echo "$a $b" | awk '{printf "%.1f", $2-$1}')
		[ "$(md5sum < /tmp/d | cut -c1-32)" = "$SUMME" ] && erg=ok || { erg=FALSCH; schlecht=$((schlecht+1)); }
	else dt=-; erg=ABBRUCH; fehl=$((fehl+1)); fi
	rm -f /tmp/d
	if ! kill -0 $pp 2>/dev/null; then
		wait $pp; rc=$?; neustarts=$((neustarts+1)); melde "PLAYER ENDE rc=$rc $(tail -n 2 /tmp/player.log | tr '\n' ' ' | cut -c1-200)"
		[ $neustarts -lt 4 ] && start_player
	fi
	melde "$n $erg ${dt}s"
	if [ $((n % 8)) = 0 ]; then
		c1=$(cpu); pl=$(echo "$c0 $c1" | awk '{d=$4-$2; if(d>0) printf "%d", ($3-$1)*100/d}'); c0=$c1
		pg=$(ping -c 5 $gw 2>/dev/null | tail -n 2 | tr '\n' ' ' | sed 's/.*received, //')
		m="STAND falsch=$schlecht abbruch=$fehl last=$pl frei=$(awk '/MemFree/{print $2}' /proc/meminfo)k ping=$pg mma=$(netstat -tn 2>/dev/null | grep ESTABLISHED | grep -c :8927) wlan=$(wpa_cli -p/var/run/wpa_supplicant -iwlan0 status 2>/dev/null | sed -n 's/^wpa_state=//p') trennungen=$(grep -c DISCONNECTED /tmp/w.log) busfehler=$(dmesg | grep -c 'DIAG cmd53') warnungen=$(dmesg | grep -cE 'WARNING:|BUG|Oops')"
		melde "$m"; echo "TEST: $(up)s $m"
	fi
	[ $(up) -gt 330 ] && sleep 6     # erst 5 Minuten Volllast, dann etwa Musik-Datenrate
done
melde "PLAYERLOG $(tail -n 6 /tmp/player.log | tr '\n' '/' | cut -c1-280)"
dmesg | grep -E "DIAG|WARNING:|BUG|ath6kl" | tail -n 12 | while read l; do melde "KERN $l"; done
melde "ENDE laeufe=$n falsch=$schlecht abbruch=$fehl player_neustarts=$neustarts"
