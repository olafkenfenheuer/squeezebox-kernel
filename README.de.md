# Linux 6.18 für das Logitech Squeezebox Radio

*[English](README.md)*

Ein Experiment: ein aktueller Linux-Kernel (6.18.71) auf dem **Logitech Squeezebox Radio / UE Smart
Radio** (i.MX25, ARM926, 64 MB RAM), das ab Werk mit Linux 2.6.26.8-rt16 läuft. Der neue Kernel wird
aus dem Originalsystem heraus gestartet. Es bleibt unverändert auf dem Radio und springt ein, falls er nicht startet.

> **Frühe Version.** Bisher auf einem Radio fest installiert und auf einem zweiten aus dem Arbeitsspeicher getestet.
> Benutzung auf eigene Gefahr.

## Die drei Projekte

* [squeezebox-sendspin](https://github.com/olafkenfenheuer/squeezebox-sendspin/blob/main/README.de.md): der Player: Musik, Anzeige, Tasten und Menü
* [ha-squeezebox-sendspin](https://github.com/olafkenfenheuer/ha-squeezebox-sendspin/blob/master/README.de.md): die Home-Assistant-Integration: installiert Player und Kernel und steuert das Radio
* **squeezebox-kernel** (dieses Projekt): der neue Linux-Kernel 6.18, optional

## Installieren

Am einfachsten geht es mit der Home-Assistant-Integration
[ha-squeezebox-sendspin](https://github.com/olafkenfenheuer/ha-squeezebox-sendspin) (ab v0.7.0): Sie installiert den
Player und, wenn „Neuen Linux-Kernel installieren“ eingeschaltet ist, auch diesen Kernel.

- Nur für Radios mit Squeezebox-Firmware 7.7.3 und dem WLAN-Chip AR6002. Die Integration prüft das.
- Die Dateien liegen in `/etc/neu-kernel`. Original-Kernel, System und Bootloader werden nicht angefasst.
- Beim Einschalten startet zuerst das Originalsystem und dann daraus der neue Kernel. Nach drei Fehlversuchen bleibt das
  Radio beim alten Kernel, bis es einmal stromlos war.
- **Abschalten:** `touch /etc/neu-kernel/aus` und neu starten. **Entfernen:** `rm -rf /etc/neu-kernel` und neu starten.
  Ein Werksreset entfernt ihn ebenfalls.
- Die WLAN-Firmware ist nicht im Paket: Der Kernel holt sie bei jedem Start aus dem System des Radios.

## Stand

Getestet auf zwei Radios, zusammen mit dem Player aus
[squeezebox-sendspin](https://github.com/olafkenfenheuer/squeezebox-sendspin).

| Teil | Stand |
|---|---|
| WLAN (AR6002) | läuft mit WPA2: `ath6kl` um diesen Chip erweitert; 18 Stunden ohne Trennung (noch ohne DMA). Größere Übertragungen laufen jetzt per DMA: etwa 1 MB/s bei laufender Musik, Last 60 % statt rund 70 %, zehn Downloads zu je 2 MB fehlerfrei. 60 von 60 Neustarts des Chips hintereinander kamen hoch und verbanden sich |
| LAN (RTL8201E) | läuft, 100 Mbit/s; der Wechsel zwischen Kabel und WLAN bei laufender Musik klappt |
| Ton (TLV320AIC3104) | spielt; im Mikrofonvergleich mit dem Originalsystem im Mittel höchstens 0,5 dB Unterschied in fünf Tonbereichen. Die Frequenzweiche für die Lautsprecher steckt im Player (ab v0.6.10). Den Verstärker schaltet der Kernel nur bei laufendem Ton ein |
| Kopfhörerbuchse | läuft: Erkennung durch Abfrage des Tonchips wie im Original; der Lautsprecher verstummt und kommt beim Abziehen zurück |
| Flash (NAND, UBI) | Lesen läuft: Bootloader, Kernel und System haben dieselben Prüfsummen wie im Originalsystem, cramfs und UBIFS lassen sich nur lesend einbinden. Schreiben in UBIFS klappt, das Originalsystem liest die Dateien danach richtig. Testkernel sperren den Flash (`mxc_nand.readonly=1`) |
| Originalsystem mit neuem Kernel | startet vom Flash (`WURZEL=Minuten`): cramfs und UBIFS nur lesend, alle Änderungen im Arbeitsspeicher, mit normalem Player und Einstellungen und ohne PC; `reboot` führt zum alten Kernel zurück. Bisher nur kurz getestet |
| Display | läuft, auch die Helligkeit |
| Tasten und beide Drehknöpfe | laufen |
| Lichtsensor, Uhr (MSP430) | laufen |
| Akku | läuft: Ladung, Laden und 15 Minuten Akkubetrieb; ein fast leerer Akku ist ungetestet |
| Ausschalten | läuft: `poweroff` trennt den Strom, die Ein/Aus-Taste startet das Radio wieder |
| Infrarot, Line-in | fehlen oder sind ungetestet |
| Langzeitstabilität | 18 Stunden im WLAN mit Musik: 1177 von 1177 Übertragungen zu je 2 MB richtig, kein Hänger, kein Neustart des Players, keine Lücke am Tonanschluss in 1172 Stichproben; der Player selbst meldete 26 Aussetzer; in einer späteren Aufzeichnung fielen sie mit dem Ende der Testdownloads zusammen. Mit DMA lösten zehn Downloads keinen aus. Davor 15 h 50 min ohne Musik, ebenfalls fehlerfrei. Längere Läufe stehen noch aus |

Aufbau, Bauanleitung, Hinweise und Stolperfallen stehen in der [englischen Fassung](README.md).

## Lizenz

GPL-2.0, siehe [LICENSE](LICENSE). Kein Bezug zu Logitech.
