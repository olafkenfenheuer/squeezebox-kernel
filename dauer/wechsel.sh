#!/bin/sh
# Wechsel zwischen LAN und WLAN unter dem Testkernel, mit dem echten Startskript des Players.
# Meldet jede Aenderung (Kabel, Adressen, Weg zum Server, Aussetzer). Ende: Phase "stop" oder nach 25 Minuten.
. /etc/dauer.conf; ENDE=1500
echo 2 > /proc/cpu/alignment
up() { cut -d. -f1 /proc/uptime; }
frist() { s=$1; shift; "$@" & p=$!; ( sleep $s; kill $p ) >/dev/null 2>&1 & k=$!; wait $p; r=$?; kill $k 2>/dev/null; return $r; }
melde() { echo "TEST: $(up)s $*"; frist 8 wget -q -O /dev/null "$PC/log?$(echo "$(up)s $*" | tr ' \n' '++' | tr -d '#&?%"')" 2>/dev/null; }
amp_an() { pmem set 0x53fcc000 0xffffffff 0x10000000; sleep 1; pmem set 0x53fcc000 0xdfffffff 0; }
amp_aus() { pmem set 0x53fcc000 0xffffffff 0x20000000; sleep 1; pmem set 0x53fcc000 0xefffffff 0; }
melde "WECHSEL START"
frist 30 wget -q -O /tmp/t.tar $PC/ton.tar && tar xf /tmp/t.tar -C /; frist 30 wget -q -O /tmp/t.tar $PC/schrift.tar && tar xf /tmp/t.tar -C /; rm -f /tmp/t.tar
mx() { amixer -q cset name="$1" "$2" 2>&1 | head -n 1; }
M=$(mx 'PCM Playback Volume' 127,127; mx 'Line DAC Playback Volume' 118,118; mx 'Line Playback Switch' on,on; mx 'Line Playback Volume' 0,0
mx 'Left DAC Mux' 0; mx 'Right DAC Mux' 0; mx 'Left Line Mixer DACL1 Switch' on; mx 'Right Line Mixer DACR1 Switch' on
mx 'Left HP Mixer DACL1 Switch' off; mx 'Right HP Mixer DACR1 Switch' off); melde "MIXER fehler=[$M]"
frist 60 wget -q -O /usr/bin/sendspin-radio $PC/player; chmod +x /usr/bin/sendspin-radio
cp /tmp/.sendspin.json /etc/; echo 9 > /etc/.sendspin.vol; echo "$URL" > /etc/sendspin-url; echo "$NAME" > /etc/sendspin-name; echo testkernel > /etc/sendspin-version
/etc/sendspin-radio.sh > /tmp/skript.log 2>&1 &
melde "SKRIPT gestartet"; sleep 5; [ -e /tmp/laut ] && amp_an
adr() { ifconfig $1 | sed -n 's/.*inet addr:\([0-9.]*\).*/\1/p'; }
SRV=${URL#*//}; SRV=${SRV%%:*}; alt=
( v=; while :; do n=$(grep -v "    |" /etc/sendspin-ereignisse.log 2>/dev/null | wc -l); [ "$n" != "$v" ] && { v=$n; melde "EREIGNIS $(tail -n 1 /etc/sendspin-ereignisse.log | cut -c1-160)"; }; sleep 2; done ) &
IP=${PC#http://}; IP=${IP%%:*}   # Befehle vom Laptop, siehe radio.sh
( cs=; while :; do frist 8 wget -q -O /tmp/cmd $PC/cmd 2>/dev/null; n=$(head -n 1 /tmp/cmd 2>/dev/null)
  if [ -n "$n" ] && [ "$n" != "$cs" ]; then cs=$n; sh /tmp/cmd > /tmp/cmd.aus 2>&1; fbtool datei $IP "cmd${n#\#}" /tmp/cmd.aus; fi; sleep 2; done ) &
while [ $(up) -lt $ENDE ]; do
	n="kabel=$(cat /sys/class/net/eth0/carrier 2>/dev/null) lan=$(adr eth0) wlan=$(adr eth1) weg=$(netstat -tn | awk -v s=$SRV:8927 '$5==s && $6=="ESTABLISHED"{sub(/:.*/,"",$4); print $4}' | tr '\n' ' ') standard=$(route -n | awk '$1=="0.0.0.0"{print $8}' | tr '\n' ' ') aussetzer=$(grep -c underrun /var/log/sendspin.log 2>/dev/null) pid=$(pidof sendspin-radio)"
	[ "$n" != "$alt" ] && { alt=$n; melde "STAND $n"; }
	z=$((${z:-0}+1)); [ $((z % 15)) = 0 ] && { [ "$(frist 5 wget -q -O - $PC/phase 2>/dev/null)" = stop ] && break; }
	sleep 1
done
awk '/eth0:|eth1:/' /proc/net/dev | while read l; do melde "NETZ $l"; done
dmesg | grep -iE "fec|rtl|mdio|WARN|BUG" | grep -v TEST | tail -n 8 | while read l; do melde "KERN $l"; done
amp_aus   # kein trap: der laeuft in ash auch beim Ende jeder Subshell
melde "WECHSEL ENDE"
