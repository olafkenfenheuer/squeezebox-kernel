// SPDX-License-Identifier: GPL-2.0+
/* Startsequenz des Displays (NT39116) im Squeezebox Radio: 9-Bit-SPI ueber GPIOs.
 * Werte und Zeiten aus Logitechs mx25_baby_gpio.c */
#include <linux/delay.h>
#include <linux/gpio/consumer.h>
#include <linux/module.h>
#include <linux/of.h>
#include <linux/platform_device.h>

#define CMD	0x100	/* Beginn eines Befehls */
#define WAIT_MS	0x8000

static const u16 baby_panel_seq[] = {
	CMD | 0x11, WAIT_MS | 200,			/* Sleep out */
	CMD | 0xc0, 0x0a,				/* Power control 1-5 */
	CMD | 0xc1, 0x06, 0x06, 0x06,
	CMD | 0xc2, 0x55, 0x00,
	CMD | 0xc3, 0x55, 0x00,
	CMD | 0xc4, 0x55, 0x00,
	CMD | 0xc5, 0x27, 0x34,				/* VCOM */
	CMD | 0xc7, 0x40,
	CMD | 0xe0, 0x0d, 0x0f, 0x13, 0x0c, 0x15, 0x17, 0x3b, 0x8c, 0x4d,
		    0x0b, 0x1e, 0x25, 0x1c, 0x23, 0x37,	/* Gamma + */
	CMD | 0xe1, 0x0d, 0x1f, 0x26, 0x0a, 0x11, 0x13, 0x3a, 0x37, 0x4c,
		    0x09, 0x1a, 0x23, 0x33, 0x37, 0x37,	/* Gamma - */
	CMD | 0x26, 0x10,
	CMD | 0xb0, 0x0c,				/* Interface, Novatek-Erratum */
	CMD | 0xb1, 0x6a, 0x15,
	CMD | 0xb2, 0x6a, 0x15,
	CMD | 0xb3, 0x6a, 0x15,
	CMD | 0xb6, 0x01, 0x04,
	CMD | 0x29,					/* Display on */
};

static int baby_panel_probe(struct platform_device *pdev)
{
	struct device *dev = &pdev->dev;
	struct gpio_desc *reset, *cs, *sck, *mosi;
	int i, bit;

	reset = devm_gpiod_get(dev, "reset", GPIOD_OUT_LOW);
	cs = devm_gpiod_get(dev, "cs", GPIOD_OUT_LOW);
	sck = devm_gpiod_get(dev, "sck", GPIOD_OUT_LOW);
	mosi = devm_gpiod_get(dev, "mosi", GPIOD_OUT_LOW);
	if (IS_ERR(reset) || IS_ERR(cs) || IS_ERR(sck) || IS_ERR(mosi))
		return dev_err_probe(dev, -EINVAL, "GPIOs fehlen\n");

	udelay(11);
	gpiod_set_value_cansleep(reset, 1);
	udelay(11);
	gpiod_set_value_cansleep(reset, 0);
	msleep(6);

	for (i = 0; i < ARRAY_SIZE(baby_panel_seq); i++) {
		u16 w = baby_panel_seq[i];

		if (w & WAIT_MS) {
			msleep(w & 0x7fff);
			continue;
		}
		w ^= CMD;	/* auf der Leitung: 0 = Befehl, 1 = Parameter */
		if (!(w & CMD)) {
			gpiod_set_value_cansleep(cs, 0);
			udelay(10);
			gpiod_set_value_cansleep(cs, 1);
			udelay(10);
		}
		for (bit = 8; bit >= 0; bit--) {
			gpiod_set_value_cansleep(mosi, (w >> bit) & 1);
			udelay(1);
			gpiod_set_value_cansleep(sck, 1);
			udelay(1);
			gpiod_set_value_cansleep(sck, 0);
		}
		udelay(1);
	}
	dev_info(dev, "Display eingeschaltet\n");
	return 0;
}

static const struct of_device_id baby_panel_of[] = {
	{ .compatible = "logitech,baby-panel" }, { }
};
MODULE_DEVICE_TABLE(of, baby_panel_of);

static struct platform_driver baby_panel_driver = {
	.probe = baby_panel_probe,
	.driver = { .name = "baby-panel", .of_match_table = baby_panel_of },
};
module_platform_driver(baby_panel_driver);
MODULE_DESCRIPTION("Logitech Squeezebox Radio panel init");
MODULE_LICENSE("GPL");
