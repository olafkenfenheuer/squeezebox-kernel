#!/bin/bash
# spielt alle Treiber-Aenderungen ein und schreibt sie als .patch: patchen.sh [diag]
set -e; cd "$(dirname "$0")/.."; W=linux-6.18.71/drivers/net/wireless/ath/ath6kl; M=linux-6.18.71/drivers/mmc/host
python3 -I board/patch-ar6002.py orig/ath6kl $W; python3 -I board/patch-sdhci.py orig/mmc $M
diff -u orig/ath6kl $W | grep -v "^Only" > board/ath6kl-ar6002.patch || true
for f in sdhci.c sdhci.h sdhci-esdhc-imx.c; do diff -u orig/mmc/$f $M/$f || true; done > board/sdhci-imx25.patch; diff -u orig/mmc/sdio_ops.c linux-6.18.71/drivers/mmc/core/sdio_ops.c >> board/sdhci-imx25.patch || true
python3 -I board/patch-fb.py orig/fb linux-6.18.71/drivers/video/fbdev
diff -u orig/fb linux-6.18.71/drivers/video/fbdev | grep -v "^Only" > board/fb-squeezebox.patch || true
P=linux-6.18.71/drivers/net/phy/realtek; E=linux-6.18.71/drivers/net/ethernet/freescale; python3 -I board/patch-phy.py orig/phy $P orig/fec $E; { diff -u orig/phy/realtek_main.c $P/realtek_main.c; diff -u orig/fec/fec_main.c $E/fec_main.c; } > board/phy-rtl8201e.patch || true
python3 -I board/patch-ssi.py orig/ssi linux-6.18.71/sound/soc/fsl; for f in fsl_ssi.c imx-pcm-dma.c; do diff -u orig/ssi/$f linux-6.18.71/sound/soc/fsl/$f || true; done > board/ssi-squeezebox.patch
python3 -I board/patch-sdma.py orig/sdma linux-6.18.71/drivers/dma; diff -u orig/sdma/imx-sdma.c linux-6.18.71/drivers/dma/imx-sdma.c > board/sdma-iram.patch || true
python3 -I board/patch-codec.py orig/codec linux-6.18.71/sound/soc/codecs; diff -u orig/codec/tlv320aic3x.c linux-6.18.71/sound/soc/codecs/tlv320aic3x.c > board/codec-jack.patch || true
python3 -I board/patch-nand.py orig/nand linux-6.18.71/drivers/mtd/nand/raw; diff -u orig/nand/mxc_nand.c linux-6.18.71/drivers/mtd/nand/raw/mxc_nand.c > board/nand-readonly.patch || true
I=linux-6.18.71/drivers/input/misc; cp board/baby-msp430.c $I/; { cat orig/input/Makefile; echo 'obj-$(CONFIG_RTC_CLASS) += baby-msp430.o'; } > $I/Makefile
[ "$1" = diag ] && python3 -I board/diag.py; wc -l board/*.patch
sed -i -E 's/^((---|\+\+\+) [^\t]+)\t.*/\1/' board/*.patch   # Zeitstempel weg, sonst aendern sich die Dateien bei jedem Lauf
