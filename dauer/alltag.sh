#!/bin/bash
# alltag.sh IP STUNDEN : fragt das Radio alle 5 Minuten kurz ab (ohne Testdownload), endet bei einer Stoerung
# akku=Ladezustand/Ladung/Spannung/Netzspannung (1 kein Akku, 2 voll, 3 Akkubetrieb, 35 fast leer, 8 laedt)
cd "$(dirname "$0")/.."; E=$(( $(date +%s) + $2*3600 )); weg=0; alt=
while [ $(date +%s) -lt $E ]; do
  o=$(timeout 25 python3 ramboot/rr.py $1 run 'echo "k=$(uname -r | cut -c1-4) up=$(cut -d. -f1 /proc/uptime) aus=$(grep -c "ALSA underrun" /var/log/sendspin.log) pid=$(pidof sendspin-radio) srv=$(netstat -tn | grep 8927 | grep -c ESTAB) weg=$(netstat -tn | grep 8927 | grep ESTAB | sed "s/.*\(192[0-9.]*\):[0-9]* .*192.*/\1/" | cut -d. -f3) chip=$(dmesg | grep -cE "firmware crashed|Oops|mmc0: Time") last=$(cut -d" " -f2 /proc/loadavg) frei=$(free | sed -n 2p | tr -s " " | cut -d" " -f5) ereignisse=$(wc -l < /etc/sendspin-ereignisse.log) akku=$(cd /sys/bus/i2c/devices/1-0010; echo $(cat charger_state battery_charge battery_voltage wall_voltage) | tr " " /)"' 2>/dev/null | grep "^k=")
  if [ -z "$o" ]; then weg=$((weg+1)); echo "$(date +%d.%m.\ %T) nicht erreichbar ($weg)"; [ $weg -ge 3 ] && { echo "STOERUNG nicht erreichbar"; exit 1; }; sleep 45; continue; fi
  weg=0; echo "$(date +%d.%m.\ %T) $o"
  case "$o" in k=6.18*) ;; *) echo "STOERUNG altes System laeuft"; exit 1;; esac
  case "$o" in *chip=0*) ;; *) echo "STOERUNG Kernel/WLAN-Chip"; exit 1;; esac
  p=${o#*pid=}; p=${p%% *}; [ -n "$alt" ] && [ "$p" != "$alt" ] && echo "Player neu gestartet"; alt=$p
  sleep 300
done; echo "ENDE planmaessig"
