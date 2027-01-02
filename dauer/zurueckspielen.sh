#!/bin/bash
# zurueckspielen.sh IP GROESSE MD5 [--wirklich] : holt die Sicherung aus dem eigenen UBI-Volume (ubi0_5) nach einem
# Werksreset zurueck und startet neu. Zugangsdaten bleiben dabei auf dem Radio. Ohne --wirklich wird nur geprueft.
cd "$(dirname "$0")/.."; [ $# -ge 3 ] || { sed -n 2,3p "$0"; exit 1; }
# als Datei: der SSH-Dienst des Radios nimmt nur Befehle bis etwa 1000 Zeichen an
timeout 20 python3 ramboot/rr.py $1 put dauer/zurueckspielen-radio.sh /tmp/zurueck.sh && timeout 90 python3 ramboot/rr.py $1 run "sh /tmp/zurueck.sh $2 $3 $4"
