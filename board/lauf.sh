#!/bin/bash
# baut den Testkernel und startet ihn auf dem Radio: lauf.sh IP
cd "$(dirname "$0")/.."
MAC=""; [ -n "$1" ] && MAC=$(timeout 20 python3 ramboot/rr.py $1 run 'cat /sys/class/net/eth1/address' | grep -oE '([0-9a-f]{2}:){5}[0-9a-f]{2}')
docker run --rm -e MAC="$MAC" -e DAUER="$DAUER" -e MUSIK="$MUSIK" -e ANZEIGE="$ANZEIGE" -e CHIP="$CHIP" -e WECHSEL="$WECHSEL" -e WURZEL="$WURZEL" -e NACHT="$NACHT" -e LAUT="$LAUT" -e FLASH="$FLASH" -v "${PLAYER:-$PWD/../squeezebox-sendspin}":/p:ro -u $(id -u):$(id -g) -v "$PWD":/w -v "$PWD"/fwroot:/r:ro sbkernel bash -c 'bash /w/board/bau-test.sh && bash /w/ramboot/bau.sh' > build-test.log 2>&1 || { tail -20 build-test.log; exit 1; }
grep -E "rror:|warning:" build-test.log && grep -q "rror:" build-test.log && exit 1
[ $(stat -c %s ramboot/ramboot-go.ko) -lt 4100000 ] || { echo zu gross; exit 1; }
[ -n "$1" ] && bash ramboot/start.sh $1
L=$(ls -t ramboot/log-* | head -1); echo "$L"; grep -nE "DIAG|ath6kl|mmc0|wlan|ready |TEST:|Oops|BUG|WARN" $L | grep -vE "CIS|Direct firm|Failed request|refclk|override" | grep -vE 'TEST: [0-9]+:|N: Name|MODALIAS|SDIO_|DRIVER|squeezebox' | cut -c1-170 | head -${2:-70}
