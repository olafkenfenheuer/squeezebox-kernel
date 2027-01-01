# Codec (Kopfhoererbuchse): patch-codec.py ORIG ZIEL
# Die Buchse hat keinen Schaltkontakt am Prozessor, der Codec misst sie selbst (Register 13/14). Abfrage wie bei Logitech.
# Wird nur aktiv, wenn der Codec in der Tonkarte unter aux-devs steht.
import sys
o,z=sys.argv[1:3]; f='tlv320aic3x.c'; s=open(f'{o}/{f}').read()
def e(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a); s=s.replace(a,b)
e('''#include <sound/initval.h>
''','''#include <sound/initval.h>
#include <sound/jack.h>
''')
e('''	/* Output Common-Mode Voltage */
	u8 ocmv;
};
''','''	/* Output Common-Mode Voltage */
	u8 ocmv;

	/* headphone detection by polling */
	struct snd_soc_jack *jack;
	struct delayed_work jack_work;
	bool jack_ready;
	bool jack_armed;
	int jack_state;
};
''')
e('''	case AIC3X_RESET:
		return true;
''','''	case AIC3X_RESET:
	case AIC3X_HEADSET_DETECT_CTRL_A:
	case AIC3X_HEADSET_DETECT_CTRL_B:
		return true;
''')
e('''static const struct snd_soc_component_driver soc_component_dev_aic3x = {
	.set_bias_level		= aic3x_set_bias_level,
	.probe			= aic3x_component_probe,
''','''#define AIC3X_JACK_POLL		msecs_to_jiffies(250)
#define AIC3X_JACK_AC_COUPLED	BIT(7)
#define AIC3X_JACK_DETECTED	BIT(4)

static struct snd_soc_jack_pin aic3x_jack_pins[] = {
	{ .pin = "Headphone Jack", .mask = SND_JACK_HEADPHONE },
	{ .pin = "Speaker", .mask = SND_JACK_HEADPHONE, .invert = 1 },
};

static void aic3x_jack_work(struct work_struct *work)
{
	struct aic3x_priv *aic3x = container_of(work, struct aic3x_priv,
						jack_work.work);
	struct snd_soc_component *component = aic3x->component;
	struct snd_soc_dapm_context *dapm;
	int state;

	/* the card probes the jack before this component */
	if (!component || !component->card || !snd_soc_card_is_instantiated(component->card))
		goto again;

	if (!aic3x->jack_ready) {
		/* detection needs the microphone bias and a powered codec */
		dapm = snd_soc_component_get_dapm(component);
		snd_soc_dapm_force_enable_pin(dapm, "Mic Bias");
		snd_soc_dapm_sync(dapm);
		aic3x->jack_ready = true;
	}

	if (!aic3x->jack_armed) {
		/* the result is sticky: restart the detection to clear it */
		snd_soc_component_write(component, AIC3X_HEADSET_DETECT_CTRL_B,
					AIC3X_JACK_AC_COUPLED);
		snd_soc_component_write(component, AIC3X_HEADSET_DETECT_CTRL_A, 0);
		snd_soc_component_write(component, AIC3X_HEADSET_DETECT_CTRL_A,
					AIC3X_HEADSET_DETECT_ENABLED);
		aic3x->jack_armed = true;
		goto again;
	}

	state = !!(snd_soc_component_read(component, AIC3X_HEADSET_DETECT_CTRL_B) &
		   AIC3X_JACK_DETECTED);
	if (state != aic3x->jack_state) {
		aic3x->jack_state = state;
		aic3x->jack_armed = false;
		snd_soc_jack_report(aic3x->jack, state ? SND_JACK_HEADPHONE : 0,
				    SND_JACK_HEADPHONE);
	}
again:
	queue_delayed_work(system_power_efficient_wq, &aic3x->jack_work,
			   AIC3X_JACK_POLL);
}

static int aic3x_set_jack(struct snd_soc_component *component,
			  struct snd_soc_jack *jack, void *data)
{
	struct aic3x_priv *aic3x = snd_soc_component_get_drvdata(component);
	int ret;

	if (!jack || aic3x->jack)
		return 0;

	ret = snd_soc_jack_add_pins(jack, ARRAY_SIZE(aic3x_jack_pins),
				    aic3x_jack_pins);
	if (ret)
		return ret;

	aic3x->jack = jack;
	INIT_DELAYED_WORK(&aic3x->jack_work, aic3x_jack_work);
	queue_delayed_work(system_power_efficient_wq, &aic3x->jack_work,
			   AIC3X_JACK_POLL);
	return 0;
}

static int aic3x_get_jack_type(struct snd_soc_component *component)
{
	return SND_JACK_HEADPHONE;
}

static void aic3x_component_remove(struct snd_soc_component *component)
{
	struct aic3x_priv *aic3x = snd_soc_component_get_drvdata(component);

	if (aic3x->jack)
		cancel_delayed_work_sync(&aic3x->jack_work);
	aic3x->jack = NULL;
	aic3x->jack_ready = false;
	aic3x->jack_armed = false;
	aic3x->jack_state = 0;
}

static const struct snd_soc_component_driver soc_component_dev_aic3x = {
	.set_bias_level		= aic3x_set_bias_level,
	.probe			= aic3x_component_probe,
	.remove			= aic3x_component_remove,
	.set_jack		= aic3x_set_jack,
	.get_jack_type		= aic3x_get_jack_type,
''')
open(f'{z}/{f}','w').write(s)
