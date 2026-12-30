#!/bin/bash
# radio.sh "BEFEHLE" : auf dem laufenden Testkernel ausfuehren, Ausgabe zeigen
cd "$(dirname "$0")"; n=$(date +%H%M%S); { echo "#$n"; echo "$1"; } > cmd.neu; mv cmd.neu cmd.sh
for i in $(seq ${2:-30}); do [ -f bild-cmd$n.raw ] && sleep 0.3 && cat bild-cmd$n.raw && rm bild-cmd$n.raw && exit; sleep 1; done; echo "keine Antwort"
