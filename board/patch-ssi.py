# SSI (Ton): patch-ssi.py ORIG ZIEL
import sys
o,z=sys.argv[1:3]
def e(f,rs):
    s=open(f'{o}/{f}').read()
    for a,b in rs:
        assert s.count(a)==1,(f,s.count(a),a); s=s.replace(a,b)
    open(f'{z}/{f}','w').write(s)
# Ein vorher laufendes System (RAM-Start) laesst SCR/SIER gesetzt. Der Treiber setzt nur seine eigenen Bits,
# ein uebernommenes TIE loest dann bei leerem FIFO Interrupts ohne Ende aus.
e('fsl_ssi.c',[('''	/* Set software limitations for synchronous mode except AC97 */
''','''	/* Start from a clean state: a previous kernel may have left the SSI running */
	regmap_write(ssi->regs, REG_SSI_SCR, 0);
	regmap_write(ssi->regs, REG_SSI_SIER, 0);

	/* Set software limitations for synchronous mode except AC97 */
''')])
# Der Puffer soll in den internen Speicher passen (iram am SDMA-Knoten), sonst weicht ALSA ins SDRAM aus:
# dort verliert der SDMA gelegentlich so lange den Bus, dass der FIFO leer laeuft und links/rechts tauschen.
e('imx-pcm-dma.c',[('''	.compat_filter_fn = filter,
''','''	.compat_filter_fn = filter,
	.prealloc_buffer_size = 48 * 1024,
''')])
