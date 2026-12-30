#!/bin/bash
# baut zImage + angehaengten Device Tree; laeuft im Container
set -e
export ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- KBUILD_BUILD_USER=build KBUILD_BUILD_HOST=squeezebox KBUILD_OUTPUT=/w/out-sb
cd /w/linux-6.18.71; mkdir -p $KBUILD_OUTPUT
D=arch/arm/boot/dts/nxp/imx; cp /w/board/imx25-squeezebox-radio.dts /w/board/pins.dtsi $D/
make allnoconfig KCONFIG_ALLCONFIG=/w/board/squeezebox.config >/dev/null
echo "== nicht uebernommen:"; grep -E '^CONFIG_.*=[ym]' /w/board/squeezebox.config | while read l; do grep -qxF "$l" $KBUILD_OUTPUT/.config || echo "  $l"; done
[ "$1" = config ] && exit
make -j7 zImage nxp/imx/imx25-squeezebox-radio.dtb nxp/imx/imx25-pdk.dtb modules
