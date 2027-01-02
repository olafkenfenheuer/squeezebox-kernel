#!/bin/bash
# Baut busybox (fuer den Start) und wpa_supplicant fuer das Kernelpaket aus den offiziellen Quellen, statisch gelinkt.
# Laeuft im Container sbkernel, Projektordner unter /w. Ergebnis: /w/werkzeuge/{busybox,wpa_supplicant}
set -e
BB=busybox-1.36.1 WPA=wpa_supplicant-2.11 Q=/w/quellen A=/w/werkzeuge; mkdir -p $Q $A
hole() { [ -f $Q/$1 ] || curl -fsSL -m 120 -o $Q/$1 "$2"; echo "$3  $Q/$1" | sha256sum -c --quiet; }
hole $BB.tar.bz2 https://busybox.net/downloads/$BB.tar.bz2 b8cc24c9574d809e7279c3be349795c5d5ceb6fdf19ca709f80cde50e47de314
hole $WPA.tar.gz https://w1.fi/releases/$WPA.tar.gz 912ea06f74e30a8e36fbb68064d6cdff218d8d591db0fc5d75dee6c81ac7fc0a
C=arm-linux-gnueabi- F="-Os -march=armv5te -mtune=arm926ej-s -mfloat-abi=soft"
B=$(mktemp -d); cd $B
(
	tar xf $Q/$BB.tar.bz2; cd $BB; make allnoconfig >/dev/null
	for o in STATIC LFS ASH ASH_OPTIMIZE_FOR_SIZE ASH_ECHO ASH_TEST ASH_PRINTF FEATURE_SH_MATH SH_IS_ASH ASH_CMDCMD MOUNT FEATURE_MOUNT_FLAGS FEATURE_MOUNT_LOOP \
		CAT SLEEP LS MKDIR CP CHMOD CHROOT SWITCH_ROOT ECHO RM LN GREP HEAD TAIL SED DMESG UNAME TEST TR CUT MD5SUM DD; do
		sed -i "s/^# CONFIG_$o is not set/CONFIG_$o=y/" .config
	done
	(yes '' || true) | make oldconfig >/dev/null
	make -j4 CROSS_COMPILE=$C EXTRA_CFLAGS="$F" busybox >bb.log 2>&1 || { grep -m5 -i "error" bb.log; exit 1; }
	cp busybox $A/; cp .config /w/board/busybox.config
) &
(
	tar xf $Q/$WPA.tar.gz; cd $WPA/wpa_supplicant
	# WPA/WPA2 mit Passwort; eigene Kryptografie, damit keine weitere Bibliothek noetig ist
	cat > .config <<'X'
CONFIG_DRIVER_WEXT=y
CONFIG_CTRL_IFACE=y
CONFIG_BACKEND=file
CONFIG_TLS=internal
CONFIG_INTERNAL_LIBTOMMATH=y
CONFIG_CRYPTO=internal
CONFIG_NO_CONFIG_BLOBS=y
CONFIG_IEEE80211W=y
X
	make -j4 CC=${C}gcc EXTRA_CFLAGS="$F" LDFLAGS=-static wpa_supplicant >wpa.log 2>&1 || { grep -m5 -i "error\|undefined" wpa.log; exit 1; }
	cp wpa_supplicant $A/
) &
a=0 b=0; wait %1 || a=1; wait %2 || b=1; [ $a = 0 ] && [ $b = 0 ] || exit 1
${C}strip $A/busybox $A/wpa_supplicant; ls -l $A; ${C}readelf -A $A/busybox | grep -E "CPU_arch|FP_arch" || true
