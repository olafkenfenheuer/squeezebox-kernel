#!/bin/sh
# Displaytest unter dem Testkernel. Endstufe nur bei Phase "leise", hoechstens 150 s. Neuer Phasenname vom Laptop = Bildschirmfoto.
. /etc/dauer.conf; ENDE=1500
echo 2 > /proc/cpu/alignment
up() { cut -d. -f1 /proc/uptime; }
frist() { s=$1; shift; "$@" & p=$!; ( sleep $s; kill $p ) >/dev/null 2>&1 & k=$!; wait $p; r=$?; kill $k 2>/dev/null; return $r; }
melde() { frist 10 wget -q -O /dev/null "$PC/log?$(echo "$(up)s $*" | tr ' \n' '++' | tr -d '#&?%"')" 2>/dev/null; echo "TEST: $(up)s $*"; }
amp_an() { pmem set 0x53fcc000 0xffffffff 0x10000000; sleep 1; pmem set 0x53fcc000 0xdfffffff 0; }
amp_aus() { pmem set 0x53fcc000 0xffffffff 0x20000000; sleep 1; pmem set 0x53fcc000 0xefffffff 0; }
trap amp_aus EXIT
cpu() { awk '/^cpu /{print $2+$3+$4+$6+$7+$8, $2+$3+$4+$5+$6+$7+$8}' /proc/stat; }
IP=${PC#http://}; IP=${IP%%:*}
melde "ANZEIGE START schluessel=$(wc -c < /tmp/.sendspin.json)"
F=/sys/class/graphics/fb0; melde "FB $(cat $F/name $F/virtual_size $F/bits_per_pixel $F/stride | tr '\n' ' ') bl=$(cat /sys/class/backlight/mxc_lcdc_bl.0/brightness)"
dmesg | grep -iE "imx-fb|baby-panel|backlight" | while read l; do melde "KERN $l"; done
mount -t debugfs d /sys/kernel/debug 2>/dev/null; melde "TAKT per7=$(cat /sys/kernel/debug/clk/per7/clk_rate) lcdc=$(cat /sys/kernel/debug/clk/lcdc_ipg_per/clk_rate)"
fbtool muster 2>&1 | while read l; do melde "MUSTER $l"; done; sleep 1; fbtool sende $IP muster
regs() { pmem r 0x53fbc000 0x44 | hexdump -v -e '4/4 "%08x " "/"'; }
melde "LCDC $(regs)"; sleep 1; pmem r 0x53fbc040 4 >/dev/null; sleep 3; melde "LCDISR nach 3s $(pmem r 0x53fbc040 4 | hexdump -v -e '1/4 "%08x"')"
for b in 20 255; do echo $b > /sys/class/backlight/mxc_lcdc_bl.0/brightness; melde "HELL $b pwmr=$(pmem r 0x53fbc02c 4 | hexdump -v -e '1/4 "%08x"')"; sleep 2; done
frist 30 wget -q -O /tmp/ton.tar $PC/ton.tar && tar xf /tmp/ton.tar -C /; frist 30 wget -q -O /tmp/ton.tar $PC/schrift.tar && tar xf /tmp/ton.tar -C /; rm -f /tmp/ton.tar
mx() { amixer -q cset name="$1" "$2" 2>&1 | head -n 1; }
M=$(mx 'PCM Playback Volume' 127,127; mx 'Line DAC Playback Volume' 118,118; mx 'Line Playback Switch' on,on; mx 'Line Playback Volume' 0,0
mx 'Left DAC Mux' 0; mx 'Right DAC Mux' 0; mx 'Left Line Mixer DACL1 Switch' on; mx 'Right Line Mixer DACR1 Switch' on
mx 'Left HP Mixer DACL1 Switch' off; mx 'Right HP Mixer DACR1 Switch' off)
[ -n "$LAN" ] && ( ifconfig eth0 up 2>&1; sleep 5; echo "traeger=$(cat /sys/class/net/eth0/carrier 2>&1)"; ls /sys/bus/mdio_bus/devices; dmesg | grep -iE "fec|mdio|rtl|eth0|phy" | grep -v TEST | tail -n 6; ifconfig eth0 down ) > /tmp/lan 2>&1
[ -f /tmp/lan ] && while read l; do melde "LAN $l"; done < /tmp/lan
D=/sys/bus/i2c/devices/1-0010; for f in fw ambient charger_state battery_charge battery_capacity wall_voltage power_mode; do echo "$f=$(cat $D/$f 2>&1)"; done > /tmp/msp; melde "MSP $(cat /tmp/msp) rtc=$(cat /sys/class/rtc/rtc0/since_epoch)"
for e in /sys/class/input/event*; do melde "EINGABE ${e##*/} $(cat $e/device/name)"; done
melde "MIXER fehler=[$M]"
frist 30 wget -q -O /tmp/player $PC/player; chmod +x /tmp/player
export SENDSPIN_WEICHE_AUS=/tmp/weiche-aus HOME=/tmp TZ=CET-1CEST,M3.5.0,M10.5.0/3; echo 9 > /tmp/.sendspin.vol
/tmp/player -u "$URL" "$NAME" > /tmp/player.log 2>&1 & pp=$!
melde "PLAYER gestartet"
( cs=; while :; do frist 8 wget -q -O /tmp/cmd $PC/cmd 2>/dev/null; n=$(head -n 1 /tmp/cmd 2>/dev/null)
  if [ -n "$n" ] && [ "$n" != "$cs" ]; then cs=$n; sh /tmp/cmd > /tmp/cmd.aus 2>&1; fbtool datei $IP "cmd${n#\#}" /tmp/cmd.aus; fi; sleep 2; done ) & alt=start; c0=$(cpu); amp=0; ampzeit=0
while [ $(up) -lt $ENDE ]; do
	sleep 8; ph=$(frist 8 wget -q -O - $PC/phase 2>/dev/null); [ "$ph" = stop ] && break
	if [ "$ph" = leise ] && [ $ampzeit = 0 ]; then amp_an; amp=1; ampzeit=$(up); fi
	if [ $amp = 1 ] && { [ "$ph" != leise ] || [ $(( $(up) - ampzeit )) -gt 150 ]; }; then amp_aus; amp=0; fi
	if [ -n "$ph" ] && [ "$ph" != "$alt" ]; then frist 15 fbtool sende $IP $ph && alt=$ph; c0=$(cpu); sleep 8; fi
	kill -0 $pp 2>/dev/null || { wait $pp; melde "PLAYER ENDE rc=$?"; break; }
	c1=$(cpu); pl=$(echo "$c0 $c1" | awk '{d=$4-$2; if(d>0) printf "%d",($3-$1)*100/d}'); c0=$c1
	melde "STAND last=$pl amp=$amp aussetzer=$(grep -c underrun /tmp/player.log) hell=$(cat /sys/class/backlight/mxc_lcdc_bl.0/brightness) mma=$(netstat -tn | grep ESTABLISHED | grep -c :8927) isr=$(pmem r 0x53fbc040 4 | hexdump -v -e '1/4 "%08x"') $(grep -c 'nicht verfuegbar' /tmp/player.log)"
done
grep -vE "client_id|server_id|server:" /tmp/player.log | tail -n 8 | cut -c1-140 | while read l; do melde "PL $l"; done
amp_aus; kill $pp; melde "ANZEIGE ENDE"
