# patch-fb.py ORIG ZIEL : Helligkeitsregler fuer imxfb und Startsequenz des Panels einbauen
import sys,shutil,os
o,z=sys.argv[1:3]; s=open(o+'/imxfb.c').read()
def r(a,b):
    global s
    assert s.count(a)==1,a; s=s.replace(a,b)
r('#include <linux/lcd.h>\n','#include <linux/lcd.h>\n#include <linux/backlight.h>\n')
r('static int imxfb_lcd_get_power(','''/* backlight driven by the LCDC contrast PWM; name as in the vendor kernel */
static int imxfb_bl_update(struct backlight_device *bl)
{
	struct imxfb_info *fbi = bl_get_data(bl);

	fbi->pwmr = (fbi->pwmr & ~0xff) | backlight_get_brightness(bl);
	writel(fbi->pwmr, fbi->regs + LCDC_PWMR);
	return 0;
}

static const struct backlight_ops imxfb_bl_ops = {
	.update_status = imxfb_bl_update,
};

static int imxfb_lcd_get_power(''')
r('	imxfb_enable_controller(fbi);\n\n	return 0;\n\nfailed_lcd:','''	imxfb_enable_controller(fbi);

	if (of_machine_is_compatible("logitech,squeezebox-radio")) {
		struct backlight_properties props = {
			.type = BACKLIGHT_RAW,
			.max_brightness = 255,
			.brightness = fbi->pwmr & 0xff,
		};
		struct backlight_device *bl;

		bl = devm_backlight_device_register(&pdev->dev, "mxc_lcdc_bl.0",
						    &pdev->dev, fbi,
						    &imxfb_bl_ops, &props);
		if (IS_ERR(bl))
			dev_warn(&pdev->dev, "no backlight: %ld\\n", PTR_ERR(bl));
	}

	return 0;

failed_lcd:''')
open(z+'/imxfb.c','w').write(s)
shutil.copy(os.path.dirname(os.path.abspath(__file__))+'/baby-panel.c',z)
m=open(o+'/Makefile').read(); a='imxfb.o\n'; assert m.count(a)==1
open(z+'/Makefile','w').write(m.replace(a,'imxfb.o baby-panel.o\n'))
