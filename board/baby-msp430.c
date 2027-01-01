// SPDX-License-Identifier: GPL-2.0-only
/*
 * Squeezebox Radio helper controller (MSP430 at I2C address 0x10):
 * rotary encoders, infrared receiver, ambient light, battery state, clock.
 *
 * Based on the vendor driver, Copyright 2009 Logitech
 * (Richard Titmuss <richard_titmuss@logitech.com>).
 *
 * Left out on purpose: reprogramming the controller and writing its battery
 * values.
 */
#include <linux/hwmon-sysfs.h>
#include <linux/i2c.h>
#include <linux/input.h>
#include <linux/interrupt.h>
#include <linux/delay.h>
#include <linux/module.h>
#include <linux/reboot.h>
#include <linux/rtc.h>
#include <linux/unaligned.h>

#define REG_VERSION	2
#define REG_FLAGS	10
#define FLAG_NAV	BIT(0)
#define FLAG_VOL	BIT(1)
#define FLAG_IR		BIT(2)
#define FLAG_BATTERY	BIT(4)
#define REG_NAV		20
#define REG_VOL		21
#define REG_IR		30
#define REG_TIME	70
#define REG_KILL	99
#define KILL_POWER_OFF	0xde

#define MAX_FAILURES	10
#define PAUSE		(10 * HZ)

struct baby_msp430 {
	struct i2c_client *client;
	struct input_dev *input;
	struct rtc_device *rtc;
	struct delayed_work resume;
	int failures;
	bool battery_toggle;
};

static int baby_msp430_read(struct i2c_client *client, u8 reg, u8 len, u8 *val)
{
	int ret = i2c_smbus_read_i2c_block_data(client, reg, len, val);

	if (ret < 0)
		return ret;
	return ret == len ? 0 : -EIO;
}

static void baby_msp430_resume_irq(struct work_struct *work)
{
	struct baby_msp430 *msp = container_of(to_delayed_work(work),
					       struct baby_msp430, resume);

	msp->failures = 0;
	enable_irq(msp->client->irq);
}

static irqreturn_t baby_msp430_irq(int irq, void *dev_id)
{
	struct baby_msp430 *msp = dev_id;
	struct i2c_client *client = msp->client;
	int flags = i2c_smbus_read_byte_data(client, REG_FLAGS);
	u8 nav, vol, ir[4];

	/* the line is level triggered: do not spin on a stuck controller */
	if (flags <= 0) {
		if (++msp->failures >= MAX_FAILURES) {
			dev_warn_ratelimited(&client->dev,
					     "no usable interrupt flags (%d), pausing\n",
					     flags);
			disable_irq_nosync(irq);
			schedule_delayed_work(&msp->resume, PAUSE);
		} else {
			msleep(20);
		}
		return IRQ_HANDLED;
	}
	msp->failures = 0;

	/* the vendor user space expects a toggling switch on battery changes */
	if (flags & FLAG_BATTERY) {
		msp->battery_toggle = !msp->battery_toggle;
		input_report_switch(msp->input, 1, msp->battery_toggle);
	}
	if (flags & (FLAG_NAV | FLAG_VOL)) {
		if (!baby_msp430_read(client, REG_NAV, 1, &nav))
			input_report_rel(msp->input, REL_WHEEL, (s8)nav);
		if (!baby_msp430_read(client, REG_VOL, 1, &vol))
			input_report_rel(msp->input, REL_MISC, (s8)vol);
	}
	if ((flags & FLAG_IR) && !baby_msp430_read(client, REG_IR, 4, ir))
		input_event(msp->input, EV_MSC, MSC_RAW, get_unaligned_le32(ir));
	input_sync(msp->input);
	return IRQ_HANDLED;
}

static ssize_t reg_show(struct device *dev, struct device_attribute *attr,
			char *buf)
{
	struct sensor_device_attribute_2 *a = to_sensor_dev_attr_2(attr);
	u8 val[4] = {};
	int ret = baby_msp430_read(to_i2c_client(dev), a->index, a->nr, val);

	if (ret)
		return ret;
	return sysfs_emit(buf, "%u\n", get_unaligned_le32(val));
}

/* names as in the vendor driver */
static SENSOR_DEVICE_ATTR_2_RO(fw, reg, 2, REG_VERSION);
static SENSOR_DEVICE_ATTR_2_RO(ambient, reg, 4, 40);
static SENSOR_DEVICE_ATTR_2_RO(battery_charge, reg, 2, 50);
static SENSOR_DEVICE_ATTR_2_RO(battery_capacity, reg, 2, 52);
static SENSOR_DEVICE_ATTR_2_RO(battery_voltage, reg, 2, 55);
static SENSOR_DEVICE_ATTR_2_RO(sys_voltage, reg, 2, 57);
static SENSOR_DEVICE_ATTR_2_RO(battery_discharge_rate, reg, 2, 58);
static SENSOR_DEVICE_ATTR_2_RO(battery_charge_rate, reg, 2, 60);
static SENSOR_DEVICE_ATTR_2_RO(battery_temperature, reg, 2, 62);
static SENSOR_DEVICE_ATTR_2_RO(wall_voltage, reg, 2, 63);
static SENSOR_DEVICE_ATTR_2_RO(charger_event, reg, 2, 64);
static SENSOR_DEVICE_ATTR_2_RO(charger_state, reg, 2, 65);
static SENSOR_DEVICE_ATTR_2_RO(power_mode, reg, 2, 66);

static struct attribute *baby_msp430_attrs[] = {
	&sensor_dev_attr_fw.dev_attr.attr,
	&sensor_dev_attr_ambient.dev_attr.attr,
	&sensor_dev_attr_battery_charge.dev_attr.attr,
	&sensor_dev_attr_battery_capacity.dev_attr.attr,
	&sensor_dev_attr_battery_voltage.dev_attr.attr,
	&sensor_dev_attr_sys_voltage.dev_attr.attr,
	&sensor_dev_attr_battery_discharge_rate.dev_attr.attr,
	&sensor_dev_attr_battery_charge_rate.dev_attr.attr,
	&sensor_dev_attr_battery_temperature.dev_attr.attr,
	&sensor_dev_attr_wall_voltage.dev_attr.attr,
	&sensor_dev_attr_charger_event.dev_attr.attr,
	&sensor_dev_attr_charger_state.dev_attr.attr,
	&sensor_dev_attr_power_mode.dev_attr.attr,
	NULL
};
ATTRIBUTE_GROUPS(baby_msp430);

static int baby_msp430_read_time(struct device *dev, struct rtc_time *tm)
{
	u8 val[4];
	int ret = baby_msp430_read(to_i2c_client(dev), REG_TIME, 4, val);

	if (ret)
		return ret;
	rtc_time64_to_tm(get_unaligned_le32(val), tm);
	return 0;
}

static int baby_msp430_set_time(struct device *dev, struct rtc_time *tm)
{
	u8 val[4];

	put_unaligned_le32(rtc_tm_to_time64(tm), val);
	return i2c_smbus_write_i2c_block_data(to_i2c_client(dev), REG_TIME, 4,
					      val);
}

static const struct rtc_class_ops baby_msp430_rtc_ops = {
	.read_time = baby_msp430_read_time,
	.set_time = baby_msp430_set_time,
};

static void baby_msp430_stop(void *data)
{
	struct baby_msp430 *msp = data;

	/* balance the disable if a pause was pending */
	if (cancel_delayed_work_sync(&msp->resume))
		enable_irq(msp->client->irq);
}

/* runs with interrupts off, the I2C controller then works by polling */
static int baby_msp430_power_off(struct sys_off_data *data)
{
	struct baby_msp430 *msp = data->cb_data;
	int i;

	for (i = 0; i < 20; i++) {
		i2c_smbus_write_byte_data(msp->client, REG_KILL, KILL_POWER_OFF);
		mdelay(100);
	}

	return NOTIFY_DONE;
}

static int baby_msp430_probe(struct i2c_client *client)
{
	struct device *dev = &client->dev;
	struct baby_msp430 *msp;
	u8 fw[2];
	int ret;

	ret = baby_msp430_read(client, REG_VERSION, 2, fw);
	if (ret)
		return dev_err_probe(dev, ret, "controller does not answer\n");

	msp = devm_kzalloc(dev, sizeof(*msp), GFP_KERNEL);
	if (!msp)
		return -ENOMEM;
	msp->client = client;
	INIT_DELAYED_WORK(&msp->resume, baby_msp430_resume_irq);
	i2c_set_clientdata(client, msp);

	msp->input = devm_input_allocate_device(dev);
	if (!msp->input)
		return -ENOMEM;
	msp->input->name = "msp430";
	msp->input->id.bustype = BUS_I2C;
	input_set_capability(msp->input, EV_MSC, MSC_RAW);
	input_set_capability(msp->input, EV_REL, REL_WHEEL);
	input_set_capability(msp->input, EV_REL, REL_MISC);
	input_set_capability(msp->input, EV_SW, 1);
	ret = input_register_device(msp->input);
	if (ret)
		return ret;

	msp->rtc = devm_rtc_allocate_device(dev);
	if (IS_ERR(msp->rtc))
		return PTR_ERR(msp->rtc);
	msp->rtc->ops = &baby_msp430_rtc_ops;
	msp->rtc->range_max = U32_MAX;
	ret = devm_rtc_register_device(msp->rtc);
	if (ret)
		return ret;

	ret = devm_request_threaded_irq(dev, client->irq, NULL, baby_msp430_irq,
					IRQF_TRIGGER_LOW | IRQF_ONESHOT,
					"msp430", msp);
	if (ret)
		return dev_err_probe(dev, ret, "no interrupt\n");
	ret = devm_add_action_or_reset(dev, baby_msp430_stop, msp);
	if (ret)
		return ret;

	ret = devm_register_sys_off_handler(dev, SYS_OFF_MODE_POWER_OFF,
					    SYS_OFF_PRIO_DEFAULT,
					    baby_msp430_power_off, msp);
	if (ret)
		return ret;

	dev_info(dev, "firmware %u\n", get_unaligned_le16(fw));
	return 0;
}

static const struct of_device_id baby_msp430_of_match[] = {
	{ .compatible = "logitech,baby-msp430" },
	{ }
};
MODULE_DEVICE_TABLE(of, baby_msp430_of_match);

static struct i2c_driver baby_msp430_driver = {
	.driver = {
		.name = "msp430",
		.of_match_table = baby_msp430_of_match,
		.dev_groups = baby_msp430_groups,
	},
	.probe = baby_msp430_probe,
};
module_i2c_driver(baby_msp430_driver);

MODULE_DESCRIPTION("Squeezebox Radio helper controller");
MODULE_LICENSE("GPL");
