#!/bin/sh
# Musiktest unter dem Testkernel. Endstufe nur, wenn der Laptop "leise" meldet, hoechstens 150 s.
. /etc/dauer.conf; ENDE=660
echo 2 > /proc/cpu/alignment
up() { cut -d. -f1 /proc/uptime; }
frist() { s=$1; shift; "$@" & p=$!; ( sleep $s; kill $p ) >/dev/null 2>&1 & k=$!; wait $p; r=$?; kill $k 2>/dev/null; return $r; }
melde() { frist 10 wget -q -O /dev/null "$PC/log?$(echo "$(up)s $*" | tr ' \n' '++' | tr -d '#&?%"')" 2>/dev/null; echo "TEST: $(up)s $*"; }
amp_an() { pmem set 0x53fcc000 0xffffffff 0x10000000; sleep 1; pmem set 0x53fcc000 0xdfffffff 0; }
amp_aus() { pmem set 0x53fcc000 0xffffffff 0x20000000; sleep 1; pmem set 0x53fcc000 0xefffffff 0; }
trap amp_aus EXIT
cpu() { awk '/^cpu /{print $2+$3+$4+$6+$7+$8, $2+$3+$4+$5+$6+$7+$8}' /proc/stat; }
melde "MUSIK START schluessel=$(wc -c < /tmp/.sendspin.json) amp=$(pmem r 0x53fcc000 4 | md5sum | cut -c1-6)"
frist 30 wget -q -O /tmp/ton.tar $PC/ton.tar && tar xf /tmp/ton.tar -C / && rm /tmp/ton.tar; melde "TON-WERKZEUG $(ls /bin/aplay)"
mx() { amixer -q cset name="$1" "$2" 2>&1 | head -n 1; }
M=$(mx 'PCM Playback Volume' 127,127; mx 'Line DAC Playback Volume' 118,118; mx 'Line Playback Switch' on,on; mx 'Line Playback Volume' 0,0
mx 'Left DAC Mux' 0; mx 'Right DAC Mux' 0; mx 'Left Line Mixer DACL1 Switch' on; mx 'Right Line Mixer DACR1 Switch' on
mx 'Left HP Mixer DACL1 Switch' off; mx 'Right HP Mixer DACR1 Switch' off)
melde "MIXER fehler=[$M]"; mount -t debugfs d /sys/kernel/debug 2>/dev/null; melde "CKO $(cat /sys/kernel/debug/clk/cko/clk_rate) Hz"
a=$(cut -d' ' -f1 /proc/uptime); E=$(frist 25 aplay -D hw:0,0 -f cd -d 10 /dev/zero 2>&1 | tail -n 3); b=$(cut -d' ' -f1 /proc/uptime)
melde "APLAY 10s Stille dauerte $(echo "$a $b" | awk '{printf "%.2f",$2-$1}')s [$E]"
dmesg | grep -iE "ssi|sdma|asoc|aic3|underrun|alsa" | tail -n 5 | while read l; do melde "KERN $l"; done
frist 30 wget -q -O /tmp/player $PC/player; chmod +x /tmp/player
export HOME=/tmp TZ=CET-1CEST,M3.5.0,M10.5.0/3; echo 9 > /tmp/.sendspin.vol
/tmp/player -u "$URL" "$NAME" > /tmp/player.log 2>&1 & pp=$!
melde "PLAYER gestartet"; amp=0; ampzeit=0; c0=$(cpu); z=0
while [ $(up) -lt $ENDE ]; do
	sleep 9
	ph=$(frist 8 wget -q -O - $PC/phase 2>/dev/null)
	if [ "$ph" = leise ] && [ $amp = 0 ] && [ $ampzeit = 0 ]; then amp_an; amp=1; ampzeit=$(up); fi
	if [ $amp = 1 ] && { [ "$ph" != leise ] || [ $(( $(up) - ampzeit )) -gt 150 ]; }; then amp_aus; amp=0; fi
	[ "$ph" = stop ] && break
	kill -0 $pp 2>/dev/null || { wait $pp; melde "PLAYER ENDE rc=$?"; break; }
	c1=$(cpu); pl=$(echo "$c0 $c1" | awk '{d=$4-$2; if(d>0) printf "%d",($3-$1)*100/d}'); c0=$c1
	st=$(awk '/^state/{s=$2} /^hw_ptr/{h=$3} END{print s, h}' /proc/asound/card0/pcm0p/sub0/status 2>/dev/null)
	melde "STAND last=$pl pcm=$st aussetzer=$(grep -c underrun /tmp/player.log) amp=$amp mma=$(netstat -tn | grep ESTABLISHED | grep -c :8927) $(grep -E 'ALSA: |ALSA (open|setup|write)' /tmp/player.log | tail -n 1)"
done
amp_aus
grep -vE "client_id|server_id" /tmp/player.log | tail -n 14 | cut -c1-160 | while read l; do melde "PL $l"; done
dmesg | grep -E "DIAG|WARNING:|BUG|sdma|ssi" | tail -n 6 | while read l; do melde "KERN $l"; done
kill $pp; melde "MUSIK ENDE"
