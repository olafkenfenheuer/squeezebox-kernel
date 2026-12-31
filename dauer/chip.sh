#!/bin/sh
# Startet den WLAN-Chip CHIP-mal neu, verbindet jedes Mal und zaehlt Fehler. Aufruf aus init: chip.sh GATEWAY
. /etc/dauer.conf; gw=$1; W="wpa_cli -p/var/run/wpa_supplicant -ieth1"; D=/sys/bus/platform/drivers/sdhci-esdhc-imx
up() { cut -d. -f1 /proc/uptime; }
sage() { echo "CHIP: $(up)s $*" | tee -a /tmp/befund > /dev/kmsg; }
stopp() { for q in /proc/[0-9]*; do case " $* " in *" $(cat $q/comm 2>/dev/null) "*) kill ${q#/proc/} 2>/dev/null;; esac; done; }
frei() { awk '/MemFree/{print $2}' /proc/meminfo; }
adr=$(ifconfig eth1 | sed -n 's/.*inet addr:\([0-9.]*\).*/\1/p'); n=0; gut=0; ab=0; ohne=0; maske=0; sturm=0; warn=0
regs() { for r in 24 28 2c 30 34 38 c0; do echo -n "$r=$(pmem r 0x53fb40$r 4 | hexdump -v -e '1/4 "%08x"') "; done; }
irqs() { awk '/mmc0/{print $2}' /proc/interrupts; }
verbunden() { i=0; while [ $i -lt $1 ]; do $W status 2>/dev/null | grep -q "wpa_state=COMPLETED" && return 0; sleep 1; i=$((i+1)); done; return 1; }
# Chip ist da, verbindet aber nicht: woran liegt es, und was hilft?
befund() {
	sage "BEFUND $n: $($W status 2>&1 | grep wpa_state), $(regs)"; q=$(irqs); dmesg -c > /tmp/k0; echo 0x404a1 > /sys/module/ath6kl_core/parameters/debug_mask
	$W scan > /dev/null 2>&1; sleep 4; echo 0x40000 > /sys/module/ath6kl_core/parameters/debug_mask
	sage "BEFUND $n: Interrupts in 4 s: $(( $(irqs)-q )), Netze $($W scan_results 2>/dev/null | tail -n +2 | wc -l), $(regs)"
	dmesg -c > /tmp/k1; grep -E "ath6kl|mmc0" /tmp/k1 | head -n 25 | cut -c1-120 | while read l; do sage "  K $l"; done
	a=$(pmem r 0x53fb4034 4 | hexdump -v -e '1/4 "0x%08x"'); pmem set 0x53fb4038 0 0; pmem set 0x53fb4034 0 0; pmem set 0x53fb4034 0 $a; pmem set 0x53fb4038 0 $a; q=$(irqs)
	verbunden 12 && { sage "BEFUND $n: Abhilfe 1 (Interrupt neu scharf) hilft nach ${i}s"; return; }; sage "BEFUND $n: Abhilfe 1 hilft nicht, Interrupts $(( $(irqs)-q ))"
	stopp wpa_supplicant; sleep 1; ifconfig eth1 down; sleep 1; ifconfig eth1 up; wpa_supplicant -Dwext -ieth1 -c/tmp/w.conf > /tmp/w.log 2>&1 &
	sleep 2; verbunden 15 && sage "BEFUND $n: Abhilfe 2 (Schnittstelle neu) hilft" || sage "BEFUND $n: Abhilfe 2 hilft nicht"
}
dmesg -n 5; dmesg -c > /dev/null; sage "START $CHIP Neustarts, frei=$(frei)k"
while [ $n -lt $CHIP ] && [ $((n-gut)) -lt 3 ]; do
	n=$((n+1)); t=$(up); stopp wpa_supplicant udhcpc; sleep 1; ifconfig eth1 down
	T=/sys/module/ath6kl_core/parameters/ar6002_test; [ -f $T ] && echo $((n%2)) > $T   # nur Testbau: jeder zweite Start mit 300 ms Pause
	echo 53fb4000.mmc > $D/unbind; sleep 1; echo 53fb4000.mmc > $D/bind
	j=0; while [ ! -d /sys/class/net/wlan0 ] && [ $j -lt 15 ]; do sleep 1; j=$((j+1)); done; e=fehlt
	if [ -d /sys/class/net/wlan0 ]; then
		sleep 1; ifconfig wlan0 down; ip link set wlan0 name eth1; ifconfig eth1 up; e=stumm
		wpa_supplicant -Dwext -ieth1 -c/tmp/w.conf > /tmp/w.log 2>&1 &
		i=0; while [ $i -lt 20 ]; do $W status 2>/dev/null | grep -q "wpa_state=COMPLETED" && break; sleep 1; i=$((i+1)); done
		[ $i -lt 20 ] && { e=ohneping; ifconfig eth1 $adr netmask 255.255.255.0; ping -c 3 $gw 2>/dev/null | grep -q " 0% packet loss" && { e=gut; gut=$((gut+1)); }; }
	fi
	dmesg -c > /tmp/k; [ $e = gut ] || befund; o=$(grep -c "DIAG cmd53" /tmp/k); m=$(grep -c "DIAG maske" /tmp/k); s=$(grep -c "nobody cared" /tmp/k); c=$(grep -c "firmware crashed" /tmp/k); ab=$((ab+c)); w=$(grep -c "WARNING:" /tmp/k)
	ohne=$((ohne+o)); maske=$((maske+m)); sturm=$((sturm+s)); warn=$((warn+w))
	z="$z
$n $e $(( $(up)-t ))s unbeantwortet=$o maske=$m sturm=$s abgestuerzt=$c warnung=$w frei=$(frei)k"
done
cp /tmp/befund /tmp/b2; while read l; do echo "$l" > /dev/kmsg; done < /tmp/b2
echo "$z" | while read l; do [ -n "$l" ] && sage "$l"; done
sage "ERGEBNIS gut=$gut/$n unbeantwortet=$ohne maske=$maske sturm=$sturm abgestuerzt=$ab warnung=$warn frei=$(frei)k"
