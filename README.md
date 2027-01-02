# Linux 6.18 for the Logitech Squeezebox Radio

*[Deutsch](README.de.md)*

An experiment: a current mainline kernel (6.18.71) on the **Logitech Squeezebox Radio / UE Smart
Radio** (i.MX25, ARM926, 64 MB RAM), which ships with Linux 2.6.26.8-rt16. The new kernel is started
from the original system, which stays on the radio unchanged and takes over if the new kernel fails.

> **Early version.** Installed permanently on one radio so far, and tested on a second one from RAM. Use at your own risk.

## The three projects

* [squeezebox-sendspin](https://github.com/olafkenfenheuer/squeezebox-sendspin): the player: music, display, buttons and menu
* [ha-squeezebox-sendspin](https://github.com/olafkenfenheuer/ha-squeezebox-sendspin): the Home Assistant integration: installs player and kernel and controls the radio
* **squeezebox-kernel** (this project): the new Linux kernel 6.18, optional

## Installing

The easiest way is the Home Assistant integration
[ha-squeezebox-sendspin](https://github.com/olafkenfenheuer/ha-squeezebox-sendspin) (v0.7.0 or later): it installs the
player and, if "Install the new Linux kernel" is switched on, this kernel as well.

- Only for radios with Squeezebox firmware 7.7.3 and the AR6002 Wi-Fi chip. The integration checks this.
- The files go to `/etc/neu-kernel`. Original kernel, system and boot loader are not touched.
- At power-on the original system starts first and then launches the new kernel. After three failed attempts the radio
  stays on the old kernel until its power is cut.
- **Switch off:** `touch /etc/neu-kernel/aus` and reboot. **Remove:** `rm -rf /etc/neu-kernel` and reboot. A factory
  reset removes it as well.
- The Wi-Fi firmware is not part of the package: the kernel takes it from the radio's own system at every start.

## Status

Tested on two radios, together with the player from
[squeezebox-sendspin](https://github.com/olafkenfenheuer/squeezebox-sendspin).

| Part | Status |
|---|---|
| Wi-Fi (AR6002) | works with WPA2: `ath6kl` extended for this chip; 18 hours without a disconnect (before DMA was added). Larger transfers now use DMA: about 1 MB/s while music plays, load 60 % instead of about 70 %, ten downloads of 2 MB correct. 60 of 60 chip restarts in a row came up and connected |
| Ethernet (RTL8201E) | works, 100 Mbit/s; switching between cable and Wi-Fi while playing works |
| Sound (TLV320AIC3104) | plays; a microphone comparison with the original system differs by at most 0.5 dB on average in five bands. The speaker crossover is part of the player (v0.6.10 or later). The kernel switches the amplifier on only while sound is playing |
| Headphone socket | works: detected by polling the codec, as in the original; the speaker goes silent and returns when unplugged |
| Flash (NAND, UBI) | reading works: boot loader, kernel and system volumes have the same checksums as on the original system, cramfs and UBIFS mount read-only. Writing to UBIFS works and the original system reads the files back correctly. Test kernels lock the flash (`mxc_nand.readonly=1`) |
| Original system on the new kernel | starts from flash (`WURZEL=minutes`): cramfs and UBIFS read-only, all changes in RAM, with the normal player and settings and without a PC; `reboot` returns to the old kernel. Tested briefly so far |
| Display | works, including brightness |
| Keys and both knobs | work |
| Light sensor, clock (MSP430) | work |
| Battery | works: charge, charging and running on battery for 15 minutes; a nearly empty battery is untested |
| Power-off | works: `poweroff` cuts the power, the power key starts the radio again |
| Infrared, line-in | missing or untested |
| Long-term stability | 18 hours on Wi-Fi with music: 1177 of 1177 transfers of 2 MB correct, no hang, no player restart, no gap at the sound interface in 1172 samples; the player itself logged 26 underruns; in a later recording they coincided with the end of the test downloads. With DMA, ten downloads caused none. Before that 15 h 50 min without music, also without errors. Longer runs are still open |

## Layout

- `board/` – device tree, kernel configuration and driver changes
  - `patch-*.py` make the changes, the `*.patch` files show them as diffs
  - `baby-msp430.c` – knobs, light sensor, battery, clock; deliberately cannot reprogram the controller
  - `baby-panel.c` – power-on sequence of the display panel
- `board/wurzel/` – start stage and replacement files for running the original system from flash on the new kernel
- `board/fest/` – permanent installation: start stage, fallback, packaging
- `board/werkzeuge.sh` – builds busybox and wpa_supplicant from source for the package
- `ramboot/` – module that starts a kernel from RAM out of 2.6.26.8-rt16 (which has no kexec), plus helpers
- `dauer/` – test scripts: endurance, music, display, keys, overnight run, cable/Wi-Fi switching, audio FIFO underruns, listening with a microphone (stores levels only, no recordings), Wi-Fi chip restarts (`CHIP=60 board/lauf.sh IP`), light monitoring in normal use (`alltag.sh`)
- `stock/iomux.txt` – pin registers read from a running radio; `board/pins.py` generates `pins.dtsi` from it

Comments and script output are in German.

## Building

Needs Docker, Python 3 with `paramiko`, and about 3 GB of disk space.

```bash
./setup.sh        # fetches and verifies the kernel, applies the changes, builds the container
docker run --rm -u $(id -u):$(id -g) -v "$PWD":/w sbkernel bash /w/board/bau.sh
```

The release package, built only from free sources (`ramboot/pmem` is `pmem.c` as a static ARMv5 binary):

```bash
d() { docker run --rm -u $(id -u):$(id -g) -e HOME=/tmp -v "$PWD":/w "$@"; }
d sbkernel bash /w/board/werkzeuge.sh
d -e FEST=schreiben sbkernel bash -c "bash /w/board/bau-test.sh && cd /w/ramboot && bash bau.sh"
mkdir -p fest && cp ramboot/ramboot-go.ko fest/start.ko
d sbkernel bash /w/board/fest/paket.sh
```

The test kernel (`board/lauf.sh IP`) also needs files that are **not** included because they belong to
others:

- `fwroot/` – the unpacked root file system of the
  [community firmware](https://ralph_irving.gitlab.io/lms-community-firmware/)
  (busybox, `wpa_supplicant`, and the Wi-Fi chip firmware in `lib/atheros/`)
- `ramboot/pmem` – build it from `pmem.c` as a static ARMv5 binary
- `dauer/dauer.conf` – see `dauer.conf.example`; only for the scripts in `dauer/`

`ramboot/start.sh` checks the kernel addresses on the radio first and stops if they differ.

## Good to know

- **Credentials:** the radio places its own Wi-Fi configuration in internal memory; the test kernel reads
  and erases it. It never reaches the PC.
- **`dauer/server.py`** lets the test kernel fetch and run commands as root, unencrypted. Only use it in a
  trusted home network and only while testing.

## Pitfalls found along the way

- SDIO with DMA failed on the very first short read, so transfers below 512 bytes use PIO, as in the vendor driver. "Complete" together with "timeout" means complete.
- AR6002 falls asleep about 30 ms after reporting ready. A diagnostic window write to the sleeping chip gets no
  answer and hangs it for good, so the driver sets the "no sleep" option before starting it. Sending the power mode
  command instead crashed the firmware, apparently because the protocol version has to be written first.
- When a write command gets no answer, the i.MX25 controller raises "buffer ready" endlessly. The interrupts starve
  the thread that should reset it, until the kernel disables the interrupt. The driver now masks them.
- AR6002 firmware uses a 2-byte message header and numbers auth modes and ciphers instead of using bits.
- Do not reset the Ethernet PHY from Linux: it then comes up without auto-negotiation. The boot loader has
  already done it.
- The radio's original `wpa_supplicant` 0.6.9 crashes the AR6002 firmware under `ath6kl` about 12 seconds after starting;
  2.9 from the community firmware and 2.11 built from source work.
- The audio buffer has to be in internal RAM, as in the original kernel. From external RAM the FIFO ran empty every few
  seconds, which apparently swapped left and right (tweeter and woofer). Internal RAM also needs another SDMA ROM script
  (`per_2_shp`); with `mcu_2_shp` the speaker plays loud noise.
- Reset the SSI in probe: interrupt enable bits left over from the old kernel cause an interrupt storm.
- The LCD needs inverted HSYNC, VSYNC and OE, otherwise the panel stays white.
- The key matrix is numbered row × 4 + column.

## Licence

GPL-2.0, see [LICENSE](LICENSE). Based on the Linux kernel, the former Atheros `ar6000` staging driver and
Logitech's published kernel patches ([squeezeos](https://github.com/ralph-irving/squeezeos)). Not affiliated
with Logitech.
