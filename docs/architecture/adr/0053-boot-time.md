# ADR 0053 — Boot time: quiet, no U-Boot, a splash, the voice on demand

- **Status:** Accepted (owner, 2026-11-29: "Yes, add both. Also add a boot
  splash. Load the text-to-speech after the dashboard. Is it only needed if
  navigation is being used? If so, can it be loaded when a route is
  loaded?"). `[BENCH]` on the bench Pi from the `4963644` build's files,
  installed by hand (no reflash). The owner saw the splash on the panel
  (2026-11-30).
- **Date:** 2026-11-29
- **Refines:** [ADR-0048](0048-piper-voice.md) decision 2 (`f250-tts` started
  with audio-manager), [ADR-0001](0001-agl-release.md) (AGL's boot path,
  U-Boot), [ADR-0021](0021-trimmed-dev-and-release-images.md) (what the images install).

## Context

The owner asked whether the boot could be faster, and whether the system
should move from the SD card to the NVMe. Measured on the bench Pi with the
AGL card (bench-log 2026-11-29, "Boot time: `quiet`, U-Boot, the SD card"),
in seconds after the kernel started:

| Fact | Source | Status |
|---|---|---|
| The dashboard was on screen 13.3 s after the kernel started (two boots) | journal, `systemd-analyze` | `[BENCH]` |
| With `quiet` on the kernel command line: 8.8–9.9 s. Without it, every kernel and systemd message went out the serial console (`console=serial0,115200`, which AGL keeps on) and the boot waited for each line | the same | `[BENCH]` |
| Booting the kernel from the firmware without U-Boot (`kernel=Image`, through tryboot) saved about 0.8 s more: 8.6 s | the same | `[BENCH]` |
| meta-raspberrypi with `RPI_USE_U_BOOT = "0"` installs the same `Image` as `kernel_2712.img`, the firmware's default for the Pi 5, and leaves out `u-boot.bin` and `boot.scr`; AGL sets it to 1 (`agl_raspberrypi.inc`, with "=") | `rpi-base.inc`, `raspberrypi5.conf`, `sdcard_image-rpi.bbclass` in the 22.0.1 tree | Verified |
| The SD card is busy through the whole boot (294 MB read, 36 s of read time in the first 79 s); the NVMe is about 19× faster on 4 KiB reads | `/proc/diskstats`, `dd` | `[BENCH]` |
| f250-tts read its voice (about 100 MB) while the dashboard started, and took 4.0 s to load it cold at boot | bench-log 2026-11-15, 2026-11-29 | `[BENCH]` |
| Only spoken directions use the voice: navigation's `Speak` through audio-manager is the only caller | `git grep` of `Speak` | Verified |
| There was no splash: the image had `psplash` (its scripts and units) and `psplash-portrait-config` (drop-ins for a rotated screen) but not the program, `/usr/bin/psplash`, which comes from a `psplash-<image>` package. `psplash-start@fb0.service` was skipped ("unmet condition … /usr/bin/psplash") about 3 s after the kernel started | bench Pi, journal | `[BENCH]` |
| `fb0` is the 7" panel (`drm-rp1-dsidrmf`, 800×480, 32 bpp) | `/sys/class/graphics/fb0` | `[BENCH]` |
| AGL removes the "splash" image feature on the Pi: "Psplash causes crash on first boot on RPi" (no more detail) | `agl_raspberrypi.inc` | Verified (comment only) |

## Decision

1. **`quiet` on the kernel command line,** with `logo.nologo` and
   `vt.global_cursor_default=0` so nothing is drawn on the panel before the
   splash (meta-f250's `rpi-cmdline.bbappend`). The serial console stays:
   warnings and errors still reach it, and everything is in the journal.
2. **No U-Boot** (`RPI_USE_U_BOOT:forcevariable = "0"` in the build's
   `site.conf`, from `agl-build.sh`): the firmware loads the kernel itself,
   with the same device tree, overlays and `cmdline.txt`. It is also what
   booting from the NVMe needs (U-Boot's boot script reads the SD card).
3. **A boot splash,** `psplash-f250`: psplash built with our image
   (`tools/splash/make_splash.py`, 800×480, the dashboard's night colours),
   without the progress bar, from the existing `psplash-start@fb0.service`
   until the compositor takes the screen. The demo's
   `psplash-portrait-config` is left out.
4. **The voice loads on demand** (amends ADR-0048 decision 2). `f250-tts`
   isn't started at boot. `f250-tts.path`, started with audio-manager, starts
   it when `/run/f250-audio/voice-wanted` appears. audio-manager creates that
   file on a new `f250.audio.v1` call, `PrepareVoice`, and before any
   prompt. The dashboard calls it the first time its Navigation screen is
   shown (owner, 2026-11-30: "Load the text-to-speech the first time the
   navigation page is displayed. Not just when a destination is set."), and
   navigation once a destination is set; neither while the voice is muted
   (as navigation reports it). The voice then loads while a destination is
   chosen. A prompt said before it is ready uses Flite, as when Piper is
   missing; it is never lost. Once started, the voice stays loaded until
   shutdown.
5. **The NVMe stays the data drive for now.** Moving the root filesystem
   there needs the drive repartitioned, the owner's decision; this ADR only
   removes U-Boot, the obstacle the docs named.

## Alternatives considered

- **Keep U-Boot.** It costs about 0.8 s and its boot script reads the SD
  card. Nothing here uses its features (no A/B updates, no boot counting).
- **Start the voice after the dashboard instead of on demand.** Simpler, but
  it still reads 100 MB from the card and holds the memory on every drive
  without a route.
- **Socket activation for f250-tts** (systemd listens on its socket). The
  first prompt would wait for the voice to load instead of using Flite, and
  a voice that is off (`AUDIO_PIPER_VOICE=none`) would make systemd retry it
  on every prompt.
- **Starting the unit from navigation or audio-manager** (`systemctl start`,
  D-Bus). Both run as user f250 and would need a polkit rule; the path unit
  needs nothing.
- **Plymouth** for the splash. Not in this AGL tree; psplash is.

## Consequences

- The kernel and systemd messages are only in the journal (and on the
  console at warning level). For a boot problem, drop `quiet` from
  `cmdline.txt` on the card.
- The image's boot partition has no `u-boot.bin`, `boot.scr` or `uboot.env`
  use; `kernel_2712.img` is Linux. A card written before this keeps U-Boot.
- The first spoken prompt of a route can be Flite's voice if the route comes
  back before Piper has loaded (about 1.4 s warm, 4 s cold): a destination
  set from a saved place right after the screen opens, or by navigation
  itself without the screen.
- Opening the Navigation screen once loads the voice (about 100 MB read, and
  its memory held) for the rest of the drive, even if no route follows.
- AGL's warning that psplash crashes on the first boot is unexplained; the
  bench test below is the only evidence against it.

## Revisit if

- psplash misbehaves on a first boot (AGL's warning).
- The root filesystem moves to the NVMe (an owner decision).
- Another service needs the voice outside navigation.

## Bench

bench-log 2026-11-29, "`quiet`, no U-Boot, the splash and the voice on
demand". The built image's boot partition has `kernel_2712.img` identical to
`Image` and no U-Boot files. On the bench card, with those boot files and
packages:

- The dashboard was on screen 8.6 and 9.6 s after the kernel started (two
  reboots), against 13.3 s before. Against `quiet` alone (8.8–9.9 s), the
  difference from dropping U-Boot is within the variation of two boots.
- psplash ran from about 3 s until systemd reached its target (7.7–8.7 s),
  without a crash. Read back from `/dev/fb0`, it draws the 800×480 image
  unrotated. The owner saw it on the panel on 2026-11-30.
- `f250-tts` wasn't started at boot. A `SetDestination` started it within
  10 ms through `PrepareVoice` and the wake file, and Piper was loaded 2.3 s
  later.
- The dashboard's call when the Navigation screen is first shown
  (2026-11-30, bench-log the same day, the `d41848c` build): tapping Nav on
  Home started `f250-tts` about 0.25 s after the touch, without a
  destination, and Piper was loaded 2.3 s later.
