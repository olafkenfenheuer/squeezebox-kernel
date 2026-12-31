# i.MX25: ohne DMA wie Logitechs Kernel. Aufruf: patch-sdhci.py ORIGORDNER ZIELORDNER
import sys
o,z=sys.argv[1:3]
s=open(o+'/sdhci-esdhc-imx.c').read(); a='	err = sdhci_add_host(host);\n'
if a not in s: a='	err = __sdhci_add_host(host);\n'
assert s.count(a)==1
s=s.replace(a,'''	/* the vendor kernel used PIO only on this SoC */
	if (is_imx25_esdhc(imx_data))
		host->quirks |= SDHCI_QUIRK_BROKEN_DMA |
				SDHCI_QUIRK_BROKEN_ADMA;

'''+a)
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
open(q,'w').write(t)
open(z+'/sdhci.h','w').write(open(o+'/sdhci.h').read())
