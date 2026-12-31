# Nur Diagnose: SDIO-Fehler mitschreiben
b='linux-6.18.71/'
p=b+'drivers/net/wireless/ath/ath6kl/sdio.c'; s=open(p).read()
a='static int ath6kl_sdio_io(struct sdio_func *func, u32 request, u32 addr,\n\t\t\t  u8 *buf, u32 len)\n'
assert s.count(a)==1
i=s.index(a); j=s.index('\n}\n',i)+3
s=s[:i]+s[i:j].replace('ath6kl_sdio_io(','__ath6kl_sdio_io(',1)+'''
static int ath6kl_sdio_io(struct sdio_func *func, u32 request, u32 addr,
			  u8 *buf, u32 len)
{
	int ret, i;

	for (i = 0; i < 1; i++) {
		ret = __ath6kl_sdio_io(func, request, addr, buf, len);
		if (!ret)
			break;
		pr_info("DIAG sdio %s addr 0x%x len %u versuch %d: %d\\n",
			request & HIF_WRITE ? "wr" : "rd", addr, len, i, ret);
		if (in_interrupt())
			break;
		mdelay(2);
	}
	return ret;
}
'''+s[j:]
open(p,'w').write(s)
import os,shutil
p=b+'drivers/mmc/host/sdhci.c'
if not os.path.exists('orig/mmc/sdhci.c'): shutil.copy(p,'orig/mmc/sdhci.c')
s=open(p).read()
a='	if (intmask & (SDHCI_INT_TIMEOUT | SDHCI_INT_CRC |\n		       SDHCI_INT_END_BIT | SDHCI_INT_INDEX)) {\n'
assert s.count(a)==1
s=s.replace(a,a+'		if (host->cmd->opcode == 53)\n			pr_info("DIAG cmd53 arg 0x%08x int 0x%08x present 0x%08x clk 0x%04x\\n", host->cmd->arg, intmask, sdhci_readl(host, SDHCI_PRESENT_STATE), sdhci_readw(host, SDHCI_CLOCK_CONTROL));\n')
a='	if (intmask & SDHCI_INT_DATA_TIMEOUT) {\n		host->data->error = -ETIMEDOUT;'
assert s.count(a)==1,s.count(a)
s=s.replace(a,'	if (intmask & (SDHCI_INT_DATA_TIMEOUT | SDHCI_INT_DATA_CRC | SDHCI_INT_DATA_END_BIT))\n		pr_info("DIAG daten int 0x%08x present 0x%08x\\n", intmask, sdhci_readl(host, SDHCI_PRESENT_STATE));\n'+a)
a='				host->ier &= ~(SDHCI_INT_DATA_AVAIL |\n'
assert s.count(a)==1
s=s.replace(a,'				pr_info("DIAG maske int 0x%08x\\n", intmask);\n'+a)
open(p,'w').write(s)
