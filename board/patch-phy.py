# patch-phy.py ORIG ZIEL : RTL8201E (Kennung 001c.c815) mit der Grundeinstellung aus Logitechs FEC-Treiber
import sys
o,z=sys.argv[1:3]; s=open(o+'/realtek_main.c').read()
def r(a,b):
    global s
    assert s.count(a)==1,a; s=s.replace(a,b)
r('static struct phy_driver realtek_drvs[] = {\n	{\n','''/* RMII, 50 MHz TX clock driven by the PHY; lost on every hardware reset */
#define RTL8201E_TEST_REG			0x19
#define RTL8201E_TEST_RMII			BIT(10)

static int rtl8201e_config_init(struct phy_device *phydev)
{
	return phy_write(phydev, RTL8201E_TEST_REG, RTL8201E_TEST_RMII);
}

static struct phy_driver realtek_drvs[] = {
	{
		PHY_ID_MATCH_EXACT(0x001cc815),
		.name		= "RTL8201E Fast Ethernet",
		.config_init	= rtl8201e_config_init,
	}, {
''')
open(z+'/realtek_main.c','w').write(s)
# FEC: der RMII-Umsetzer (gasket) schaltet nur mit dem 50-MHz-Takt des Netzwerkchips um. Vor dessen
# Einrichtung fehlt der Takt, das Original wartet dann endlos. Bei der Verbindung laeuft fec_restart() erneut.
o,z=sys.argv[3:5]; s=open(o+'/fec_main.c').read()
r('			while (readl(fep->hwp + FEC_MIIGSK_ENR) & 4)\n				udelay(1);\n','''			/* needs the 50 MHz clock, which the PHY may not drive yet */
			for (int i = 0; readl(fep->hwp + FEC_MIIGSK_ENR) & 4; i++) {
				if (i == 1000) {
					netdev_info(ndev, "no RMII clock yet\\n");
					break;
				}
				udelay(1);
			}
''')
open(z+'/fec_main.c','w').write(s)
