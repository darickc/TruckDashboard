# ADR 0056 — Booting from the NVMe, and updating the head unit in the truck

- **Status:** Part 1 accepted and built (owner, 2026-12-03: "Build part
  1"), `[SIM]` (`make agl-test`) and `[BENCH]` on the bench Pi (bench-log
  2026-12-03: two updates, the backups, a restore across a reboot); not yet
  in the truck. Parts 2 and 3
  proposed: they need the owner's decisions (listed at the end) because
  they erase the data drive.
- **Date:** 2026-12-01
- **Refines:** [ADR-0053](0053-boot-time.md) (no U-Boot, so the firmware
  can boot from the NVMe), [ADR-0022](0022-grow-root-on-first-boot.md)
  (root grows on the first boot), [ADR-0033](0033-map-updates-by-usb-stick.md)
  (updates by USB stick, for maps)

## Context

The SD card boots the head unit. The NVMe is one data partition
(`f250-data`), mounted at `/var/lib/f250/storage` with `DATA_DRIVE=1`, holding
the telemetry database, recordings, map, routing and search data and the saved
places. A new version reaches the Pi in one of two ways: flash a whole image
to the card, or copy the `f250-*` packages over SSH and `rpm -U` them. Once the
Pi is behind the dash, pulling the card is hard, and nothing protects an
update from a power cut.

| Fact | Source | Status |
|---|---|---|
| Our images since `4963644` boot without U-Boot: the firmware loads `kernel_2712.img` (the Linux `Image`) and `cmdline.txt` itself | ADR-0053, bench-log 2026-11-29 | `[BENCH]` |
| `cmdline.txt` names the card: `root=/dev/mmcblk0p2` | [matrix](../../hardware/compatibility-matrix.md#nvme-on-the-pi-5-agl-2201) | Verified (image files) |
| The bench Pi's EEPROM has `BOOT_ORDER=0xf461` | bench-log 2026-11-29 | `[BENCH]` |
| `BOOT_ORDER` is read right to left, one boot mode per hex digit: `1` SD card, `4` USB mass storage, `6` NVMe, `f` start the list again. So `0xf461` tries the SD card, then the NVMe, then USB; `0xf416` tries the NVMe first | [Raspberry Pi docs, BOOT_ORDER](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#BOOT_ORDER) | Verified from the docs (read through a summary; check the page before changing the EEPROM) |
| The bootloader moves to the next boot mode when it can't find or load the boot files. Nothing says it does when the kernel loads and then fails (a root it can't mount) | same page, boot flow and boot diagnostics | Verified that it is not documented; behaviour UNVERIFIED |
| `PCIE_PROBE` (Pi 5): HAT+ boards are detected and don't need it. Our HAT showed no ID EEPROM (`/proc/device-tree/hat` absent), so it may be needed to boot from the NVMe | same page, bootloader configuration; matrix | UNVERIFIED |
| The EEPROM settings are changed with `rpi-eeprom-config --edit` (Raspberry Pi OS), or with Raspberry Pi Imager's bootloader image on an SD card | same page, "Update the bootloader configuration" | Verified from the docs. Whether our AGL image has `rpi-eeprom-config`: TODO (`command -v rpi-eeprom-config` on the Pi) |
| The firmware has a one-shot "tryboot": `reboot '0 tryboot'` boots once with `tryboot.txt` (or the `[tryboot]` section) instead of `config.txt`, so a new kernel and root can be tried and the next ordinary boot is the old one again; `autoboot.txt` can pick the boot partition with `boot_partition` and `tryboot_a_b` | [config.txt, autoboot.txt](https://www.raspberrypi.com/documentation/computers/config_txt.html#autoboot-txt), [A/B bootloader updates](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#A/B-bootloader-updates) | Verified from the docs (summary); not tried on our image |
| `grow-root` grows root only when it is the disk's last partition on an MBR table; otherwise it logs and leaves it. It finds the disk through sysfs, so it isn't tied to `mmcblk0` | `agl/rootfs/opt/f250/libexec/grow-root` | Verified (source) |
| The `f250-*` packages are versioned `0.1+git` plus the commit hash, so rpm can't tell which build is newer: installing a newer one needs `--oldpackage` | `agl/meta-f250/conf/include/f250-source.inc`; bench Pi | Verified / `[BENCH]` |
| Yocto appends `<n>+<hash>` (`AUTOINC`, 0 without a PR server) to a package version that contains `+`, whatever comes before it | `package_setup_pkgv` in oe-core's `package.bbclass` (the build's copy) | Verified (source) |
| The release image had no rpm and no package database (`package-management` removed, ADR-0021). The feature's packages are `rpm dnf` by default (`ROOTFS_PKGMANAGE`), and dnf brings Python, which the release image doesn't otherwise have | `agl-f250-release.bb`; oe-core `rootfs_rpm.bbclass`; the images' manifests | Verified |
| State kept on the card's root, lost when the card is reflashed: `/etc/default/f250`; the services' `StateDirectory`s (`/var/lib/f250-dashboard`, `f250-camera`, `f250-power`, `f250-audio`, `f250-nav`, `f250`); Wi-Fi networks (`/var/lib/connman`) and Bluetooth pairings (`/var/lib/bluetooth`) | the unit files in `agl/rootfs/etc/systemd/system/`; the daemons' usual locations | Verified (units) / standard locations |
| After ignition off and OFFDELAY, the DCDC-USB pulses the power key, then cuts power after HARDOFF (1 min in most presets), earlier if the battery drops below 11.2 V | [power-states.md](../power-states.md) | Verified (supply's guide) |

## Decision

Proposed, in three parts. Part 1 can be done now; parts 2 and 3 wait for the
owner.

### 1. Updates that don't need a reflash (built)

1. **Versions that increase.** `agl-build.sh` writes the commit's number
   (`git rev-list --count HEAD`) as `F250_BUILD`, and the `f250-*` recipes'
   version is `0.1.${F250_BUILD}+git`, which Yocto makes
   `0.1.<n>+git0+<hash>`. Plain `rpm -U` then installs a later commit's
   packages and refuses an earlier one. The number only grows along one
   branch. `/etc/f250-release` records it.
2. **The release image keeps rpm** (amends ADR-0021): `package-management`
   stays, with its packages cut to `rpm`
   (`FEATURE_PACKAGES_package-management = "rpm"`), so the package database
   is kept and no dnf or Python comes with it. A release card from before
   this needs one reflash.
3. **`make update PI=<host>`** on the Mac (`tools/dev/update.sh`): copy the
   three packages of the last `make agl-build` out of the build VM (`make
   build-vm CMD=rpms`, into `build/agl/rpm/<commit>/`), check them on the Pi
   with `rpm -U --test` (`DRY_RUN=1` stops there), save the settings (3),
   `rpm -U` them in one transaction, restart the head unit's running
   services and start its enabled timers (`REBOOT=1` reboots instead), and
   report any failed `f250-*` unit. An older build needs `OLDER=1`. A
   changed `/etc/default/f250` is kept, the new one written as `.rpmnew`:
   by `f250-system`'s `%pre` and `%post`, because Yocto writes `CONFFILES`
   as plain `%config` (never `noreplace`), which on its own makes `rpm -U`
   replace the file and keep the old one as `.rpmsave` (found on the bench,
   2026-12-03). Over SSH on home Wi-Fi in the driveway (the Pi joins it
   from Settings, ADR-0052), with the ignition on: after ignition off the
   supply cuts power after OFFDELAY plus HARDOFF, whatever rpm is doing.
4. **Settings kept on the data drive.** `f250-backup` (`agl/scripts/backup.sh`,
   in `f250-system`) saves `/etc/default/f250`, the services' state
   directories, the Wi-Fi networks, the Bluetooth pairings and the SSH host
   keys to `/var/lib/f250/storage/backup/<time>-<reason>/`: the files, each
   path's owner and mode by name (a new image may number its users
   differently), and the release. Not the data (`/var/lib/f250`), caches,
   or files over 5 MiB. `f250-backup.timer` saves 10 min after each boot and
   daily; a backup identical to the newest isn't kept; the newest 60 are.
   **Never silently over good backups:** on a root that was never saved or
   restored, the daily run saves nothing while the drive has backups, and
   logs how to restore or keep. **Restore is by hand** (`f250-backup
   restore NAME`, asks, then reboots): it is staged on the card and put in
   place by `f250-backup-restore.service` early in the next boot, before
   connman, BlueZ and the services read the files. The drive counts as
   mounted when its directory is on another filesystem than the root (not
   `mountpoint`, which a sandbox's own bind mount satisfies). The pairings'
   keys are no more exposed on the drive than on the card; neither is
   encrypted.

### 2. Boot from the NVMe, with the SD card as the rescue

1. **Layout** (the NVMe repartitioned, which erases it; the data copied off
   and back): MBR, `p1` boot (FAT, 256 MiB), `p2` root A, `p3` root B (each
   8 GiB, an example: the development image's root is about 1.4 GB), `p4`
   `f250-data` (the rest). Root is no longer the last partition, so
   `grow-root` leaves it alone, as designed.
2. **Root by label**, not device: meta-f250's `cmdline.txt` names the root
   by its partition label or `PARTUUID`, so one image boots from the card or
   the NVMe. UNVERIFIED which form the 22.0.1 kernel accepts without an
   initramfs (`PARTUUID=` works without one in mainline; `LABEL=` needs one).
3. **Boot order NVMe first, then the card** (`BOOT_ORDER=0xf416`, plus
   `PCIE_PROBE=1` if the bench shows it is needed), set once from a
   Raspberry Pi OS card. The card slot holds a **rescue card** (our image):
   it boots only when the NVMe has no bootable files. A kernel that loads
   and then can't mount its root does not fall back (see Context), which is
   why part 3 matters.
4. **Installing to the NVMe:** boot the rescue card, copy the image's boot
   and root partitions onto the NVMe with a script (`f250-storage install`,
   asking first, refusing the disk it runs from), never `dd` of the whole
   `.wic` (that would also overwrite the partition table and the data
   partition).

### 3. A/B updates with the firmware's tryboot

1. An update is a **root filesystem image and its boot files** from the
   build (not rpms), written into the slot not running, checked against its
   checksum, with the kernel and `cmdline` for that slot added to `p1` as
   `kernel_b.img` / `cmdline_b.txt`, named in `tryboot.txt`.
2. `reboot '0 tryboot'` boots the new slot once. A health check (the
   services up, the dashboard drawing, within a time limit) **commits** it by
   making it the default in `config.txt`. If the check fails, or the power
   is cut before it passes, the next boot is the old slot: nothing to undo.
3. Delivered over SSH (`make update`'s second mode) or on a **USB stick**
   like a map stick (ADR-0033). A stick update must be **signed** with a key
   kept off the Pi and checked against the public key in the image: a
   checksum proves the copy, not who made it. Maps can stay checksummed only.
4. Writing `p1` is the one step not protected by the slots: it is written
   to new files and renamed, and `config.txt` is changed last, in one
   rename. UNVERIFIED that FAT renames survive a power cut on the Pi; the
   rescue card covers the case where they don't.

## Alternatives considered

- **Keep booting from the card** (part 1 only). The least work and the
  easiest recovery (swap the card), but the card can't be reached behind the
  dash, and a power cut during `rpm -U` can leave a half-installed
  dashboard. Reasonable if updates are rare and done on the bench.
- **RAUC, SWUpdate or Mender** (Yocto layers for A/B updates). They do
  slots, signing and health checks, but bring their own bootloader
  integration (usually U-Boot, removed in ADR-0053) and a layer to keep
  building with this AGL release. Their support for Yocto 6.0 "Wrynose" is
  UNVERIFIED. The firmware's tryboot does the one thing needed (boot once,
  fall back) without them.
- **Boot from a USB SSD.** Needs no HAT, but the NVMe is already fitted and
  faster.
- **A/B on the SD card.** Possible with the same tryboot, but the card is
  the part that can't be reached once installed.
- **`dd` the whole image onto the NVMe.** Simple, but it erases the data
  partition every time.

## Consequences

- Part 1 alone: updates without reflashing, newer-only installs, settings
  that survive a reflash. Still exposed to a power cut during `rpm -U`.
- The release image is bigger by rpm and its database (`rpmdb.sqlite`,
  19 MB in build 378).
- Other services check the drive with `mountpoint` inside a sandbox whose
  `ReadWritePaths` names it (the recorder, the gateway's start script). If
  systemd's bind mount makes that true without the drive, they would write
  to the card: UNVERIFIED, to check on the bench with the drive unplugged.
- Parts 2 and 3: the card is no longer worn or needed; an update can't leave
  the head unit unbootable short of a broken boot partition; a failed
  update reverts on the next boot. Costs: the NVMe repartitioned once (its
  data copied off and back), two roots' worth of space, updates as whole
  root images (hundreds of MB, over Wi-Fi or a stick) instead of a few rpms.
- The bench Pi's hand changes (live CAN, the cameras' lines, real GPS) are
  exactly what part 1's backup is for: saved once it runs there.

## Owner decisions

1. Repartition the NVMe and boot from it (part 2)? It erases the drive once.
2. A/B slots (part 3) now, or part 1 only until the head unit is in the truck?
3. Updates over Wi-Fi only, or also by USB stick (then signed)?
4. A rescue card left in the slot, or the slot empty?

## Revisit if

- An update over Wi-Fi in the driveway turns out impractical (signal, time).
- The tryboot or the boot order doesn't behave as documented on the bench.
- AGL's own update framework becomes usable on the Pi 5.

## Tests

Part 1, `[SIM]` (`make agl-test`): `f250-backup` on a fake root (what is
saved and left out, owners and modes, unchanged runs, keeping 60, a fresh
root waiting, restore refused without yes, staged and applied at boot, a bad
archive kept aside, no drive, one at a time), its units, the recipe and
deploy wiring, the version scheme, the release image's rpm, and `make
update`'s refusals. Checked in the build VM: the release image's
`FEATURE_PACKAGES_package-management` is `rpm`, and the recipes' `PV` is
`0.1.<n>+git`. `[BENCH]` (bench-log 2026-12-03): `make update` from the
hash-versioned packages to build 370, then 371, with no `--oldpackage`; the
settings file kept (after the first update showed rpm replacing it, fixed in
`b0ee453`); the timer's backup in its sandbox, with the root-only files; a
restore applied by `f250-backup-restore.service` 3.2 s into the boot.
Built 2026-12-03, not flashed: the release image with rpm
(`agl-f250-release-22.0.1-a07445f.wic`, build 378). Its manifest adds
`rpm`, `rpm-archive`, `rpm-sign` and `libarchive` to the last release image
(c0cc471) and has no dnf or Python. Its root file system, read with
debugfs, has `/var/lib/rpm/rpmdb.sqlite`, `/usr/bin/rpm`, `/etc/f250-release`
at build 378 and root's password locked. Not yet: that image on a card and
updated with `make update`, an update in the truck, a power cut during
one, a restore onto a freshly flashed card.

Parts 2 and 3, when built: `make agl-test` for the scripts (the layout
check, the install refusing its own disk); `[BENCH]`: boot order with and
without the NVMe, a power cut during each update step, a slot that fails
its health check, the rescue card.
