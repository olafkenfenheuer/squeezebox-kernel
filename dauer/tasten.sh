#!/bin/bash
# wartet, bis alle Tasten und beide Drehrichtungen gesehen wurden (oder der Lauf endet)
cd "$(dirname "$0")"; declare -A N=([59]=Preset1 [60]=Preset2 [61]=Preset3 [62]=Preset4 [63]=Preset5 [64]=Preset6 [78]=Plus [102]=Home [105]=Zurueck [106]=Navigationsrad_gedrueckt [113]=Lautstaerke_gedrueckt [116]=Power [142]=Glocke [163]=Weiter [164]=Pause [165]=Vorheriger [207]=Play)
: > tasten.log; ende=$(( $(date +%s) + ${1:-1260} ))
while [ $(date +%s) -lt $ende ]; do
  bash ./radio.sh 'grep KEY /tmp/player.log | tail -n 400 | sort | uniq -c' 25 > t.neu; grep -q KEY t.neu && cp t.neu tasten.log
  fehlt=; for c in "${!N[@]}"; do grep -q "type=1 code=$c value=1" tasten.log && grep -q "type=1 code=$c value=0" tasten.log || fehlt="$fehlt ${N[$c]}"; done
  for a in 8:Navigationsrad 9:Lautstaerke; do grep -qE "type=2 code=${a%%:*} value=[1-9]" tasten.log || fehlt="$fehlt ${a#*:}_plus"; grep -qE "type=2 code=${a%%:*} value=-" tasten.log || fehlt="$fehlt ${a#*:}_minus"; done
  [ -z "$fehlt" ] && break; grep -q "^log-" start-anzeige.log && { echo "Lauf beendet"; break; }; sleep 12
done
bash ./radio.sh "grep value=1 /tmp/player.log | grep type=1 | sed -e s/.*code=// -e s/.value.*//" 20 | tr "\n" " " > reihenfolge.log
echo "Reihenfolge: $(cat reihenfolge.log)"
echo "fehlt:${fehlt:- nichts}"; cat tasten.log
