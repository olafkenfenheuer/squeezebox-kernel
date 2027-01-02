# Setzt das Wurzelverzeichnis unter /r zusammen: cramfs (nur lesen), darueber /neu, darueber die Dateien im Flash.
# Aufruf mit SCHREIBEN=1: Aenderungen landen im Flash (ubifs), sonst im Arbeitsspeicher.
# ubifs-Wurzel selbst kann nicht die obere Schicht sein (workdir muss daneben liegen): je Verzeichnis ein overlay.
# Erwartet: /r cramfs, /s ubifs, /t tmpfs mit /t/neu
wurzel_bauen() {
	for d in etc usr root; do
		mkdir -p /t/neu/$d /t/o/$d /t/w/$d
		if [ "$SCHREIBEN" = 1 ]; then
			mkdir -p /s/$d /s/.neu-arbeit/$d || return 1
			mount -t overlay -o lowerdir=/t/neu/$d:/r/$d,upperdir=/s/$d,workdir=/s/.neu-arbeit/$d overlay /r/$d || return 1
		else
			mkdir -p /t/leer/$d; u=/s/$d; [ -d $u ] || u=/t/leer/$d
			mount -t overlay -o lowerdir=$u:/t/neu/$d:/r/$d,upperdir=/t/o/$d,workdir=/t/w/$d overlay /r/$d || return 1
		fi
	done
	mount -t overlay -o ro,lowerdir=/t/neu/lib:/r/lib overlay /r/lib || return 1
}
