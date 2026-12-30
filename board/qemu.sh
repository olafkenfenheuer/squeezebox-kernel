#!/bin/bash
# $1 = dtb-Name; startet den Kernel im emulierten i.MX25
B=/w/out-sb/arch/arm/boot
timeout 45 qemu-system-arm -M imx25-pdk -m 64 -display none -no-reboot -kernel $B/zImage -dtb $B/dts/nxp/imx/$1.dtb -initrd /w/initrd/initrd.gz -append "console=$2,115200 rdinit=/init panic=1 user_debug=31 $4" $3 -nic user
echo "qemu rc=$?"
