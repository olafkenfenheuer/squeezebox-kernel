#!/bin/bash
cd "$(dirname "$0")/.."
for v in "imx25-squeezebox-radio ttymxc1 radio 0x43f94000" "imx25-pdk ttymxc0 pdk 0x43f90000"; do set -- $v; S="-serial stdio"; [ $3 = radio ] && S="-serial null -serial stdio"
docker run --rm -u $(id -u):$(id -g) -v "$PWD":/w sbkernel bash /w/board/qemu.sh $1 $2 "$S" "earlycon=ec_imx21,$4" > qemu-$3.log 2>&1 & done; wait
