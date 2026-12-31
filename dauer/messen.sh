#!/bin/bash
# messen.sh SEKUNDEN : Unterlaeufe des Tonanschlusses im laufenden Testkernel zaehlen.
# Schreibt nur in den SSI, wenn er laeuft (SSIEN): bei abgeschaltetem Takt verstellt das andere Register.
cd "$(dirname "$0")"; bash ./radio.sh "D=/sys/kernel/debug/regmap/50034000.ssi/registers; an() { case \$(grep '^10' \$D) in *[13579bdf]) return 0;; esac; return 1; }
an || { echo 'spielt nicht'; exit; }; pmem set 0x50034018 0xfff7ffff 0; s1=\$(awk '/ssi\$/{print \$2}' /proc/interrupts); u1=\$(grep -c underrun /var/log/sendspin.log); i=0; n=0
while [ \$i -lt $1 ]; do an || break; pmem set 0x50034014 0 0x300; sleep 1; an || break; v=\$(pmem r 0x50034014 4 | hexdump -v -e '1/4 \"%08x\"'); case \$v in *[13579bdf]??) n=\$((n+1));; esac; i=\$((i+1)); done
echo \"\$(grep '^2c' \$D) \$(grep '^18' \$D): \$n von \$i, signale \$(( \$(awk '/ssi\$/{print \$2}' /proc/interrupts) - s1 )), player-aussetzer \$(( \$(grep -c underrun /var/log/sendspin.log) - u1 )), last \$(cut -d' ' -f1 /proc/loadavg)\"" $(( $1 + 25 ))
