# mac.py EIN MAC AUS : setzt die WLAN-Adresse des Radios in das fertige Startmodul ein (Platzhalter gleicher Laenge)
import sys
d = open(sys.argv[1], 'rb').read(); alt = b'ath6kl_core.mac=00:04:20:00:00:00'
if d.count(alt) != 1: sys.exit('Platzhalter nicht genau einmal gefunden')
open(sys.argv[3], 'wb').write(d.replace(alt, b'ath6kl_core.mac=' + sys.argv[2].encode()))
