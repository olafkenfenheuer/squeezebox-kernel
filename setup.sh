#!/bin/bash
# Kernelquellen holen, pruefen, Originale der geaenderten Dateien sichern, Bau-Container erzeugen
set -e; cd "$(dirname "$0")"; V=6.18.71; S=d11c81147c62c5e79497a5b21c53e157cc76ffca768b677f52d8433664896536
[ -f linux-$V.tar.xz ] || curl -fL -o linux-$V.tar.xz https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$V.tar.xz
echo "$S  linux-$V.tar.xz" | sha256sum -c -
T=$(mktemp -d -p .); trap 'rm -rf "$T"' EXIT
tar xf linux-$V.tar.xz -C "$T"; K=$T/linux-$V
mkdir -p orig/{ath6kl,mmc,fb,input,phy,fec,ssi,sdma,codec,nand} initrd
cp $K/drivers/net/wireless/ath/ath6kl/*.[ch] orig/ath6kl/
cp $K/drivers/mmc/host/{sdhci.c,sdhci.h,sdhci-esdhc-imx.c} $K/drivers/mmc/core/sdio_ops.c orig/mmc/
cp $K/drivers/video/fbdev/{imxfb.c,Makefile} orig/fb/; cp $K/drivers/input/misc/Makefile orig/input/
cp $K/drivers/net/phy/realtek/realtek_main.c orig/phy/; cp $K/drivers/net/ethernet/freescale/fec_main.c orig/fec/
cp $K/sound/soc/fsl/{fsl_ssi.c,imx-pcm-dma.c} orig/ssi/; cp $K/drivers/dma/imx-sdma.c orig/sdma/
cp $K/sound/soc/codecs/tlv320aic3x.c orig/codec/; cp $K/drivers/mtd/nand/raw/mxc_nand.c orig/nand/
[ -d linux-$V ] || mv $K linux-$V
bash board/patchen.sh "$1"
docker build -t sbkernel -f docker/Dockerfile docker
