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

# i.MX25: Interrupt liegt an, Status ist aber 0 -> Kernel schaltet den Interrupt sonst nach 100000 Mal ab
import os
q=sys.argv[2]+'/sdhci.c'; t=open(q).read()
a="""	if (!intmask || intmask == 0xffffffff) {
		result = IRQ_NONE;
		goto out;
	}

	do {
		DBG("""
assert t.count(a)==1
t=t.replace(a,"""	if (!intmask || intmask == 0xffffffff) {
		result = IRQ_NONE;
		/* i.MX25: line stuck without a status bit, re-arm the signals */
		if (!intmask && ++host->spurious_irqs % 100 == 0 &&
		    host->spurious_irqs <= 5000) {
			pr_warn_ratelimited("%s: %u spurious interrupts, ier 0x%08x present 0x%08x\\n",
					    mmc_hostname(host->mmc),
					    host->spurious_irqs, host->ier,
					    sdhci_readl(host, SDHCI_PRESENT_STATE));
			sdhci_writel(host, 0, SDHCI_SIGNAL_ENABLE);
			sdhci_writel(host, 0, SDHCI_INT_ENABLE);
			sdhci_writel(host, host->ier, SDHCI_INT_ENABLE);
			sdhci_writel(host, host->ier, SDHCI_SIGNAL_ENABLE);
			result = IRQ_HANDLED;
		}
		goto out;
	}
	host->spurious_irqs = 0;

	do {
		DBG(""")
open(q,'w').write(t)
h=sys.argv[2]+'/sdhci.h'; t=open(sys.argv[1]+'/sdhci.h').read()
a='	u32			ier;\n'; assert t.count(a)==1,'ier'
open(h,'w').write(t.replace(a,'	unsigned int spurious_irqs;	/* consecutive interrupts without status */\n'+a))
