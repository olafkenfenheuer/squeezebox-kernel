#!/bin/bash
# kleines Testsystem: Programme aus dem Community-Image + unser Player
set -e
R=/r; rm -rf /tmp/i; mkdir -p /tmp/i/{bin,sbin,lib,usr/bin,usr/lib,proc,sys,dev,etc,tmp}
cp $R/bin/busybox /tmp/i/bin/; cp -a $R/lib/ld-* $R/lib/libc.* $R/lib/libc-* $R/lib/libcrypt* $R/lib/libm.* $R/lib/libm-* /tmp/i/lib/ 2>/dev/null || true
cp /p/sendspin-radio /tmp/i/usr/bin/
for a in sh mount ls cat ifconfig ping dmesg uname free sleep ps grep head poweroff reboot udhcpc; do ln -sf busybox /tmp/i/bin/$a; done
cat > /tmp/i/init <<'I'
#!/bin/sh
mount -t proc proc /proc; mount -t sysfs sys /sys; mount -t devtmpfs dev /dev 2>/dev/null
echo "=== TEST START"; uname -a; cat /proc/cpuinfo | head -3; free
echo "=== mtd"; cat /proc/mtd; echo "=== input"; grep Name /proc/bus/input/devices; echo "=== sound"; cat /proc/asound/cards
echo "=== fb"; cat /proc/fb; echo "=== net"; ifconfig -a | head -4
ifconfig eth0 10.0.2.15 up; sleep 4; ping -c 2 10.0.2.2
echo "=== wartet"; mount -t debugfs d /sys/kernel/debug; cat /sys/kernel/debug/devices_deferred; ls /sys/bus/i2c/devices /sys/bus/mmc/devices /sys/class/lcd
echo "=== player"; /usr/bin/sendspin-radio --help 2>&1 | head -5; echo "rc=$?"
echo "=== TEST ENDE"; sleep 1; reboot -f
I
chmod +x /tmp/i/init; cd /tmp/i; find . | cpio -o -H newc 2>/dev/null | gzip -9 > /w/initrd/initrd.gz; ls -la /w/initrd/initrd.gz
