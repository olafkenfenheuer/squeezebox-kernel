# i.MX25: SDMA ab 512 Byte, darunter PIO (kurze Lesezugriffe per DMA liefern falsche Daten); abschaltbar mit sdhci_esdhc_imx.imx25_dma=0, wirkt beim Binden. Aufruf: patch-sdhci.py ORIGORDNER ZIELORDNER
import sys
o,z=sys.argv[1:3]
s=open(o+'/sdhci-esdhc-imx.c').read(); a='	err = sdhci_add_host(host);\n'
if a not in s: a='	err = __sdhci_add_host(host);\n'
assert s.count(a)==1
s=s.replace(a,'''	/* ADMA is broken, SDMA returns wrong data for short reads */
	if (is_imx25_esdhc(imx_data)) {
		host->quirks |= SDHCI_QUIRK_BROKEN_ADMA;
		if (!imx25_dma)
			host->quirks |= SDHCI_QUIRK_BROKEN_DMA;
		host->dma_min_len = imx25_dma_min;
	}

'''+a)
b='#define DRIVER_NAME "sdhci-esdhc-imx"\n'; assert s.count(b)==1
s=s.replace(b,b+'''
static bool imx25_dma = true;
module_param(imx25_dma, bool, 0644);
MODULE_PARM_DESC(imx25_dma, "Use SDMA on i.MX25 (default: on)");
static uint imx25_dma_min = 512;
module_param(imx25_dma_min, uint, 0644);
MODULE_PARM_DESC(imx25_dma_min, "Shorter transfers use PIO on i.MX25");

''')
open(z+'/sdhci-esdhc-imx.c','w').write(s)
s=open(o+'/sdhci.c').read()
a='	if (intmask & SDHCI_INT_DATA_TIMEOUT) {\n		host->data->error = -ETIMEDOUT;'
assert s.count(a)==1
s=s.replace(a,"""	/* transfer complete takes precedence over data timeout */
	if (intmask & SDHCI_INT_DATA_END)
		intmask &= ~SDHCI_INT_DATA_TIMEOUT;

"""+a)
open(z+'/sdhci.c','w').write(s)
s=open(o+'/sdio_ops.c').read()
i=s.index('int mmc_io_rw_extended('); a='	cmd.opcode = SD_IO_RW_EXTENDED;\n'
assert s.count(a)==1 and s.index(a)>i
s=s.replace(a,a+'	/* safe to repeat: without a response no data was transferred */\n	cmd.retries = 3;\n')
open(z+'/../core/sdio_ops.c','w').write(s)

# Schreibbefehl ohne Antwort: der eSDHC meldet dauernd "Puffer frei", sdhci ignoriert das bis zum Reset, der im
# Thread laeuft und wegen der Interrupts nie drankommt -> Kernel schaltet den Interrupt ab. Also PIO-Signale sperren.
q=z+'/sdhci.c'; t=open(q).read(); i=t.index('static void sdhci_data_irq(')
a="""		if (host->pending_reset)
			return;
"""
j=t.index(a,i); assert j<t.index('\n}\n',i)
t=t[:j]+"""		if (host->pending_reset) {
			/*
			 * i.MX25: "buffer ready" is raised again at once while
			 * the failed transfer is still armed, which starves the
			 * thread doing the reset. The next request enables the
			 * PIO interrupts again.
			 */
			if (intmask & (SDHCI_INT_DATA_AVAIL | SDHCI_INT_SPACE_AVAIL)) {
				host->ier &= ~(SDHCI_INT_DATA_AVAIL |
					       SDHCI_INT_SPACE_AVAIL);
				sdhci_writel(host, host->ier, SDHCI_INT_ENABLE);
				sdhci_writel(host, host->ier, SDHCI_SIGNAL_ENABLE);
			}
			return;
		}
"""+t[j+len(a):]

# DMA erst ab einer Mindestlaenge (wie im Herstellertreiber) und Cache-Abgleich nur fuer die uebertragenen Bytes
def e(a,b):
    global t
    assert t.count(a)==1,(t.count(a),a); t=t.replace(a,b)
e("""		host->flags |= SDHCI_REQ_USE_DMA;

		/*
		 * FIXME:""","""		host->flags |= SDHCI_REQ_USE_DMA;

		if (data->blksz * data->blocks < host->dma_min_len)
			host->flags &= ~SDHCI_REQ_USE_DMA;

		/*
		 * FIXME:""")
e("""					   host->bounce_addr,
					   host->bounce_buffer_size,
					   mmc_get_dma_dir(data));""","""					   host->bounce_addr,
					   length,
					   mmc_get_dma_dir(data));""")
e("""							host->bounce_addr,
							host->bounce_buffer_size,
							DMA_FROM_DEVICE);""","""							host->bounce_addr,
							length,
							DMA_FROM_DEVICE);""")
e("""							host->bounce_addr,
							host->bounce_buffer_size,
							mmc_get_dma_dir(data));""","""							host->bounce_addr,
							data->blksz * data->blocks,
							mmc_get_dma_dir(data));""")
# i.MX25 meldet DMA_END auch am Ende der Daten: dann keine neue Adresse setzen
e("""		if (intmask & SDHCI_INT_DMA_END) {
			dma_addr_t dmastart, dmanow;
""","""		if ((intmask & SDHCI_INT_DMA_END) &&
		    !(intmask & SDHCI_INT_DATA_END)) {
			dma_addr_t dmastart, dmanow;
""")
e("""			host->data->bytes_xfered = dmanow - dmastart;
			DBG("DMA base %pad, transferred 0x%06x bytes, next %pad\\n",
			    &dmastart, host->data->bytes_xfered, &dmanow);
			sdhci_set_sdma_addr(host, dmanow);
""","""			/* i.MX25 also raises this once all data is moved */
			if (dmanow - dmastart <
			    host->data->blksz * host->data->blocks) {
				host->data->bytes_xfered = dmanow - dmastart;
				DBG("DMA base %pad, transferred 0x%06x bytes, next %pad\\n",
				    &dmastart, host->data->bytes_xfered, &dmanow);
				sdhci_set_sdma_addr(host, dmanow);
			}
""")
open(q,'w').write(t)
h=open(o+'/sdhci.h').read(); a='	unsigned int bounce_buffer_size;\n'; assert h.count(a)==1
open(z+'/sdhci.h','w').write(h.replace(a,a+'	unsigned int dma_min_len;	/* shorter transfers use PIO */\n'))
