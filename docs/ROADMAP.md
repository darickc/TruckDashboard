# Roadmap

This checklist tracks progress against [PROJECT_PLAN.md](PROJECT_PLAN.md).
Step numbers match the plan.

Legend:

- `[x]` done
- `[~]` done, with a caveat noted
- `[ ]` not started
- `[-]` dropped, with the reason noted

Tags:

- **[SIM]** runs in simulation only
- **[HW]** needs hardware
- **[HUMAN]** needs a person to check it

## Phase 0 — Repository migration ✅ (2026-11-01)

- [x] 0.1 Branch `feat/agl-pivot`
- [x] 0.2 Firmware moved with `git mv` to `firmware/esp32/`. The Torque export
      is at `shared/signals/imports/torque/`
- [x] 0.3 Docs regrouped into `docs/esp32/` and `docs/diagnostics/`, links fixed
      (`make docs-lint`: 0 broken)
- [x] 0.4 `pio test -e native`: 140/140 pass. `pio run -e esp32dev` builds.
      History follows the moved files

## Phase 1 — Architecture, documentation, development environment

- [x] 1.1 `CLAUDE.md`
- [x] 1.2 `README.md` rewritten for the head unit
- [x] 1.3 Architecture docs and ADRs 0001–0010 (`docs/architecture/`)
- [x] 1.4 Hardware compatibility matrix, open questions, shopping list, bench log
- [x] 1.5 Safety assumptions
- [~] 1.6 `Makefile`, `rust-toolchain.toml` (Rust 1.99.1) and `.fvmrc` (Flutter 3.38.3),
      macOS and Linux build-host setup docs. `make setup` succeeds on the development
      Mac (2026-11-01). Xcode 27.2 is installed but not selected with `xcode-select`. The
      Makefile sets `DEVELOPER_DIR` for Xcode builds, and `make setup` prints the
      one-line `sudo xcode-select -s` fix. CocoaPods isn't needed, since the app has no
      plugins
- [x] 1.7 This roadmap
- [x] 1.8 CI in `.github/workflows/ci.yml` (docs, firmware, plus Rust, proto and
      Flutter jobs that activate when those components exist). First run was green
      on 2026-11-01 ([run 41369789926](https://github.com/darickc/TruckDashboard/actions/runs/41369789926)).
      The Rust, proto and Flutter jobs only reported "skip" so far. The vcan
      integration job is deferred to Phase 3, since there is no Linux code to test yet

## Phase 2 — Simulated dashboard [SIM] ✅ (2026-11-01)

- [x] 2.1 Scenario format `f250.scenario.v1` (`simulator/powerstroke`). Six scenarios,
      including the EOT/ECT freeze, link loss, FICM sag and bad responses
- [x] 2.2 Flutter app `apps/infotainment`: an 800×480 layout that letterboxes in any
      dev window, day and night themes. Platforms are macOS and web (preview)
- [x] 2.3 `VehicleDataSource` plus `SimulatedVehicleDataSource`. The gRPC source is
      not written; it arrives in Phase 3 rather than shipping as a stub
- [x] 2.4 Shell: status bar (SIMULATED badge, link state, clock), a global alert
      banner that can't be dismissed, and the nav bar. Since 2026-11-11 advisories can be cleared;
      critical alerts still can't ([ADR-0036](architecture/adr/0036-clear-advisories.md))
- [x] 2.5 Digital, circular and compact gauges. Stale gauges show the hatch,
      last-good value and age. An unverified definition gets a badge
- [x] 2.6 Home, Gauges (engine and towing profiles from JSON), Diagnostics (signals,
      link, DTCs, events, developer). Media, Navigation and Cameras say plainly
      that they are not implemented
- [x] 2.7 Warnings with hysteresis, minimum duration and gates, from
      `assets/config/warning_rules.json`, labelled as examples
- [x] 2.8 Tests: 99 app tests (unit, scenario playback, 800×480 layout across
      5 situations × 2 themes, touch targets, navigation, alert visibility, stale
      rendering) and 27 simulator tests
- [x] Fuel level (`22 16 C1` from the Torque export, **unverified**) on Home and in the
      towing profile. Computed values now inherit UNVERIFIED from their inputs, and
      compact rows show the badge
- [x] Per-signal calibration (`raw × scale + offset`), configured in
      `assets/config/calibration.json`, with a live speed-scale control under
      Developer. Speed is back on the Home summary and in the towing profile, in the
      slot EGT had (no probe installed). Profiles can show one extra signal at the
      right of the selector row (`"header"` in `gauge_profiles.json`); towing shows RPM Procedure:
      [CALIBRATION.md](diagnostics/CALIBRATION.md). The factor has not been measured
      on the truck yet; it ships at ×1.0
- [x] Checked by eye in a browser (`make ui-web`). The macOS app builds with Xcode 27.2
      (deployment target raised to 12.0, Xcode 27's minimum) and launches in an
      800×480 window (2026-11-01). Nothing has run on the Pi

## Phase 3 — Vehicle-data backend [SIM] ✅ (2026-11-01)

The build order followed the MX+ trial ([ADR-0011](architecture/adr/0011-mx-plus-trial-first.md)).
How to run it: [setup/gateway.md](setup/gateway.md).

- [x] 3.1 Protos `f250.vehicle.v1` (VehicleService, DiagnosticsService), buf lint clean; Rust and Dart codegen
- [x] 3.2 `crates/telemetry`: registry, units, formula grammar, calibration, validity/staleness, computed signals, link state, warnings (123 tests)
- [x] 3.3 `shared/signals/` seeded from the Dart catalog, SAE J1979 and the Torque export only; trans_temp is the only VERIFIED_ON_TRUCK signal
- [x] 3.4 `tools/pid-importer` CLI `[SIM]` (2026-11-11): `import` reports every Torque row (in the registry, with
      whether its formula matches; new; or rejected and why) and with `--out` writes the new rows as
      `IMPORTED_UNVERIFIED`, disabled registry YAML, validated with the registry. `check` fails when an imported
      registry row no longer copies the export. On the owner's export: 55 rows, 9 in the registry (no drift),
      18 candidates (range is Torque's gauge scale and poll an example, both flagged), 28 rejected: headers `TCM`,
      `ABS` and `C410F1` have no established CAN id, and units such as `Count`, `°`, `µs` have no registry quantity.
      The candidates are not in `shared/signals/`: adding one is a review decision
- [x] 3.5 `crates/elm`: sans-IO port of the C++ client with every C++ test, the real captures, the allow-list and ATRV (96 tests)
- [x] 3.6 Transports: simulated (Rust port of the scenario engine, matches Dart on 38,520 golden observations) and OBDLink (serial / TCP / RFCOMM feature). SocketCAN moved to 4.1
- [x] 3.7 Scheduler: priority, throughput budget, starvation guard, probe budget
- [x] 3.8 Recovery: per-PID (ACTIVE → SUSPECT → BACKOFF → QUARANTINED) and per-link (connect / reset / reconnect ladder, capped jittered backoff, FAULT)
- [x] 3.9 Event history and the health API (gateway and store events, ListEvents, Stats)
- [x] 3.10 `services/recorder`: SQLite in WAL mode, retention by age and rows, CSV export; checked live against the gateway
- [x] 3.11 App gateway mode (`VEHICLE_SOURCE=gateway`) with its own feed watchdog; `make sim`
- [x] 3.12 Tests: 300 Rust tests, a fake ELM adapter replaying the truck's captures, and app integration tests against the real gateway binary. All 300 also pass on Linux arm64 (Docker, the Pi 5's architecture), and the gateway builds there with the BlueZ RFCOMM feature (`make linux-test`, 2026-11-01). The vcan job moves to Phase 4 with SocketCAN
- [x] 3.13 `tools/obd-console`: pids, on/off, probe, raw, stats, events, with a transcript file
- [x] 3.14 Flutter Linux target added (800×480, `F250_FULLSCREEN=1`). Built and run on the Pi 5 under `cage`, with no display attached **[BENCH]** (2026-11-01, H17 closed)

Found along the way:

- Fixed: the ESP32-era poll intervals asked ~54 requests/s of a ~16/s link, so most signals ran on the starvation guard. They are now budgeted from the 3.5.4 throughput measurement: the default enabled set asks under 80 % of each transport's budget ([ADR-0019](architecture/adr/0019-poll-intervals-budgeted.md), [setup/gateway.md](setup/gateway.md#poll-intervals-and-the-throughput-budget)) **[SIM]**
- Fixed: a disabled watched signal marked the link degraded (Rust and Dart)
- Fixed: after a timeout the ELM client sent a bare CR, which the adapter answers by repeating the last command, so later replies paired with the wrong request (seen on the truck 2026-11-02; [bench-log](hardware/bench-log.md)). It now waits for the late prompt, then probes with `ATI` **[SIM]**. The ESP32 firmware still sends the bare CR
- Fixed: the browser build's simulated values differed from the VM's (32-bit hashing)

## Phase 3.5 — MX+ truck trial (nothing to buy) [HW] [HUMAN]

Dropped after 3.5.1 (owner, 2026-11-16, [ADR-0011 amendment](architecture/adr/0011-mx-plus-trial-first.md#amendment-direct-can-only-owner-2026-11-16)):
the head unit uses direct CAN only. What 3.5.4 and 3.5.5 were for is done over CAN under 4.8.

- [x] 3.5.1 Raspberry Pi OS on the Pi 5. Display, touch and ribbon confirmed. `tools/pi/setup-raspios.sh`, `make pi-run`.
      The scripts and `make pi-setup` / `pi-build` / `pi-run` exist ([setup/raspberry-pi.md](setup/raspberry-pi.md)).
      On the Pi (Raspberry Pi OS Lite, no display yet): setup, build and the whole stack under `cage` on a virtual display
      work **[BENCH]** ([bench-log](hardware/bench-log.md)). The original 7" display shows the console on DSI0 with stock
      `config.txt`, no HAT fitted; touch works and `make pi-run` fills the screen under `cage` **[BENCH]** (2026-11-02).
      The ribbon fit with the DAC HAT (H3) is left to its arrival
- [-] 3.5.2 MX+ paired (`00:04:3E:85:EA:FC`, Secure Simple Pairing: confirm the shown passkey, no PIN). Phone and ESP32 disconnected. Opt-in recorded in `bench-log.md`
- [-] 3.5.3 Temporary truck setup: USB-C power (5 V / 5 A preferred), secure mount, shutdown before key-off.
      Dashboard **Power** button (confirm, then clean stop and `systemctl poweroff`; [setup/raspberry-pi.md](setup/raspberry-pi.md#power)) works on the Pi **[BENCH]** (2026-11-02, [bench-log](hardware/bench-log.md)).
      Still open: power supply and mount in the truck
- [-] 3.5.4 Driveway session: `TRUCK_SESSION.md` Parts 1–4 through `obd-console`, transcripts in `VERIFICATION_LOG.md`
- [-] 3.5.5 Speed calibration factor measured against GPS
- [-] 3.5.6 Logged drives: Torque-style polling and the budgeted schedule, with `ATRV` voltage and STN chatter logged
- [-] 3.5.7 `docs/diagnostics/mx-plus-trial.md`: hypotheses eliminated, recovery results, throughput, **purchase decision**

Parked (the MX+ isn't in the final build, which uses the USB CAN adapter; owner, 2026-11-07), and not pursued
(direct CAN only, owner 2026-11-16):

- MX+ EOT misses, about 1 in 100 polls: the ELM closes its window after the TCM's early refusal, before the
  PCM's answer (seen on the wire, [CAN_CENSUS](diagnostics/CAN_CENSUS.md) capture 6). Untried fix: send an
  `ATCRA` receive filter (e.g. `ATCRA7E8`) for requests whose signal pins an `rx_id`, so the adapter ignores
  other modules and waits for the owner. `crates/elm` already sends `ATSH`/`ATCRA` from a request's
  `Addressing`; the gateway would set `rx_filter` from `rx_id`. Costs an extra AT command when the filter
  changes. Needs a truck test. Until then the 7E8 pin makes each miss one `SUSPECT` reading

## Phase 4 — CAN hardware communication [HW] [HUMAN]

Starts after the purchase decision in 3.5.7. The USB CAN adapter was bought
early (2026-11-03, [ADR-0012](architecture/adr/0012-direct-can-usb-adapter.md)),
so 4.1, 4.3, 4.5 and 4.7 can run with it.

- [ ] 4.1 Bench bring-up plus the gateway's SocketCAN transport. **Resolve the CAN termination** (the adapter's switch)
      Done `[SIM]`: `--transport can` (single-frame ISO-TP on a raw SocketCAN socket), `tools/pi/can.sh`
      (listen-only by default, `active` on request, capture), tests against an in-memory bus replaying
      the truck's captures; compiled and unit-tested on the Pi 5. Adapter arrived with slcan firmware,
      which can't do listen-only; flashed with Candlelight 2.5, now `can0` under `gs_usb`, listen-only accepted `[BENCH]`. Terminator and
      breakout checked on the bench; DLC 6–14 ≈ 62 Ω; 6–14 still ≈ 60 Ω with the adapter connected; listen-only captures on the truck `[TRUCK]`.
      The "dropouts" were the Pi's wall clock jumping forward after boot (no RTC battery), not lost frames;
      capture now checks the wall clock against the monotonic one. Wiring signed off (5V terminal
      unconnected, 2026-11-07). Still open: the loopback test, [docs/setup/can.md](setup/can.md)
- [x] 4.2 `tools/can-monitor`
      Capture side is `tools/pi/can.sh` (listen-only, bitrate, candump with error frames, counters, gap report).
      Analysis `[SIM]`: `tools/can-monitor census|pids|correlate` reads candump logs, decodes PID answers with
      the signal registry and fits broadcast fields against them; tested on synthetic logs and run on the truck
      captures. Finished `[SIM]` 2026-11-11: bounded captures (`candump -L` through a FIFO into
      `candump-part-NNNNN.log` of `CAPTURE_PART_MB`, oldest parts deleted past `CAPTURE_MAX_MB` and listed in
      `pruned.txt`, a stop below `CAPTURE_MIN_FREE_MB` free; run in a Linux container with a stand-in candump,
      the splitter checked by `make agl-test`; not yet on the Pi), every command reads a capture folder's parts as
      one log, `csv` (frames, or decoded PID answers with provenance) and `diff A B` (bits that flip, bytes whose
      values differ, rates, IDs in one capture only: for the 4.3 event captures)
- [ ] 4.3 Stage A: passive census on the truck, plus the reverse/brake event captures (H14)
      Captures at key on, idle and driving `[TRUCK]`: the same 14 IDs, 712 frames/s, no errors; `4FF`
      carries the VIN (check digit validates). Candidates: reverse/gear (`230`, `420`), brake (`440`), RPM
      (`201`), wheel speeds (`215`). Turn signals: not on the bus, an analogue flasher-relay circuit (owner): not used (ADR-0024). Reverse/brake captures still to do; reverse now drives the rear camera, so it needs its own check. [CAN_CENSUS.md](diagnostics/CAN_CENSUS.md)
- [ ] 4.4 Stage B: corroborated broadcast decoders
      First corroboration drive `[TRUCK]` (MX+ beside a listen-only capture, 2026-11-07): RPM (`201`), speed
      (`201`), ECT (`420`), load (`106`) and trans temp (`225`) match the PIDs with exact scalings. Needs a second
      drive and VERIFICATION_LOG entries before any decoder. [CAN_CENSUS.md](diagnostics/CAN_CENSUS.md)
- [ ] 4.5 Stage C: ISO-TP diagnostics (opt-in). Our own single-frame ISO-TP instead of kernel `can-isotp` (ADR-0012)
      First truck session `[TRUCK]` 2026-11-07: the gateway polled over `can0` alone, 97 s idle, 16.2 req/s
      (MX+: 11.7), no transmit or bus errors, EOT 173 of 173. One IAT miss: the PCM skips a request sent while it
      is still answering the previous one (after an early-returning pinned request; ADR-0012).
      First drives `[TRUCK]` 2026-11-07 (2 × ~8 min, up to 79 km/h): no bus errors, but EOT and trans temp were
      quarantined 9 times for 60 s each. A late refusal meant for one pinned request was read as the next one's
      answer. Fixed `[SIM]`: pinned requests wait for every module's answer, and one stray refusal no longer
      quarantines a PID that has answered. Drive with the fix `[TRUCK]` 2026-11-08 on AGL (9 min, up to 41 km/h,
      cold): 533 refusals, none late, no quarantines. Physical addressing over CAN `[TRUCK]` 2026-11-08
      (`obd-console raw`, parked): `7E0` reaches only the PCM, `7E1` only the TCM, for `01 0C` and the
      pinned DIDs `22 13 10` / `22 16 74`. The gateway now sends pinned requests that way
      (`--can-pinned`, `PINNED=functional` to go back), `[TRUCK]` over a 25-minute drive: 1999 pinned requests,
      no refusals, no quarantines. Ford DID owners found (MAP, ICP, IPR, FICM, fuel: PCM; gear: TCM)
- [-] 4.6 Stage D: transport switching and the no-simultaneous-transmit rule, MX+ and CAN both present.
      Dropped (owner, 2026-11-16, ADR-0011 amendment): direct CAN is the only transport
- [x] 4.7 Dropout experiment (listen-only CAN capture while the MX+ polls) `[TRUCK]` 2026-11-07: the PCM's EOT answer
      was on the bus (+39.5 ms); the MX+ closed its window after the TCM's refusal (+6.4 ms). 1 of 104. Possible MX+
      fix (`ATCRA` for pinned requests) untested. [CAN_CENSUS.md](diagnostics/CAN_CENSUS.md)
- [ ] 4.8 Finish whatever 3.5 left open in `TRUCK_SESSION.md`, over direct CAN

## Phase 5 — AGL deployment [HW]

Guide: [setup/agl.md](setup/agl.md). Stage 1 runs on the Pi with AGL 22.0.1
**[BENCH]** (2026-11-06). The build host is a VM on the Mac, kept in `~/agl-build-vm` (moved
off the external hard disk on 2026-11-07; ADR-0004 amendment); it built AGL 22.0.1 from source on 2026-11-07, and that image boots and runs Stage 1 **[BENCH]**.

- [~] 5.1 Release confirmed: **Vimba 22.0.1** (2026-11-02), pinned with its SHA-256 in
      `agl/configurations/vimba.env`, `make agl-image` fetches and checks it ([ADR-0001](architecture/adr/0001-agl-release.md)).
      Build host (ADR-0004, needed for 5.4 only): `make build-vm` makes an aarch64 Ubuntu VM on the Mac with its disk
      in `~/agl-build-vm`; `make agl-build` fetches the pinned 22.0.1 layers and runs BitBake. First full build
      `[BENCH]` 2026-11-07: `agl-ivi-demo-flutter` built from source (about 12¾ h on a 5,400 rpm USB disk, 116 GB
      used); it boots on the Pi and passes `stage1-setup.sh --check` ([linux-build-host.md](setup/linux-build-host.md), [bench log](hardware/bench-log.md))
- [~] 5.2 Done `[SIM]`: `agl/boot/config-f250.txt` (DSI panel; RTC charging, NVMe PCIe and
      DAC8x lines commented until the cell and those HATs are fitted; no CAN overlay: the adapter is USB), the logind
      power-key drop-in, and `agl/scripts/stage1-setup.sh` (apply, `--check`, `--restore-demo`;
      130 tests in `make agl-test`). Optional data drive (`DATA_DRIVE=1`, `f250-storage`): the
      telemetry database and traffic logs on an NVMe HAT or USB SSD; no NVMe boot on this image.
      `[BENCH]` 2026-11-11: the owner's NVMe HAT and 500 GB drive on the bench Pi, `dtparam=pciex1` on, Gen 2 ×1;
      `f250-storage format` (fixed to use `sfdisk`: our image's `fdisk` is BusyBox's), mounted at boot; the recorder,
      front recording, the map and routing data on it. No `smartctl` in our image yet (now in `f250-system`'s RDEPENDS).
      `agl/scripts/diagnose-display.sh` collects DRM connectors, dmesg, the I2C devices, input,
      backlight sysfs and the compositor's logs. Found in the image's sources: its networkd
      config would put the CAN adapter in normal mode, and a KUKSA provider reads `can0`; both are
      overridden first ([ADR-0015](architecture/adr/0015-agl-can-defaults.md)).
      **On the Pi [BENCH] (2026-11-06):** 22.0.1 boots, `make deploy` and `--check` pass, and the dashboard
      runs fullscreen on the 7" panel with touch (checks 1, 2, 3, 5; the overlay needed `,dsi0`). The dashboard
      and agl-compositor restart as a pair: the compositor aborts on a second homescreen client (ADR-0016 addendum).
      Also passed: 7 (Power button), 8 (CAN listen-only with the adapter), 9 (RTC; the official rechargeable cell fitted and charging at 3.0 V since 2026-11-17 `[BENCH]`, holding time across a power cut not yet tested: H20).
      The journal is now kept on the SD card (50 MB cap), so `journalctl -b -1` works after a reboot.
      Checks 4 (backlight) and 6 (gateway, recorder) pass too. Still open: 10–11 once those HATs arrive
      ([agl.md](setup/agl.md#5-bring-up-checks-phase-52))
- [~] 5.3 Fallback procedure written ([agl.md §6](setup/agl.md#6-fallback-is-it-the-hardware-or-agl)): the same
      diagnose script on both cards, a fault table, HDMI0, `--restore-demo`. Not exercised
- [~] 5.4 `agl/meta-f250` ([ADR-0017](architecture/adr/0017-meta-f250-layer.md)): image `agl-f250` = the Flutter demo
      image without its homescreen, plus `f250-system` (Stage 1's steps as files: units, CAN masks, user, journal,
      `config.txt` block), `f250-services` (Rust 1.96.1 from the AGL tree; crate list from `Cargo.lock`) and
      `f250-dashboard` (meta-flutter's `flutter-app`). Same paths as Stage 1, built from a commit. `[BENCH]` 2026-11-08: built
      from f16fc60, boots, `--check` passes with nothing sideloaded ([bench log](hardware/bench-log.md)). Then
      ([ADR-0021](architecture/adr/0021-trimmed-dev-and-release-images.md)): two trimmed images on AGL's compositor
      image, `agl-f250` (development) and `agl-f250-release` (root locked, SSH by key only), root's key built in,
      `make build-vm CMD=image`. Both built from 33d8324. `[BENCH]` 2026-11-08: the development image boots,
      `--check` passes, gateway/recorder/dashboard/avahi run, oFono is off. Units sandboxed (ADR-0021 §10;
      `systemd-analyze security` gateway 6.8 → 1.6, recorder 5.3 → 0.2, dashboard 9.2 → 0.6, sim transport).
      The release image boots too: root by key only, every password login refused, no debug tools.
      The sandboxed release image runs too, after a fix (0233cca: the dashboard writes to its own state and
      cache directories; a fresh card has no `~/.flutter-auto`). The `can` transport runs in the gateway's
      sandbox (on vcan0). Wi-Fi never came up after boot: connman 2.0 lost `wlan0` from its startup link
      dump on the 16 KiB-page kernel; meta-f250 patches it; on e82719f connman sees `wlan0` at boot and scans
      `[BENCH]` (bench-log 2026-11-08). It joins the owner's phone hotspot and rejoins after a reboot `[BENCH]`. Still to do: the gateway's sandbox with the `obdlink` transports.
      Bluetooth was off: connman held the controller rfkill-blocked. Fixed `[SIM]`
      ([ADR-0023](architecture/adr/0023-bluetooth-belongs-to-bluez.md)): connman runs without its Bluetooth plugin
      and BlueZ powers the controller; `stage1-setup.sh` clears the saved block and `--check` reports it.
      `[BENCH]` 2026-11-09 on 288d091: powered, not discoverable, Wi-Fi unaffected. MX+ pairing still to do.
      `make deploy` onto a meta-f250 image `[BENCH]` 2026-11-09 (it left the Mac's uid on files; fixed)
      Root fills the card on the first boot ([ADR-0022](architecture/adr/0022-grow-root-on-first-boot.md):
      `f250-grow-root.service`, sfdisk + partx + systemd-growfs). `[BENCH]` 2026-11-08: the release image from
      7f9fa37 grew root from 851 MB to 7.0 GB (6.2 GB free) on the 7.3 GB card on its first boot, and changed
      nothing on the second ([bench log](hardware/bench-log.md)).
      No kernel fragment or udev rules yet: each comes with its feature.
      Done ahead of it: the service watchdogs. `crates/sd-notify` (systemd's notify protocol, no `unsafe`); the
      gateway and recorder are `Type=notify` with `WatchdogSec=60` / `30`, and send keep-alives only while their loops
      make progress ([diagnostic-recovery.md](architecture/diagnostic-recovery.md)). The recorder's waits on the gateway
      are bounded, so a stuck gateway makes it reconnect instead of hang. On the Pi **[BENCH]** (2026-11-06): a frozen
      gateway was killed and restarted by systemd in under a minute, and the dashboard and recorder recovered
      ([bench-log](hardware/bench-log.md))
- [x] 5.5 `make deploy PI=` (arm64 Docker build, engine-version check, copy, setup), `make deploy-build`,
      `make logs PI=`, `make agl-image`, flashing docs. The arm64 build works on the Mac; the gateway,
      recorder and `obd-console` ran against each other in an arm64 container `[SIM]`
      ([ADR-0016](architecture/adr/0016-stage1-sideload-layout.md)). `make deploy` works against the Pi with AGL 22.0.1
      **[BENCH]** (2026-11-06, several deploys), and so does `make logs`. Flashing: the prebuilt
      image and images built from meta-f250 ([agl.md §2](setup/agl.md#2-download-and-flash))
- [~] 5.6 Updating our image without reflashing ([ADR-0056](architecture/adr/0056-nvme-boot-and-updates.md) part 1, owner
      2026-12-03). `[SIM]`: the packages' versions carry the commit's number (`0.1.<n>+git0+<hash>`), so rpm orders
      them; the release image keeps rpm and its database (no dnf); `make update PI=` copies the last build's three
      packages out of the VM (`make build-vm CMD=rpms`), checks them with `rpm -U --test`, saves the settings,
      installs and restarts the services. `f250-backup` saves the settings (`/etc/default/f250`, the services' state,
      Wi-Fi, Bluetooth pairings, SSH host keys) to the data drive daily and before an update, waits on a fresh card,
      and restores by hand on the next boot ([agl.md](setup/agl.md#settings-backup)). Not yet on the Pi.
      Parts 2–3 (booting from the NVMe, A/B updates) wait for the owner's decisions

## Phase 6 — Infotainment

- [~] 6.1 audio-manager (A2DP sink, AVRCP, pairing window, a Phones screen that connects paired phones and reconnects the last one by itself), and the PipeWire filter-chain for the DAC8x: crossover, fader, sub level, set with sliders ([ADR-0014](architecture/adr/0014-multichannel-dac8x.md), [ADR-0039](architecture/adr/0039-audio-manager.md))
      `[SIM]` ([ADR-0039](architecture/adr/0039-audio-manager.md)): `services/audio-manager` serves `f250.audio.v1`. BlueZ over
      D-Bus (zbus, behind a trait; a simulated phone on the Mac): now playing from the phone's `MediaPlayer1` (title, artist,
      album, position counted on while playing, state), Play/Pause/Next/Previous, the track gone with the phone. The pairing
      window opens only from the Media screen, 120 s (an example) with BlueZ's own timeouts as a backstop, closes by itself and
      after one phone pairs; a DisplayYesNo agent puts the phone's six-digit code on the screen to confirm. The speakers'
      filter-chain runs as audio-manager's own `pipewire -c` child, a WirePlumber smart filter: LR4 crossover (80 Hz), fader,
      balance, sub level (examples, validated), changed live with `pw-cli`, the crossover by a restart. The Media screen and
      Settings → Speakers. A2DP sink only (`60-f250-bluetooth.conf`). Spoken directions (owner: pause, not duck): `Speak`/`StopSpeaking` say a
      prompt as role Speech-High (corks the music), pause the phone over AVRCP and resume it 1 s after the last
      prompt, only if audio-manager paused it. The voice is Piper's ljspeech, kept loaded by `f250-tts.service`
      (`services/tts`, ADR-0048; loaded on demand when the Navigation screen is first shown or a destination is set since ADR-0053, `[BENCH]` 2026-11-29/30), with Flite as the fallback: `[BENCH]` 2026-11-15, about 0.8 s a prompt, Piper
      installed on the bench Pi first by hand, then from meta-f250's `recipes-multimedia/piper` (Piper with prebuilt
      onnxruntime 1.22.0, espeak-ng at Piper's pin with native-built data, the ljspeech voice; ADR-0048 amendment). Packaged: `f250-audio-manager.service` (f250 + pipewire, sandboxed, real-time
      allowed), `audio-start` with `AUDIO_*`, PipeWire and AGL's WirePlumber config in the images; `make agl-test`. Tests:
      BlueZ object-tree parsing from 5.86's documented properties, every pairing-window transition, link loss, the rendered
      graph, the runner against fake `pipewire`/`pw-cli`, end to end over gRPC, the screens at 800×480, and the real binary
      against the dashboard's client. **Never run against a real BlueZ or PipeWire; nothing heard.** The DAC is a RaspiAudio
      8xOUT on the DAC8x driver: its pro-audio node, `62-f250-dac.conf` to select it at boot, and the jack map `[BENCH]`
      2026-11-15 (ADR-0014 amendment; the speakers' filter-chain feeds all 8 channels there). Next: bench check 21 (agl.md), then 6.2 and 6.3, which attach to the filter-chain and the manager
      Cover art `[SIM]` ([ADR-0042](architecture/adr/0042-cover-art-from-the-phone.md), owner 2026-11-12): audio-manager fetches
      each track's thumbnail over AVRCP 1.6 BIP through obexd (`f250-obexd.service`: system bus, user f250, no servers;
      bluetoothd `--experimental` for `ObexPort`), `GetCoverArt`; the Media screen shows it beside the track, never another
      track's, and a note with the reason when there is none. Never run against a real obexd or phone: bench check 23
- [ ] 6.2 DAC mute sequencing (H6) and the crash test with the amps on (H5). The amps' remote is straight on ACC, no timer, not the Pi ([ADR-0014](architecture/adr/0014-multichannel-dac8x.md), 2026-11-09). Wiring design: [wiring/audio.md](wiring/audio.md)
- [~] 6.3 Volume knob `[SIM]` ([ADR-0043](architecture/adr/0043-master-volume-and-the-volume-knob.md), owner 2026-11-13): one master
      volume in audio-manager, a gain on every output of the speakers' filter-chain (never above 0 dB), changed live with
      `pw-cli`, one call at a time with the newest level. 30 steps of 2 dB and a cap (examples,
      `AUDIO_VOLUME_*`); mute keeps the level, up unmutes; saved durably to `volume.json` 2 s after the last change and
      restored as it was at start (owner 2026-11-18; a start cap only if `AUDIO_VOLUME_START_MAX` is set). `SetVolume`
      and `WatchAudioResponse.volume`. The knob is Linux input read by audio-manager (`crates/evdev`, shared with
      power-manager): `KEY_VOLUMEUP`/`KEY_VOLUMEDOWN`/`KEY_MUTE` and `REL_DIAL` from any device, never a mouse's axes,
      and `KEY_PLAYPAUSE` (a push or tap: pauses a playing phone, plays a paused one),
      rescanned every 5 s (`AUDIO_KNOB`, `AUDIO_KNOB_INVERT`); the unit reads `/dev/input` (group input). Media: Volume −,
      the level, Volume +, Mute; the level over the bottom of every other screen for 2 s after a change, below the alert banner.
      Tests: the gains, every change and limit, saving, the knob's events from recorded bytes and a fake sysfs, end to end
      over gRPC, the real binary against the dashboard's client, the screens at 800×480. **Nothing heard; not on the Pi.**
      Which knob is the owner's choice: the candidate is Waveshare's ESP32-S3 knob display (round touch screen with the
      gauges, the knob and a tap as USB HID; bought, on the bench: below). A GPIO encoder's overlay is UNVERIFIED.
      Next: bench check 24 (agl.md)
      Knob display `[SIM]`, board `[BENCH]` ([ADR-0044](architecture/adr/0044-knob-display.md), owner 2026-11-13): Waveshare's ESP32-S3 round
      touch screen with a knob, on one USB cable. `services/knob-link` reads the gateway's snapshots and writes line frames
      (config, data with current/alert/stale-with-age/nothing, NMEA checksum) to its serial port; `firmware/knob-display`
      (ESP32-S3, its own PlatformIO project) parses them into the dial's model (everything stale after 2 s without a
      frame), with the layout (speed in the middle, fuel along the bottom, EOT/ECT/EOT − ECT along the top) and the tap
      rules, and is a USB HID knob for audio-manager. Tests: the frames on both sides (the same golden lines), the model,
      the layout, taps, the serial loop over a pipe; knob-link ran on the Mac against the simulated gateway into a
      pseudo-terminal. The board is here (2026-11-22, bench log): on arduino-esp32 3.x, the USB device, display, touch
      and knob (clockwise = volume up) work, and the dial is drawn with LVGL (gauges, navigation, media, calls)
      from knob-link's frames; bench check 25 passed on the bench Pi except daylight; the second ESP32 no longer
      advertises Bluetooth; no push switch on the schematic, so calls are answered with on-screen buttons (below)
      (ADR-0044 amendments). Firmware 0.3.0 (2026-11-23, ADR-0044 amendment 3): a boot screen until the Pi's first
      frame, and the phone's cover darkened behind the media page (knob-link prepares it from audio-manager's
      GetCoverArt and sends it as `A1` lines); on the bench Pi with the owner's phone, and cdc_acm now loads at boot so a
      knob plugged in after boot is opened. Firmware 0.4.0: Answer, Decline and End buttons on the call screen (`K1`
      lines; knob-link checks the call and asks audio-manager), replacing the missing push (ADR-0045 amendment);
      checked from the Mac with the simulated phone. Firmware 0.5.0: the knob's PDM microphone is also a USB
      microphone (TinyUSB UAC1); spike S4 passed on the bench Pi, real calls through the echo canceller sounded clear
      (ADR-0045 amendment 2026-11-23b).
      Swipe pages (owner, 2026-11-13): gauges, navigation (the next turn, its distance and street, what's left) and media
      (track, state, position, volume), from navigation's guidance and route and audio-manager over two more frame kinds;
      swipes stop at the ends, a page's data only while its frames keep coming. Ran on the Mac against all three
      simulated services into a pseudo-terminal.
      Next: buy the board (no battery), its drivers from Waveshare's demo, bench check 25
- [~] 6.3b Phone calls ([ADR-0045](architecture/adr/0045-phone-calls.md), owner 2026-11-14): hands-free through
      PipeWire 1.6.8's native backend and its Telephony D-Bus service (answer, hang up, caller ID; dialling in phase 2), in
      audio-manager; WebRTC echo cancellation (AGL's PipeWire leaves it out); the microphone as configuration (a USB mic near
      the driver, or the knob display's if it can be a USB mic). First, bench spikes: S1 SCO audio on the Pi 5's BCM4345C0,
      S2 the Telephony service on the system bus, S3 echo cancellation, S4 the knob display's microphone.
      S1 done `[BENCH]` 2026-11-14: mSBC call audio crosses into the Pi both ways, a call answered over D-Bus, a tone heard
      by the caller; it also found BlueZ's own experimental hands-free connecting to phones with the shipped
      `--experimental` (fixed: `--noplugin=hfp`) and a PipeWire 1.6.8 bug in `Call1` Properties.Get (use GetAll).
      Phase 1 in software `[SIM]` (ADR-0045 amendment): audio-manager follows the Telephony tree (`--call-mic` enables
      it; without a microphone calls stay on the phone), publishes the call in `f250.audio.v1` with `AnswerCall`,
      `HangUp` and `SetMicMuted`, pauses the music for a call and resumes it after, and skips prompts during one; the
      dashboard shows the call over every screen under the alert banner (Answer/Decline, then the time, Mute, Hang up),
      and never over a camera's picture (since 2026-11-29 camera mode has no column: a tap closes it). The knob's
      push answers a ringing call and hangs up one in progress; the knob display gets the call as a `P1` frame and it
      takes over the dial, touches ignored (frame and model host-tested; nothing drawn without the board). A phone that
      doesn't ring in-band (its gateway's call audio link not active while ringing) is rung through the speakers with a
      generated tone (`--ring-command`; `RING=afplay` on the Mac); a waiting call isn't.
      Simulated calls on both sides (`SIM_CALL=<s>`). Not on the Pi: the D-Bus client has only run against the
      simulation, and the hands-free role, its D-Bus policy and the call audio path aren't shipped.
      Phase 2 in software `[SIM]` (ADR-0045 amendment, owner 2026-11-14): `Dial` (`AudioGateway1.Dial`), the phone's
      contacts and recent calls over PBAP through obexd (`GetPhonebook`; read on connect and after each call, in memory
      only), and the Phone screen from Home: Contacts and Recent (usable while driving), a Keypad only when stopped
      (a current speed below 1 km/h, an example), the paired phones, and the call shown large while it is set up and
      talked on. Not on the Pi: dialling needs the hands-free packaging above; the PBAP read hasn't met a phone.
      WirePlumber's policy instance stopped linking all audio after a deploy (2026-11-15): an upstream 0.5.14 bug made
      fatal by an AGL patch; fixed `[BENCH]` with backported linking scripts, and audio-manager now puts call or music
      audio left unlinked in the banner ("Audio not playing", `[SIM]`) (bench-log 2026-11-15, ADR-0045 amendment 3).
      Echo cancellation in the image `[SIM]` (ADR-0045 amendment 2026-11-14b): meta-f250 builds PipeWire with WebRTC
      (`pipewire-spa-plugins-aec-webrtc`, built in the VM); `f250-echo-cancel.service` runs the echo-cancel module in
      monitor mode, the microphone in, the speakers' monitor (`AUDIO_DAC_NODE`) as the reference, and the phone gets
      its source `f250.call-aec` (`AUDIO_CALL_ECHO_CANCEL=0`: the microphone as it is). **S3 `[BENCH]` 2026-11-15**
      with the DAC (ADR-0045 amendment 2026-11-15b): no echo at the far end and about 5 % of one core, once
      `61-f250-calls.conf` turned WirePlumber's `linking.allow-moving-streams` back on (AGL turns it off, and the
      phone got the raw microphone: a strong echo). In a built image since 58beac2 (flashed 2026-11-15: the WebRTC
      packages in its manifest, the echo canceller's reference on the speakers' monitor after boot `[BENCH]`; no call
      made on that image yet, bench-log 2026-11-15); muting and a
      volume change mid-call untested. Next: S4 (the truck's microphone)
- [~] 6.4 GPS `[SIM]` ([ADR-0030](architecture/adr/0030-navigation-position-and-raster-map.md)): `crates/gpsd` parses gpsd's
      JSON and tracks the position honestly (status, the last fix with its age, never stale as current); 23 tests,
      with gpsd 3.27.5's own output from synthetic NMEA as the test vectors. `services/navigation` serves
      `f250.nav.v1.PositionService` from gpsd, or a simulated receiver with outages; 8 tests including end to end
      against a fake gpsd, and it ran against the real gpsd on the Mac. Packaged: `f250-navigation.service`
      (sandboxed, localhost TCP only), `navigation-start` with `NAV_*` in `/etc/default/f250`, gpsd in the images,
      `make deploy`; checked by `make agl-test`. Not on the Pi yet; no receiver chosen (H11).
      power-manager's location and clock from GPS `[SIM]` ([ADR-0028 amendment](architecture/adr/0028-day-night-and-backlight.md#amendment-2026-11-14-the-location-and-the-clock-from-gps),
      2026-11-14): it follows navigation's `WatchPosition` (`DISPLAY_NAVIGATION`); the sun's location is the latest
      fix, else the last one saved to 0.1° (`/var/lib/f250-power/location`, rewritten only after moving 0.1°), else
      `DISPLAY_LATITUDE/LONGITUDE`; its clock is the synchronized system clock, else a current real fix's UTC time
      carried on the monotonic clock (the system clock never changed), else `DISPLAY_TRUST_CLOCK=always`. The simulated
      receiver is never the truck (`--gps-accept-simulated` for development, labelled). `Display` says where both came
      from; Settings → Display shows it. Tests: the logic, the display task, the real binary against a fake navigation,
      the dashboard at 800×480. Not on the Pi; no receiver (H11)
      Nav screen tidied 2026-11-17 (owner) `[BENCH]`: the guidance banner is as wide as its words (at most 380 px), so the
      route line beside it shows; no fix-type, satellite or accuracy chips while the fix is current ("last known" and "no
      position" stay, rule 4); a SIM tag above the bottom buttons for the simulated receiver (ADR-0030 decision 4).
      The clock from GPS `[SIM]` 2026-11-17 ([ADR-0049](architecture/adr/0049-clock-from-gps.md)): `services/gps-clock` sets the
      system clock (more than 1 s off, three agreeing fixes, never over network time) and the RTC, and leaves a flag
      camera-manager and power-manager count as synchronized. Tests: every decision. No receiver (H11)
- [~] 6.5 Offline map, then routing, then the update workflow
      6.5.1 `[SIM]`: the Navigation tab shows a raster PMTiles map (`/var/lib/f250/maps/map.pmtiles`) with the truck's
      position: follows until dragged, north up (heading up since 2026-11-12, ADR-0032), 60 px zoom and locate buttons, "LAST KNOWN · n S AGO" and a grey marker
      when the fix isn't current, SIMULATED when it's simulated, the tileset's attribution, night-darkened tiles. A pure
      Dart PMTiles v3 reader, tested against files the official `pmtiles` tool wrote. Vector tiles can't be used: the
      vector stack needs protobuf 3, gRPC needs 6 (ADR-0030). `make map-test-pattern` writes a test pattern (not map
      data) for development ([setup/maps.md](setup/maps.md)). Not on the Pi yet.
      6.5.3 (build part): `make map-region` builds a real raster map of a region: a Protomaps extract (OpenStreetMap,
      ODbL) rendered locally by a pinned tileserver-gl, WebP, OSM attribution in the metadata, size estimate first
      ([ADR-0031](architecture/adr/0031-raster-map-build.md)). Ran on the Mac for Kansas samples; `make map-check`
      passes with the dashboard's reader. Not on the Pi; the owner's region isn't built yet.
      6.5.1b `[SIM]` `[BENCH]`: vector maps ([ADR-0032](architecture/adr/0032-vector-map.md)): the dashboard draws MVT tilesets
      itself with vector_map_tiles (vector_tile overridden to 4.0.0, which uses protobuf 6), from its own PMTiles
      reader, with the Protomaps light/dark styles, icons and Noto Sans bundled (`make map-assets`). Night is the dark
      style. `make map-region` now builds vector by default (an extract, no Docker); raster stays as `--format`.
      Tests: styles fully parsed, provider, screen day/night, `map-check` for MVT. On the Pi 5 by day (bench-log
      2026-11-11): fills 1.7 s after Nav opens, keeps up with gestures at up to three cores. Night not seen on the Pi.
      6.5.3 (update workflow) `[SIM]` `[BENCH]`: map updates by USB stick ([ADR-0033](architecture/adr/0033-map-updates-by-usb-stick.md),
      owner's choice): `make map-stick` writes the map and its SHA-256 to an exFAT stick; on the Pi a udev rule starts
      `f250-map-import@`, which mounts it read-only, copies to the data drive, checks checksum and header, and swaps it
      in, keeping the old map on any failure. The map moved to `/var/lib/f250/storage/maps/`. The dashboard shows
      progress on every tab and opens the new map without a restart. A stick with the installed map isn't copied
      again (MAP UP TO DATE). Tested by `make agl-test` and app tests, and on the bench Pi with a real exFAT stick
      onto the card (bench-log 2026-11-11): import, reopen, up to date, pulled stick. The map and routing data are
      on the NVMe since 2026-11-11 (copied there, not yet through a stick import).
      6.5.2 `[SIM]` `[BENCH]` ([ADR-0035](architecture/adr/0035-routing-with-valhalla.md)): services/navigation
      serves `f250.nav.v1.RouteService` and runs Valhalla 3.9.1's `valhalla_service` once per route (no prime_server, no port).
      The guide matches the fix to the route, gives the next maneuver, distance and time left, reroutes after 60 m off for 5 s
      (at most every 15 s), arrives within 40 m (all examples), and sends progress only from a current fix. Costing `auto`, or
      `truck` with configured sizes. The Nav screen: long-press → Route here, the route line, a guidance banner in the unit
      setting, End route, Retry, "Not checked for heavy vehicles or trailers" with every route; guidance pauses, with no
      distances, when the fix or the stream isn't current. The simulated receiver drives the route. `make route-region` builds
      routing data from Geofabrik in Valhalla's pinned image (Kansas: 30 s, 312 MB). Tests: the guide's transitions, Valhalla's
      real output as vectors, end to end over gRPC with a fake `valhalla_service`, app unit and widget tests. Ran against the
      real Valhalla in Docker with Kansas data. **On the Pi:** meta-f250's `valhalla_3.9.1.bb` (one-shot `valhalla_service`,
      no prime_server or data tools; in both images), and the routing data on the map stick (`make map-stick ROUTING=...`,
      ADR-0033 amendment; `make agl-test` covers it). Bench Pi 5 (bench-log 2026-11-11): routes under navigation's sandbox
      in 0.13–0.2 s and ~30–40 MB for Kansas, the same answers as the Docker image, a route on the Nav screen. Not yet: a
      flashed image of this commit, a real stick for routing data, a multi-state extract on the Pi. The lower 48 builds on
      the Mac (2026-11-12): the US extract clipped to the map's box (`--bbox`, no Alaska or Hawaii), 72 min, 20.9 GB, Seattle to
      Miami in 1.9 s in Docker; the build runs in two processes so it fits in Docker's 8 GB.
      6.5.3 (address search) `[SIM]` ([ADR-0038](architecture/adr/0038-offline-address-search.md)): `make search-region`
      builds a SQLite FTS5 index of OSM addresses, streets, towns and named places from the routing data's Geofabrik extract
      (`tools/search-index`, `crates/geocode`), with each row's state from OSM's boundaries; it goes on the map stick
      (`make map-stick SEARCH=...`, imported to `/var/lib/f250/storage/search/`). navigation serves
      `f250.nav.v1.SearchService.Search`, ranked near the latest fix; every result says whether it is the address, only the
      street, only the town or a place. The Nav screen: Search, an on-screen keyboard, results, Show and Route here. No typing
      lockout (owner, 2026-11-12): a "type only when parked" warning while moving. Kansas 37 MB, the lower 48 4.9 GB
      (1–75 ms a search on the Mac). On the Pi `[BENCH]` 2026-11-17 (bench check 20, the lower 48 index on the NVMe): 11–326 ms a search,
      round trip over SSH. The stick import itself not yet (check 18).
      6.5.3 (US Census address ranges) `[SIM]` ([ADR-0041](architecture/adr/0041-us-census-address-ranges.md)):
      `make search-region` downloads TIGER/Line 2026 ADDRFEAT per county for a US region's states (resumable) and the index
      (schema 4) carries the ranges; a house number OSM lacks is interpolated along its street, preferring the range in the
      query's ZIP code, and labelled ESTIMATED ("Estimated from US Census address ranges"; the footer credits the Census).
      ZIP codes no OSM address has are placed from the ranges. Kansas estimates are a median 58 m from OSM-mapped houses.
      Lower 48 with 3,108 of the 3,109 county files: 7.2 GB (5.2 GB without), 638 s, no more memory; 0–3 ms more a search;
      estimates a median 44 m from OSM-mapped houses. Kimble County, Texas: the Census server refuses that one file, so it
      is left out with a warning. On the Pi `[BENCH]` 2026-11-17: ESTIMATED results for `120 n main st` in 326 ms.
      6.5.2 (saved places and spoken directions) `[SIM]` ([ADR-0040](architecture/adr/0040-saved-places-and-spoken-directions.md)):
      navigation keeps Home, up to 50 named favourites and the 10 latest destinations in `places.json` on the data drive (the
      SD card, saying so, while a drive is expected but not mounted), written atomically; a corrupt file is kept aside as
      `.bad` and reported, never fatal. `f250.nav.v1.PlacesService`; `SetDestination` names its destination and adds a recent
      one. The Nav screen: Places (Route here in one tap, Edit → Delete in two), Save on a pin, a search result and the route,
      names typed on the on-screen keyboard (the moving warning, no lockout). Spoken directions: a pure prompter on the
      guide's state speaks Valhalla's own verbal instructions (approaching, at the maneuver, continue, rerouting, arrival)
      with distances composed in miles or metric at example distances, only from a current fix; mute on the route's
      buttons, kept across restarts (`SetVoice`). Speech goes through a `Speaker` trait: the journal by default, or a
      program (`make sim VOICE=say` on the Mac). Tests: storage (corruption, limits, atomic write, read-only), every prompt
      transition, end to end over gRPC, widget tests at 800×480 with and without an alert. Ran against the real Valhalla on
      the Mac. Prompts go to audio-manager (merged in, `Speak`/`StopSpeaking`), which says them with Flite and pauses
      the phone's music, resuming 1 s after the last (owner: pause, not duck); never queued, so never late. Ran on the
      Mac against audio-manager's simulated phone and the real Valhalla. Valhalla is asked in the voice's units, since
      its words carry distances. On the Pi `[BENCH]` 2026-11-17: a 24.5 km route in 0.2 s from the lower 48 tiles, its first two
      prompts said by Piper in 634 and 670 ms and played through `pw-play`; not listened to in that check.
      Resume after a restart `[SIM]` `[BENCH]` ([ADR-0054](architecture/adr/0054-resume-route-after-restart.md), owner 2026-11-30):
      navigation keeps the destination in `route.json` until it is cleared or reached, and after a restart offers it
      (`Guidance.resume`) without routing it; the dashboard shows "Resume the route to …?" with Resume and Dismiss on
      every screen. Tests: unit, end to end over gRPC across a restart, widget tests at 800×480. `[BENCH]` 2026-11-30:
      offered on Home after a reboot, resumed and dismissed on the panel. Not on the truck.
      Clock time zone from the position `[SIM]` `[BENCH]` ([ADR-0055](architecture/adr/0055-time-zone-from-the-position.md), owner
      2026-11-30): navigation finds the zone of a real receiver's current fix offline (tzf-rs; ODbL, credited), takes a
      new one after 60 s, keeps it across restarts and sends it with the position; the dashboard's clock, "set at",
      recordings and events show wall time in it, the image's America/Boise before any fix. On the bench Pi 2026-11-30
      with a stand-in for gpsd (Kansas → Boise); no receiver yet.
      6.5.4 (docs) 2026-11-16: [setup/map-data.md](setup/map-data.md): every data source with its licence and
      on-screen credit, what the ODbL and the OSMF attribution guideline ask (checked against both), storage per
      file (Kansas, lower 48), and the limits: no heavy-vehicle or trailer guarantees, data age and coverage,
      position, search, voice. Both gaps found then are fixed `[SIM]`: Diagnostics → Licences names every source,
      the ODbL and openstreetmap.org/copyright (no room for a fifth Settings section at the panel's font), and a
      route or destination shown without a map file credits OpenStreetMap. Widget tests at 800×480.
      6.5.5 (online navigation and Wi-Fi) `[SIM]` ([ADR-0052](architecture/adr/0052-online-navigation-with-mapbox-and-wifi-settings.md),
      2026-11-23, owner asked): with a Mapbox token and a network, routes from Mapbox `driving-traffic` (Valhalla the
      fallback, Mapbox skipped 60 s after a failure) and Mapbox's map through navigation's `OnlineMapService`
      (vector tiles drawn by the dashboard since 2026-11-24, with labels placed across tiles and 1x sprites for a
      1:1 screen; raster with `MAPBOX_MAP=raster`; bench-log 2026-11-24; the Mapbox wordmark is still to add)
      (the dashboard keeps no network), and search from Mapbox's Geocoding API (v6) before the offline index; one
      curl per request, the token a systemd credential. Wi-Fi from
      Settings › System › Wi-Fi through a new `services/network` over connman (`f250.network.v1`, passphrases
      through its agent). Tested against a local stand-in for Mapbox with the real curl, hand-written answers to
      Mapbox's documented schema, a simulated radio, and widget tests at 800×480. Against the real Mapbox from
      the Mac (2026-11-23): a recorded route parses, the navigation program routes with Mapbox and serves day and
      night tiles, and searches with Mapbox (`tests/mapbox_live.rs`, opt-in). On the bench Pi `[BENCH]` (2026-11-23, bench check 26 in part): the
      credential, curl in the sandbox (image 58beac2 lacks it: the build's RPM installed), Mapbox's map, search
      and a route on the panel, Wi-Fi on/off and scan through connman, and the owner's mixed WPA2/WPA3 network
      joined with a passphrase through the agent (WPA3 off: ADR-0052 decision 12; WPA3-only networks can't be
      joined); losing the network mid-route: guidance carries on, the map switches both ways, a new route offline
      is Valhalla's. A saved network connman gives up on (one failed
      rejoin leaves it in failure) is now tried again by the network service (ADR-0052 decision 13; on the Pi, two
      failed rejoins of eight joined again about 20 s later).
      Next: bench check 18 with a stick and the NVMe; bench check 22 (places and the voice on the Pi, by ear)
- [~] 6.6 camera-manager (rendering: ADR-0009). Views: reverse from HS-CAN, otherwise a 5-way switch, at any speed ([ADR-0024](architecture/adr/0024-camera-selection-switch-and-can-reverse.md), 2026-11-09)
      Policy done `[SIM]`: `crates/camera-policy`, 29 unit tests (reverse priority and debounce, the hold, stale and
      invalid reverse, the latched choice, moves during reverse, the optional speed limit, missing cameras).
      Automatic reverse `[SIM]` ([ADR-0046](architecture/adr/0046-automatic-reverse.md), 2026-11-14): the gateway
      reads `230` receive-only and serves `WatchReverse` (unknown when stale, never "not engaged"; 11 unit tests
      and 2 API tests), camera-manager follows it with `--auto-reverse` (3 end-to-end tests against a fake
      gateway), on with `TRANSPORT=can` (`CAMERA_AUTO_REVERSE`). `[BENCH]` on the Pi with the truck's values replayed on
      vcan0 (bench-log 2026-11-14). `[TRUCK]` 2026-11-14 (VERIFICATION_LOG): the rear camera live 0.89–0.97 s
      after every real shift into R, gone about 2.3 s after; the 0.160 s pass through R into P flashed it, so
      the debounce is now 300 ms (not driven yet). Rendering decided (ADR-0009,
      owner 2026-11-09): camera-manager's own `waylandsink` window, kept below the alert banner by an
      agl-compositor activation area; about 90 ms glass to glass and 5 % of one core with a USB webcam
      `[BENCH]`; the images carry the GStreamer camera plugins (`6114c52`).
      Daemon `[SIM]` ([ADR-0026](architecture/adr/0026-camera-manager-interfaces.md)): `services/camera-manager`
      serves `f250.camera.v1` (`WatchView`, `Move`), runs one `gst-launch-1.0` pipeline for the camera on screen,
      counts frames through `identity`, and kills the pipeline (closing its window) when frames stop, retrying
      with a backoff. 11 end-to-end tests against a fake `gst-launch`. Frame counting is UNVERIFIED on the Pi.
      power-manager sends each switch move to `Move` `[SIM]` (ADR-0026 decision 6): never blocking, with a
      timeout, dropping moves older than 1 s; 6 tests against a fake camera-manager, and both binaries end to
      end on the Mac. Packaged `[SIM]` (ADR-0026 decision 7): `f250-camera-manager.service` (agl-driver, group
      f250, video; sandboxed), `camera-start` with `CAMERA_FRONT/LEFT/RIGHT/REAR` (by-path names) in `/etc/default/f250`, the socket
      at `/run/f250-camera/camera.sock`, the activation area (x 0, y 44, 800×435 since 2026-11-29: full width, alerts in the status bar) in the bundle's `config.toml`, and
      `camera-ctl` for moves by hand; in `make deploy` and both images, checked by `make agl-test`. `[BENCH]`
      2026-11-10 with two webcams ([agl.md](setup/agl.md) check 14): live in 0.7 s through the service and its
      sandbox, the picture in the activation area under the dashboard's camera mode, frame counting verified, a
      killed pipeline shows "unavailable" and recovers, an alert stays visible over a live camera; a stop that
      hung 90 s was found and fixed (0.08 s now); MemoryDenyWriteExecute on. Dashboard camera mode `[SIM]`: on any tab while camera-manager
      reports a camera, the status bar's chip says which (REVERSE when reverse brought it up), an alert takes the
      status bar's place above the picture (the area never moves), the area under the window says starting /
      unavailable and why, and Front/Left/Rear/Right/Close down the left (x 0–220) replace the nav bar; the Cameras
      tab picks a camera and reports reverse and the speed limit; no camera is claimed without camera-manager.
      12 widget tests (geometry pinned to the activation area), the gRPC client against a fake server, and the
      real camera-manager binary end to end; checked in the browser with the simulated source. A front
      camera `[SIM]` (owner, 2026-11-10; ADR-0024 amended): forward shows it, press closes, on the switch, the
      dashboard's Front button and the Cameras tab. Front and rear recording `[SIM]`
      ([ADR-0027](architecture/adr/0027-front-and-rear-recording.md), accepted and built 2026-11-10): the rules in
      `crates/recording` (segment names with honest timestamps, retention, "save clip", the minutes before an
      unclean stop, the on-drive store; 36 tests including a simulated month of driving); in camera-manager,
      in-process GStreamer (feature `gstreamer`, built by `make deploy`) with a `tee` per camera, the camera's own
      MJPEG or H.264 in 60 s Matroska segments, clusters of 1 s and `fdatasync` every second, the window added
      and removed while the recording runs, a drive thread for retention and saved clips, the clean-stop marker,
      data drive only (`RECORD_CAMERAS` with `DATA_DRIVE=1`); `f250.camera.v1` gained `WatchRecording` and
      `SaveClip`, `camera-ctl` `recording` and `save-clip`; 14 loop tests against a fake media, 5 with real
      pipelines from `videotestsrc` in Linux (segments read back with `matroskademux`); the dashboard's REC pill,
      REC dots in camera mode, Save clip there and on the Cameras tab, and an advisory for a camera that isn't
      recording (150 Flutter tests; checked in the browser with the simulated source). `[BENCH]` 2026-11-10 on the
      Pi with two webcams onto a tmpfs in place of the drive (plugins installed by hand from the build's RPMs):
      10 s segments, 1 s clusters (a copy of the open segment plays to ~0.75 s before the copy), retention, a
      saved clip, a clean stop in 356 ms, `kill -9` protecting the last minute, the no-drive advisory on screen,
      ~1 % of one core, the window live 37 ms after the move; the clock is now trusted from `timedatectl`
      (timesyncd doesn't run on the image). In the Yocto images from `f3bf43b` (camera-manager
      with GStreamer, the four recording packages): the development image flashed and recording `[BENCH]`. Still to do: a real drive and pulls of the power (ADR-0027 "To measure"), truck cameras (H33),
      per-camera caps and the reverse decoder.
      Truck cameras at 1080p `[BENCH]` 2026-11-29 (ADR-0027 and ADR-0009 amendments, bench-log): front an H.264 UVC
      camera, recorded as it comes and shown with FFmpeg's `avdec_h264` (~16 % of one core; `gstreamer1.0-libav` and
      `videoparsersbad` in the image recipe, `LICENSE_FLAGS` "commercial" accepted for libav and ffmpeg only; installed
      by hand, not yet in a built image); rear an AHD 1080p camera through an MJPEG-only USB adapter (~33 % to show,
      ~30 GB an hour recorded). Per-camera caps (`--camera-caps`, `CAMERA_CAPS_FRONT`…`_REAR`). Camera mode full
      width (800×435, a 16:9 picture whole at 773×435) with no buttons; a tap anywhere closes it, camera-manager
      reading the touchscreen itself (`CAMERA_TAP_CLOSE`); the tap that opens a camera doesn't close it. Taps from a
      virtual touchscreen, not a finger; no reverse from the truck yet.
      Re-encoding the rear to H.264 measured `[BENCH]` 2026-12-03 (ADR-0027 amendment, `agl/scripts/x264-bench.sh`):
      x264 ultrafast with an 8 Mbit/s ceiling ~0.9 of a core, 3.6 GB an hour instead of 30.7; not built into
      camera-manager. Time stamp `[BENCH]` 2026-12-03: a subtitle track in every segment, both cameras, UTC while the
      clock is trusted and "Clock not set" otherwise (`stamp.rs`); `gstreamer1.0-plugins-base-app` in the image recipe
      (installed by hand on the bench Pi), without it recording goes on video only.
      Clock trust `[SIM]` 2026-11-17 (ADR-0027 decision 10 amended): `RECORD_TRUST_CLOCK=always` names segments and
      applies the age limit on the clock as it reads, unless before 2026; default still network time, until H20 passes.
      Camera assignment and recording on screen `[SIM]` ([ADR-0029](architecture/adr/0029-settings-screen.md), 2026-11-11):
      `f250.camera.v1` gained `GetCameraSettings` (each camera's device, what records, why nothing can, and the
      cameras plugged in: `/dev/v4l/by-path/*-video-index0` labelled from `by-id`) and `SetCameraSettings` (checked,
      saved to `/var/lib/f250-camera/settings`, refused while a camera is on screen; camera-manager then stops cleanly
      and `exec`s itself, same PID). Once saved they replace `/etc/default/f250`'s `CAMERA_*` and `RECORD_CAMERAS`;
      recording still needs `DATA_DRIVE=1` (`--recording-allowed`). `camera-ctl settings`. Tested against the real
      binary with a fake `/dev`, including the restart in place. Not on the Pi yet ([agl.md](setup/agl.md) check 16)
      Recordings to a USB stick `[SIM]` ([ADR-0037](architecture/adr/0037-recordings-to-a-usb-stick.md), 2026-11-11):
      `services/usb-export` serves `f250.export.v1` (`ListRecordings`, `WatchExport`, `StartCopy`, `CancelCopy`) on
      `/run/f250-export/export.sock`; finds USB sticks in sysfs and udev's database, mounts each read-only for a moment
      (a stick with `f250/map.pmtiles` or `f250/routing.tar` is the map import's and never written), and read-write
      only while copying to `F250-recordings/` (`.part` then rename, files already there skipped, room and FAT's 4 GiB
      checked first), then syncs and unmounts before "safe to unplug". Copy only. Root with only `CAP_SYS_ADMIN`,
      private mounts, `block-sd` devices, no network; in `make deploy`, both images and `make agl-test`. 22 cargo
      tests (a directory as the stick: full, read-only, pulled mid-copy, map stick, cancelled, being written, sysfs
      parsing). Dashboard: Cameras → **Recordings to USB**: recordings by run, camera and time, saved clips marked,
      filters, tap/range/all, size against free space, progress, Cancel, and the result with "Safe to unplug" only
      from the service (20 Flutter tests at 800×480). Not on the Pi with a stick yet ([agl.md](setup/agl.md) check 19)
- [~] 6.7 power-manager: the DCDC-USB power key, pulse-only (no USB link, 2026-11-09), the 5-way switch ([ADR-0013](architecture/adr/0013-dcdc-usb-power-supply.md))
      Power key done `[SIM]`: `services/power-manager` reads every input device with `KEY_POWER`, ignores
      presses inside the boot window (`BOOT_KEY_IGNORE_S`, from the kernel's boot), and powers off on any later
      press (exit 42, `ExecStopPost` as root). Sandboxed unit, watchdog, in `make deploy` and both images.
      `[BENCH]` 2026-11-09 with the Pi's own button: power off after the window, a press at 12 s ignored.
      5-way switch read `[SIM]` ([ADR-0025](architecture/adr/0025-camera-switch-through-gpio-key.md)): five `gpio-key`
      overlays (pull-ups, keys F13–F17) in `config-f250.txt`; power-manager finds them by key bitmap, debounces
      (`--switch-debounce-ms`, only one contact closed, once per closure) and sends each move to camera-manager
      (`CAMERA_MANAGER`, ADR-0026). `make agl-test` checks every line names its key (the overlay's default is
      `KEY_POWER`). Not yet on the Pi (wiring checks 8–9).
      5-way switch for media and cameras `[SIM]` ([ADR-0051](architecture/adr/0051-five-way-switch-media-and-cameras.md),
      2026-11-21): a short press is media and calls (up/down volume, left/right previous/next, press play/pause,
      answer, hang up) through audio-manager's new `PressMediaKey`; held 600 ms (`SWITCH_LONG_PRESS_MS`, an
      example) it is the camera move it always was. Which wire is which direction is learned on the dashboard
      (Settings › System › 5-way switch: push each direction when asked; power-manager's `SwitchService` on the
      power socket), saved in `/var/lib/f250-power/switch`. Tested end to end on the Mac with the real binary and
      events in a FIFO; no switch wired yet.
      Day/night and the backlight `[SIM]` ([ADR-0028](architecture/adr/0028-day-night-and-backlight.md), 2026-11-11):
      `crates/daylight` (the sun's elevation, within 0.1° of an independent NOAA implementation; Auto/Day/Night with
      hysteresis; brightness levels and the ramp), Auto only on a configured location (`DISPLAY_LATITUDE/LONGITUDE`) and
      a synchronized clock (`crates/clock-sync`, now shared with camera-manager), otherwise the Day fallback with the
      reason on screen. power-manager ramps the backlight from its own thread (never below 10 %), keeps the driver's
      choice and levels in `/var/lib/f250-power/display`, and serves `f250.power.v1` on `/run/f250-power/power.sock`;
      `power-start` wrapper, udev rule for `brightness`, `ProtectKernelTunables` dropped for it. Tests: the logic, the
      writer against a fake sysfs, the real binary end to end; the dashboard's theme follows it (Settings → Display since ADR-0029:
      Auto/Day/Night, brightness, why Auto can't run; 22 Flutter tests). The location and the clock from GPS since
      2026-11-14 (6.4 above). On the Pi `[BENCH]` 2026-11-17 (check 15): the udev rule, the sandbox write, Day/Night ramping
      over ~1 s, the 10 % floor (26), the choice kept across a restart; `systemd-analyze security` 0.8 SAFE. Auto with a
      configured location not yet. Still to do: the hardware
      watchdog, and the dashboard's Power button becoming Restart once the DCDC-USB is installed

Settings tab `[SIM]` ([ADR-0029](architecture/adr/0029-settings-screen.md), 2026-11-11): Display (ADR-0028), Cameras
(assignment by USB port, Record for front and rear, Apply, Undo, Rescan, Use /etc/default/f250) and Units, moved out of
Diagnostics → Developer, which keeps the simulator and speed calibration. Units and the gauge profile are kept in
`F250_SETTINGS_FILE` (`/var/lib/f250-dashboard/settings.json` on AGL). Flutter tests for each state at 800×480 in both
themes; checked in the browser with the simulated camera-manager.

Home buttons and Back `[SIM]` ([ADR-0034](architecture/adr/0034-home-buttons-and-back.md), 2026-11-11): the bottom
bar is gone; Home is a 3 × 2 grid of buttons to Gauges, Media, Nav, Cameras, Settings and Diagnostics; every other
screen has Back at its top left (and Home beside it when Back wouldn't go Home). Power moved to Settings beside a new
Restart (exit status 43: `dashboard-stopped` and `run.sh` reboot). The status bar clock is flush right again (a loose
`Flexible` beside a `Spacer` had left blank space after it, worst with no scenario name, as on the truck). Widget
tests for each; `make agl-test` checks the exit codes agree. Not yet on the Pi's panel. Amended 2026-11-14 `[SIM]`:
a Phone button replaces Diagnostics on Home (before Settings), and Diagnostics opens from a button in Settings' section row.
Amended 2026-11-18 `[SIM]`: each Home button has a live line and chip (vehicle state and two readouts, track, route or
GPS, recording, phone, theme); a value that isn't current shows as "—". Not yet on the Pi's panel.

Gauge range bars and peaks `[SIM]` ([ADR-0050](architecture/adr/0050-gauge-range-bars-and-peaks.md), 2026-11-18): digital tiles
with a warning rule show a bar with its example advisory and critical zones and a marker at the current value (none when
it isn't current), and this drive's max (or min) on the status line, kept in the telemetry store from valid values only.
Not yet on the Pi's panel.

Cameras screen layout `[SIM]` ([ADR-0027](architecture/adr/0027-front-and-rear-recording.md) amendment, 2026-11-18): cameras
are picked on a top-down truck (Front above, Rear below, Left and Right beside it); recording is a card with the drive
and saved clips as bars, Save clip and Recordings to USB side by side. Not yet on the Pi's panel.

Settings › Display `[SIM]` ([ADR-0029](architecture/adr/0029-settings-screen.md) amendment, 2026-11-18): Units moved into
Display (three sections now); Theme is Auto, Day, Night with Auto shown dim when power-manager can't run it; brightness is
a ten-step bar between − and +. Not yet on the Pi's panel.

Media screen layout `[SIM]` ([ADR-0039](architecture/adr/0039-audio-manager.md) amendment, 2026-11-18): the source and
track beside the picture, badges on their own line, Phones as an icon (worded when it needs the driver), large transport
buttons, the volume as a bar between − and +. Not yet on the Pi's panel.

Settings › System `[SIM]` ([ADR-0029](architecture/adr/0029-settings-screen.md) amendment, 2026-11-18): the image's commit,
the OS, uptime, CPU temperature and the data drive, each saying why when it can't be read, and every service's link.
Not yet on the Pi: whether the dashboard can read those files under its sandbox is to be checked.

Nav speed and media strip `[SIM]` ([ADR-0030](architecture/adr/0030-navigation-position-and-raster-map.md) amendment, 2026-11-18):
the truck's speed ("—" when not current) and a one-row player beside the bottom buttons, in the width they leave. Not
yet on the Pi's panel, and not yet seen over a real map.

Phone call view `[SIM]` ([ADR-0045](architecture/adr/0045-phone-calls.md) amendment, 2026-11-18): the caller's initials, a large
timer, and a full-width row of 80 px buttons (a filled red Hang up or Decline, a filled green Answer). Not yet on the Pi's panel.

Call bar 68 px `[SIM]` ([ADR-0045](architecture/adr/0045-phone-calls.md) amendment 2026-11-18b): the caller and the call's time on
one line, icon buttons (filled red Hang up and Decline, green Answer); still over the screen, 16 px less of it. Not yet on
the Pi's panel.

Phone lists `[SIM]` ([ADR-0045](architecture/adr/0045-phone-calls.md) amendment 2026-11-18c): contacts' initials, Call as a green
phone icon in Contacts and Recent. Not yet on the Pi's panel.

Ringing call sheet `[SIM]` ([ADR-0045](architecture/adr/0045-phone-calls.md) amendment 2026-11-18d, owner's decision): a phone
ringing shows a 236 px sheet with 80 px Decline and Answer over the top of any screen (not blocking it); answered, the bar.
Not yet on the Pi's panel.

Settings › Speakers `[SIM]` ([ADR-0039](architecture/adr/0039-audio-manager.md) amendment, 2026-11-19): Display's row style,
− and + at both ends of every row (one step a tap, taps faster than a redraw each count), the crossover as a stepped bar,
a cab beside the rows showing where the sound is centred, and one status line. On the bench Pi's panel 2026-11-19 (simulated data; To USB on its real data drive).

Settings › Cameras `[SIM]` ([ADR-0029](architecture/adr/0029-settings-screen.md) amendment, 2026-11-19): a card per camera
(front and rear on top) with its port and whether it is plugged in, Record | Live only for front and rear, and Rescan,
Undo and Apply in one bottom row, Apply filled once something changed. On the bench Pi's panel 2026-11-19 (simulated data; To USB on its real data drive).

To USB layout `[SIM]` ([ADR-0037](architecture/adr/0037-recordings-to-a-usb-stick.md) amendment, 2026-11-19): counts on the
filters, a run's header that chooses all of it, a bar of the stick's used and chosen space with what is left after the
copy, and Copy filled when it would copy. On the bench Pi's panel 2026-11-19 (simulated data; To USB on its real data drive).

Nav › Places layout `[SIM]` ([ADR-0040](architecture/adr/0040-saved-places-and-spoken-directions.md) amendment, 2026-11-19):
each place's straight-line distance and direction from the truck (a dash without a current fix), Route as one filled
button, Home on a tinted card, an unnamed place as "Dropped pin", and Recent's count. Deployed to the bench Pi 2026-11-19, but
the list not yet looked at on its panel (the places there may be the owner's own).

Tyre pressure from Bluetooth sensors `[SIM]` ([ADR-0057](architecture/adr/0057-bluetooth-tyre-pressure.md), owner
2026-12-18; research in [tpms-ble.md](hardware/tpms-ble.md)): `crates/tpms` decodes ITPMS (K), DJTPMS and "BR"
advertisements (every formula `IMPORTED_UNVERIFIED`, tested against the frames the reverse-engineering projects
published), binds sensors by their payload ID to the truck's four wheels (not the spare) and a 4-tyre trailer, and judges them against
example limits (low, high, hot, fast leak, not heard, low battery). `services/tpms` listens through BlueZ (LE discovery on
its own adapter, never connecting) and serves `f250.tpms.v1`; `--simulate` has leak and quiet-sensor scenarios
(`make tpms`, part of `make sim`). The dashboard's Tyres screen opens from Gauges, laid out from a design review: the truck
and trailer drawn from above with each wheel's card beside it, only problems coloured, ages always shown and stale hatched;
the trailer switch on its panel; binding lists a sensor just screwed onto a valve first ("Just fitted", from its pressure
jumping off zero). Alerts in the banner on every screen. The spare isn't monitored (owner). Not done: the B-Qtech kit's
bench capture (which chip, the formulas, address stability, the repeater), the range test, the AGL recipe and unit.

## Phase 7 — Installation and reliability [HW] [HUMAN]

- [~] 7.1 Wiring diagrams: drafted 2026-11-16, **none signed off** except the temporary DLC hookup.
      [system-overview.md](wiring/system-overview.md) draws the whole unit and lists every connection (W1–W22);
      new sheets for the grounds and fuses (no external TVS: owner, 2026-11-16, ADR-0013 amendment) ([ground-and-protection.md](wiring/ground-and-protection.md)),
      the permanent CAN connection (adapter at the DLC on a Y-splitter, [can-permanent.md](wiring/can-permanent.md)) and
      USB and camera power (USB cameras, no 12 V feed, [usb-and-cameras.md](wiring/usb-and-cameras.md)), beside the
      existing power, 5-way switch and audio sheets. Open before sign-off: fuse ratings and the ACC wire (H22, H25),
      header pin 11 on the 8xOUT, header access with the DAC (H27), the parts (H10, H11, H32, H33),
      cable lengths and the amp's place (H37)
- [ ] 7.2 Electrical validation
- [ ] 7.3 Thermal validation
- [ ] 7.4 Communication stress tests
- [~] 7.5 Acceptance checklist and troubleshooting guide: written 2026-11-14 ([acceptance.md](setup/acceptance.md),
      [troubleshooting.md](setup/troubleshooting.md)), each item with what has been shown so far and where; the tools
      and services they name checked on the bench Pi (image cb62346). The checklist itself hasn't been run in the
      truck: it needs the installation (7.1, 7.2) first
- [~] 7.6 Head unit enclosure and dash mount ([ADR-0047](architecture/adr/0047-head-unit-enclosure.md), owner 2026-11-15): the display
      flush behind the radio opening on its own M3 holes, printed ASA parts joined with heat-set inserts, a rear box for the
      Pi, DAC, NVMe, DCDC-USB and fan, the amplifier on its own bracket. Design only: the glass template and the rails are
      modelled in Fusion from `mechanical/head-unit/parameters.json` (`make mech-fusion` builds them through Fusion's MCP
      server; the bodies, sketches and exported STLs checked against the display's drawing). Nothing printed.
      Next: the truck's measurements (H34–H37, [enclosure.md](hardware/enclosure.md)) and the glass template held behind the
      opening; then the side brackets and the rear box
