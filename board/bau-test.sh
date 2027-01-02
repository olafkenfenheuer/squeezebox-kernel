#!/bin/bash
set -e
export ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- KBUILD_BUILD_USER=build KBUILD_BUILD_HOST=squeezebox KBUILD_OUTPUT=/w/out-test
# initramfs
R=/r; I=/tmp/i; mkdir -p $I/{bin,lib,proc,sys,dev,tmp,etc} $I/var/run
if [ -z "$FEST" ]; then   # nur fuer Testkernel: Dateien aus der Community-Firmware
cp $R/bin/busybox $I/bin/; cp -a $R/lib/ld-* $R/lib/libc.* $R/lib/libc-* $R/lib/libcrypt* $R/lib/libm.* $R/lib/libm-* $I/lib/ 2>/dev/null || true
cp /w/ramboot/pmem $I/bin/
cp $R/usr/sbin/wpa_supplicant $R/usr/sbin/wpa_cli $I/bin/; cp -a $R/lib/libgcc_s* $R/lib/librt* $R/lib/libpthread* $I/lib/
for a in cut cp mv kill dmesg netstat md5sum wget date tr sh mount ls cat ifconfig uname free sleep grep head echo sed awk ping udhcpc route wc tail rm mkdir chmod ip; do ln -sf busybox $I/bin/$a; done
F=$I/lib/firmware/ath6k/AR6002/hw2.0; mkdir -p $F; cp $R/lib/atheros/athwlan.bin $F/; cp $R/lib/atheros/data.patch.hw2_0.bin $F/data.patch.bin; cp $R/lib/atheros/calData_ar6102_15dBm.bin $F/bdata.bin
[ -z "$FW" ] || cp $FW/athwlan.bin $FW/data.patch.bin $F/   # andere WLAN-Firmware zum Testen
fi
if [ -n "$DAUER" ]; then cp /w/dauer/dauer.sh /w/dauer/dauer.conf $I/etc/; chmod +x $I/etc/dauer.sh; fi
if [ -n "$MUSIK" ]; then cp /w/dauer/musik.sh $I/etc/dauer.sh; cp /w/dauer/dauer.conf $I/etc/; chmod +x $I/etc/dauer.sh; ln -sf busybox $I/bin/tar; fi
if [ -n "$ANZEIGE" ]; then cp /w/dauer/anzeige.sh $I/etc/dauer.sh; cp /w/dauer/dauer.conf $I/etc/; chmod +x $I/etc/dauer.sh; cp /w/dauer/fbtool $I/bin/; for a in tar hexdump tee sort uniq cmp dd find od; do ln -sf busybox $I/bin/$a; done; fi
if [ -n "$NACHT" ]; then cp /w/dauer/nacht.sh $I/etc/dauer.sh; { cat /w/dauer/dauer.conf; echo "NACHT=$NACHT"; echo "LAUT=$LAUT"; } > $I/etc/dauer.conf; chmod +x $I/etc/dauer.sh; cp /w/dauer/fbtool $I/bin/; for a in tar hexdump tee sort uniq; do ln -sf busybox $I/bin/$a; done; fi
if [ -n "$CHIP" ]; then cp /w/dauer/chip.sh $I/etc/dauer.sh; echo "CHIP=$CHIP" > $I/etc/dauer.conf; chmod +x $I/etc/dauer.sh; for a in tee hexdump; do ln -sf busybox $I/bin/$a; done; fi
if [ -n "$WECHSEL" ]; then   # Kabel im Betrieb stecken/ziehen, mit dem echten Startskript des Players (Ordner /p)
  cp /w/dauer/wechsel.sh $I/etc/dauer.sh; cp /w/dauer/dauer.conf $I/etc/; cp /p/radio/sendspin-radio.sh $I/etc/; chmod +x $I/etc/*.sh; mkdir -p $I/usr/bin $I/sbin $I/var/log $I/etc/network; cp $R/etc/network/udhcpc_action $I/etc/network/
  for a in tar hexdump tee touch killall pidof logger sync sort uniq; do ln -sf busybox $I/bin/$a; done; for a in ifconfig route; do ln -sf ../bin/busybox $I/sbin/$a; done; ln -sf ../../bin/busybox $I/usr/bin/logger; cp /w/dauer/fbtool $I/bin/
fi
cat > $I/init <<'X'
#!/bin/sh
mount -t proc proc /proc; mount -t sysfs sys /sys; mount -t devtmpfs dev /dev 2>/dev/null
exec >/dev/kmsg 2>&1
# Dauerlauf: Watchdog hoechstens 35 Minuten (Nachtlauf: Dauer + 30 min) bedienen, danach Neustart in jedem Fall
[ -f /etc/dauer.sh ] && ( . /etc/dauer.conf; max=140; [ -n "$NACHT" ] && max=$((NACHT/15+120)); n=0; while [ $n -lt $max ]; do pmem w16 0x53fdc002 0x5555; pmem w16 0x53fdc002 0xaaaa; sleep 15; n=$((n+1)); done ) &
k() { while read l; do echo "TEST: $l"; done; }
echo "TEST: === START"; uname -a | k
sleep 6
grep -i name /proc/bus/input/devices | k; cat /proc/asound/cards | k; cat /proc/fb | k
for d in /sys/bus/sdio/devices/*; do echo "TEST: sdio $d"; cat $d/uevent | k; done
ls /sys/class/net | k; ls /sys/class/ieee80211 | k
# Zugangsdaten hat das Radio selbst in den internen Speicher gelegt: lesen, sofort loeschen
pmem r 0x78012000 0xe00 | tr -d '\000' > /tmp/w.conf; pmem r 0x78012e00 0x200 | tr -d '\000' > /tmp/.sendspin.json; pmem fill 0x78012000 4096 1
m() { sed -e "s/SSID='[^']*'/SSID=***/g" -e 's/^ssid=.*/ssid=***/' -e 's/ssid="[^"]*"/ssid=***/'; }
# Name wie im alten System, der Player liest eth1
name_wlan() { ifconfig wlan0 down; ip link set wlan0 name eth1 2>&1 | k; }
if grep -q "network=" /tmp/w.conf; then
  name_wlan
  echo "TEST: WLAN start, MAC $(cat /sys/class/net/eth1/address)"
  ip=eth1; ifconfig eth1 up 2>&1 | k
  v=1; while :; do
    wpa_supplicant -Dwext -ieth1 -c/tmp/w.conf > /tmp/w.log 2>&1 & w=$!
    i=0; while [ $i -lt 14 ]; do wpa_cli -p/var/run/wpa_supplicant -ieth1 status 2>/dev/null | grep -q "wpa_state=COMPLETED" && break; sleep 1; i=$((i+1)); done
    [ $i -lt 14 ] || [ $v -ge 4 ] && break
    # Suche haengt: Chip ueber den SDIO-Host stromlos machen und neu starten
    echo "TEST: WLAN-HAENGER Versuch $v: $(tail -n 1 /tmp/w.log | m)"; kill $w; sleep 1; ifconfig eth1 down
    D=/sys/bus/platform/drivers/sdhci-esdhc-imx; echo 53fb4000.mmc > $D/unbind; sleep 1; echo 53fb4000.mmc > $D/bind
    j=0; while [ ! -d /sys/class/net/wlan0 ] && [ $j -lt 12 ]; do sleep 1; j=$((j+1)); done; sleep 1; name_wlan
    echo "TEST: WLAN-Chip neu gestartet, eth1 nach ${j}s"; ifconfig eth1 up 2>&1 | k; v=$((v+1))
  done
  echo "TEST: verbunden nach ${i}s"
  wpa_cli -p/var/run/wpa_supplicant -ieth1 scan_results | awk 'NR>1 && NF>2 {n++; print "netz " n ": " $2 " MHz " $3 " dBm"}' | head -12 | k
  wpa_cli -p/var/run/wpa_supplicant -ieth1 status | grep -E "wpa_state|freq|pairwise|key_mgmt" | k
  tail -25 /tmp/w.log | m | k
  if [ $i -lt 14 ]; then
    udhcpc -i eth1 -n -q -t 4 -T 2 -s /etc/dhcp.sh 2>&1 | k
    gw=$(route -n | awk '$1=="0.0.0.0"{print $2; exit}'); echo "TEST: gateway $gw"
    [ -n "$gw" ] && ping -c 5 $gw 2>&1 | k
    [ -n "$gw" ] && ping -c 5 -s 1400 $gw 2>&1 | tail -3 | k
  fi
  [ -f /etc/dauer.sh ] && [ -n "$gw" ] && /etc/dauer.sh $gw
  ifconfig eth1 | k
fi
cat /proc/interrupts | k; free | k
echo "TEST: === ENDE, Neustart"; sleep 1
/bin/pmem w16 0x53fdc000 0x24
sleep 200
X
cat > $I/etc/dhcp.sh <<'X'
#!/bin/sh
case $1 in bound|renew) ifconfig $interface $ip netmask $subnet; for r in $router; do route add default gw $r dev $interface; done; echo "adresse $ip";; esac
X
if [ -n "$WURZEL" ]; then   # vorhandenes System vom Flash starten; der neue Player (Ordner /p) liegt bei
  FLASH=1; rm -f $I/etc/*.sh $I/bin/wpa_supplicant $I/bin/wpa_cli $I/lib/libpthread* $I/lib/librt*; cp /w/board/wurzel/init $I/init; cp -a /w/board/wurzel/neu $I/neu
  echo "MINUTEN=$WURZEL" > $I/minuten; mkdir -p $I/neu/usr/bin; cp /p/build/sendspin-radio $I/neu/usr/bin/
  cp $R/usr/sbin/wpa_supplicant $I/neu/usr/sbin/   # 2.9: das alte 0.6.9 bringt den WLAN-Chip unter ath6kl zum Absturz
  for a in chroot switch_root; do ln -sf busybox $I/bin/$a; done; touch $I/etc/dhcp.sh
fi
if [ -n "$FEST" ]; then   # fester Betrieb: Player und Einstellungen kommen vom Flash; FEST=lesen | probe | schreiben
  MAC=00:04:20:00:00:00; rm -rf $I/etc/*.sh $I/neu $I/bin/wpa_supplicant $I/bin/wpa_cli $I/lib/libpthread* $I/lib/librt*
  # Nur eigene und frei weitergebbare Teile: busybox und wpa_supplicant selbst gebaut (board/werkzeuge.sh),
  # die WLAN-Firmware holt init beim Start aus dem System des Radios
  W=/w/werkzeuge; [ -x $W/busybox ] && [ -x $W/wpa_supplicant ] || { echo "erst board/werkzeuge.sh, rror:"; exit 1; }
  rm -rf $I/lib $I/bin; mkdir -p $I/lib $I/bin; cp $W/busybox /w/ramboot/pmem $I/bin/
  for a in sh mount ls cat sleep mkdir cp chmod chroot switch_root echo uname; do ln -s busybox $I/bin/$a; done
  cp /w/board/fest/init /w/board/fest/wurzel.sh /w/board/fest/waechter.sh $I/; cp -a /w/board/wurzel/neu $I/neu; rm $I/neu/etc/sendspin-mixer.sh; mkdir -p $I/neu/usr/sbin; cp $W/wpa_supplicant $I/neu/usr/sbin/
  FLASH=1; echo "SCHREIBEN=0" > $I/einstellungen; [ "$FEST" = schreiben ] && { FLASH=rw; echo "SCHREIBEN=1" > $I/einstellungen; }
  [ "$FEST" = probe ] && { FLASH=rw; echo "SCHREIBEN=probe" > $I/einstellungen; }   # Treiber darf schreiben, ubifs bleibt nur lesbar
  touch $I/etc/dhcp.sh
fi
chmod +x $I/etc/dhcp.sh $I/init; mkdir -p /w/initrd; (cd $I; find . | cpio -o -H newc --quiet) > /w/initrd/radiotest.cpio
cd /w/linux-6.18.71; mkdir -p $KBUILD_OUTPUT; D=arch/arm/boot/dts/nxp/imx
cp /w/board/*.dts /w/board/pins.dtsi $D/
[ -n "$MAC" ] && sed -i "s/rdinit=/ath6kl_core.mac=$MAC rdinit=/" $D/imx25-squeezebox-radiotest.dts
cat /w/board/squeezebox.config /w/board/radiotest.config > /tmp/all.config
if [ -n "$FLASH" ]; then   # Flash nur lesen: Treiber weist Schreiben und Loeschen ab, Partitionen schreibgeschuetzt, keine Tabelle anlegen
  sed -i '/^CONFIG_MTD=n/d' /tmp/all.config; T=$D/imx25-squeezebox-radiotest.dts
  sed -i -e 's/^&nfc { status = "disabled"; };/\&nfc { \/delete-property\/ nand-on-flash-bbt; partitions { partition@80000 { read-only; }; }; };/' -e 's/rdinit=/mxc_nand.readonly=1 ubi.mtd=ubi,512 ubi.block=0,cramfs rdinit=/' $T
  if [ $FLASH = rw ]; then sed -i -e 's/mxc_nand.readonly=1 //' -e 's/ partitions { partition@80000 { read-only; }; };//' $T; grep -q 'delete-property' $T || exit 1; else
  grep -q 'mxc_nand.readonly=1' $T && grep -q 'delete-property' $T || { echo "Schreibsperre fehlt"; exit 1; }
  fi
fi
make allnoconfig KCONFIG_ALLCONFIG=/tmp/all.config >/dev/null 2>&1
grep -E "CONFIG_(MTD|WATCHDOG|ARM_ATAG_DTB_COMPAT|PSTORE_RAM|PSTORE_CONSOLE|DEVMEM|STRICT_DEVMEM|CFG80211|CFG80211_WEXT|ATH6KL|ATH6KL_SDIO|ATH6KL_DEBUG|INITRAMFS_SOURCE)[= ]" $KBUILD_OUTPUT/.config
make -j7 zImage nxp/imx/imx25-squeezebox-radiotest.dtb 2>&1 | tee /tmp/make.log | grep -E "rror|warning|ready|DTC" || true; ! grep -q "rror:" /tmp/make.log
cat $KBUILD_OUTPUT/arch/arm/boot/zImage $KBUILD_OUTPUT/arch/arm/boot/dts/nxp/imx/imx25-squeezebox-radiotest.dtb > /w/ramboot/payload.bin
ls -la /w/ramboot/payload.bin; [ $(stat -c %s /w/ramboot/payload.bin) -le 4190208 ] || { echo "payload zu gross, rror: 4 MB"; exit 1; }
