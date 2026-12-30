#!/bin/bash
set -e
cd /w/ramboot; P=arm-linux-gnueabi-
A="-DA_get_free_pages=0xc0073fd4 -DA_free_pages=0xc0073614 -DA_setup_mm=0xc002ce00 -DA_proc_fin=0xc002e004 -DA_cpu_reset=0xc002e040"
C="-march=armv5te -marm -mfloat-abi=soft -O2 -ffreestanding -fno-pic -fno-builtin -fno-tree-loop-distribute-patterns -fno-common -fno-unwind-tables -fno-asynchronous-unwind-tables -fno-stack-protector -Wall"
[ -n "$1" ] && { cp "$1" payload.bin; }
truncate -s %4 payload.bin
${P}gcc $C $A -c ramboot.c -o ramboot-test.ko
${P}gcc $C $A -DGO -c ramboot.c -o ramboot-go.ko
${P}readelf -SW ramboot-go.ko | grep -E "text|rodata|modinfo|versions|this_module|data"
echo "== Reloc-Typen neu / Original"; for f in ramboot-go.ko ref-ar6000.ko; do [ -f $f ] || continue; ${P}readelf -rW $f | grep -oE "R_ARM_\w+" | sort | uniq -c; done
${P}nm ramboot-go.ko; ${P}objdump -d ramboot-go.ko | tail -50; ls -la *.ko
