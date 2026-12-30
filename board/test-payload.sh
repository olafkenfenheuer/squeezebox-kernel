#!/bin/bash
# startet ramboot/payload.bin im Emulator und liest das Protokoll aus dem IRAM
cd "$(dirname "$0")/.."; rm -f qemu-iram.bin qemu-test.log
docker run --rm -u $(id -u):$(id -g) -v "$PWD":/w sbkernel bash -c '(sleep 11; echo "pmemsave 0x78014000 0x8000 \"/w/qemu-iram.bin\""; sleep 5; echo quit) | timeout 30 qemu-system-arm -M imx25-pdk -m 64 -display none -no-reboot -kernel /w/ramboot/payload.bin -serial null -serial file:/w/qemu-test.log -monitor stdio -nic user >/dev/null 2>&1'
tail -${1:-30} qemu-test.log | cut -c1-130; echo "######## aus dem internen Speicher"; python3 -I board/logdekode.py qemu-iram.bin | sed -n '1,4p;/TEST/p' | head -30
