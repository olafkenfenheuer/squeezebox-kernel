#!/bin/sh
# Mischer fuer den neuen Kernel: Namen statt Nummern. Verstaerker und Kopfhoererbuchse schaltet der Kernel.
m() { amixer -q cset name="$1" "$2"; }
m 'PCM Playback Volume' 127,127
m 'Left DAC Mux' 0; m 'Right DAC Mux' 0
m 'Left Line Mixer DACL1 Switch' on; m 'Right Line Mixer DACR1 Switch' on
m 'Line DAC Playback Volume' 118,118; m 'Line Playback Switch' on,on; m 'Line Playback Volume' 0,0
m 'Left HP Mixer DACL1 Switch' on; m 'Right HP Mixer DACR1 Switch' on
m 'HP DAC Playback Volume' 118,118; m 'HP Playback Switch' on,on; m 'HP Playback Volume' 0,0
