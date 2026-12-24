# Bench and installation log

Hardware evidence goes here: measurements, photos, `dmesg` and command output.
A feature is "hardware-tested" only when it has an entry here or in
[../diagnostics/VERIFICATION_LOG.md](../diagnostics/VERIFICATION_LOG.md).

## Entry template

```
## YYYY-MM-DD — <what was tested>

Hardware: <Pi 5 rev, HAT rev, cables, adapters>
Image: <Raspberry Pi OS / AGL 22.0.x prebuilt / meta-f250 @ git rev>
Setup: <config.txt lines, commands>

Result:
    <output / measurement>

Verdict: works | fails | partial — <what this does and does not prove>
Closes: <open-questions.md item, if any>
```

## Entries

## 2026-11-01 — OBDLink MX+ pairing method (reported by the owner)

Hardware: OBDLink MX+ `00:04:3E:85:EA:FC`
Setup: Bluetooth pairing with the MX+ from the owner's phone (the device used with Torque Pro)

Result:
    A pairing passkey was displayed. It was not 1234, and nothing had to be
    entered to complete pairing.

Verdict: the MX+ uses Secure Simple Pairing (passkey shown / confirmed), not
the legacy fixed PIN commonly documented as 1234. This doesn't yet show which
SSP variant the Pi's BlueZ will negotiate; record the `bluetoothctl` transcript
in Phase 3.5.2.
Closes: nothing; it corrects the pairing step in PROJECT_PLAN.md 3.5.2.

## 2026-11-01 — Pi 5 software bring-up on Raspberry Pi OS Lite, no display [BENCH]

Hardware: Raspberry Pi 5 Model B Rev 1.0, 8 GB, 128 GB SD card. **No display
attached** (the DSI cable has not arrived). No MX+ in range, no vehicle.
Image: Raspberry Pi OS Lite 64-bit, Debian 13 (trixie), kernel
`6.18.50+rpt-rpi-2712`. Repo at `3b27c69` plus the uncommitted `tools/pi` changes, copied with rsync.
Setup: `make pi-setup`, `make pi-build`, then `tools/pi/run.sh` over SSH.

Result:
    pi-setup   apt packages, rustup (1.99.1), fvm, Flutter 3.38.3 with the
               linux-arm64 Dart 3.10.1 SDK; BlueZ 5.82, bluetooth.service active;
               cage 0.3.1, grim 1.4.0
    pi-build   EXIT=0. Gateway (--features rfcomm), recorder, obd-console, and
               build/linux/arm64/release/bundle/f250_infotainment
    UI=0       sim gateway + recorder for 15 s; recorder rows VALID (rpm, ect,
               trans_temp); clean stop, no leftover processes
    UI=headless  app under cage on a 1280x720 virtual output (WLR_BACKENDS=headless).
               GLES2 renderer on V3D 7.1.7.0 (Mesa 26.2.2). grim screenshot shows
               the Home screen: SIMULATED badge, "Link up", values arriving over gRPC
               from the gateway, UNVERIFIED badges, 800x480 layout letterboxed
    shutdown   SIGTERM to run.sh stops app, recorder and gateway (exit 130);
               the app exiting stops the rest (exit 0). The first version
               ignored SIGTERM while the app ran; fixed in run.sh
    obdlink    TRANSPORT=obdlink without TRANSMIT: gateway PASSIVE_ONLY,
               obd-console stats 0.0 requests/s, `raw ATRV` REFUSED
               ("transmit disabled (--transmit not given)")

Verdict: partial. This shows the toolchain installs, everything builds natively
on the Pi 5 and the stack runs end to end on it [BENCH, simulated data]. It does
**not** show the display, touch or ribbon (3.5.1 stays open), `cage` on the
physical screen when started over SSH, Bluetooth to the MX+ (3.5.2) or anything
on the truck.
Closes: H17 (Flutter 3.38.3 builds and runs the Linux desktop app on the Pi 5).

## 2026-11-02 — Original 7" DSI display on the Pi 5, console only [BENCH]

Hardware: the Pi 5 from the 2026-11-01 entry, Raspberry Pi OS Lite (trixie).
Original Raspberry Pi 7" touchscreen on **DSI1** (the connector next to the
USB ports) with the 22-way to 15-way display cable. *Correction 2026-11-06:*
the `dmesg` below shows the RP1's DSI0 (`1f00118000.dsi`) and touch on I2C
bus 10 (`rp1/i2c@88000`, the DSI0 port's bus), so the panel is on DSI0
(CAM/DISP 0). See the 2026-11-06 AGL display entry. **No CarPiHAT fitted.**
`/boot/firmware/config.txt` unchanged (stock auto-detect, no overlay added).
Picture reported by the owner; `dmesg` below, no photo.

Result:
    picture    Boot messages and the Linux console show on the panel
    backlight  On (the console is readable)
    touch      Controller found (edt_ft5x06 at I2C 10-0038, see dmesg). Input not
               tested: Lite has no GUI, so nothing on screen reacts to touch
    app        Not run on the physical screen (`make pi-run` not tried yet)

`dmesg | grep -i -E 'dsi|panel|ft5406|edt|touch'`, the lines that matter (the
rest are `Fixed dependency cycle(s)` notices and IOMMU setup; no errors):

    [4.196174] drm-rp1-dsi 1f00118000.dsi: rp1dsi_host_attach: Attach DSI device name=tc358762 channel=0 lanes=1 format=0 flags=0x815 hs_rate=0 lp_rate=0
    [4.202758] [drm] Initialized drm-rp1-dsi 1.0.0 for 1f00118000.dsi on minor 0
    [4.318295] edt_ft5x06 10-0038: supply iovcc not found, using dummy regulator
    [4.324396] drm-rp1-dsi 1f00118000.dsi: [drm] rp1dsi: Nominal Byte clock 90000000 DPI clock 30000000 (parent rate 90000000)
    [4.707531] drm-rp1-dsi 1f00118000.dsi: [drm] fb0: drm-rp1-dsidrmf frame buffer device
    [4.723097] drm-rp1-dsi 1f00118000.dsi: rp1dsi_bind succeeded

So the RP1 DSI host bound the display's TC358762 bridge (1 lane) as DRM minor 0
(`/dev/dri/card0`), and the FT5x06 touch driver probed at I2C address 0x38.
The touch controller shows up on I2C bus 10 here, not the i2c-4/i2c-6 the
compatibility matrix lists for the display ports. **UNVERIFIED** why (bus
numbering or a mux on this kernel); check with `i2cdetect -l` if it matters
for AGL. The dummy `iovcc` regulator warning did not stop the driver probing.

Verdict: partial. The panel, cable and DSI0 (corrected, see above) work with stock Raspberry Pi OS
configuration, and the touch controller probes [BENCH]. This does **not** show
touch input, the dashboard under `cage` on the physical screen, or the ribbon clearing the HAT (H3).
Closes: nothing. 3.5.1 stays open (touch, app on screen, HAT fit).

Next, on the Pi's own console (not SSH), to finish 3.5.1:

```bash
sudo apt install libinput-tools && sudo libinput list-devices | grep -A2 -i touch
make pi-run                                        # app fullscreen under cage; tap the tabs
```

## 2026-11-02 — Dashboard and touch on the 7" display [BENCH]

Hardware and image as in the previous entry: original 7" display on DSI0 (corrected),
22-way to 15-way display cable, no CarPiHAT, stock `config.txt`. No MX+, no
vehicle. Reported by the owner; no photo or screenshot.
Run: `make pi-run` (simulator, transmits nothing), started on the Pi itself
as the previous entry's next steps say.

Result:
    app        The dashboard runs fullscreen under `cage` and fills the 800x480 panel
    touch      Taps work in the app

Verdict: pass for ADR-0005 stage 0 on Raspberry Pi OS [BENCH, simulated data].
Display, touch and the ribbon work, and the stack runs fullscreen on the
physical screen. Still not shown: the ribbon with the HAT fitted (H3), `cage`
on the physical screen when `make pi-run` is started over SSH, and any of this
under AGL (the AGL `config.txt` doesn't enable the display).
Closes: roadmap 3.5.1.

## 2026-11-02 — Mouse cursor on the dashboard under cage [BENCH]

Hardware and image as in the previous entry, plus a ROCCAT Suora USB keyboard.
No mouse or trackpad. Symptom: a mouse cursor drawn over the dashboard.

`sudo libinput list-devices | grep -E '^Device:|^Capabilities:'`:

    Device:  10-0038 generic ft5x06 (79)        Capabilities: touch
    Device:  ROCCAT ROCCAT Suora                Capabilities: keyboard
    Device:  ROCCAT ROCCAT Suora Mouse          Capabilities: pointer
    Device:  ROCCAT ROCCAT Suora System Control Capabilities: keyboard
    Device:  ROCCAT ROCCAT Suora Consumer Control Capabilities: keyboard pointer
    Device:  pwr_button                         Capabilities: keyboard
    Device:  vc4-hdmi-0                         Capabilities: keyboard pointer
    Device:  vc4-hdmi-1                         Capabilities: keyboard pointer

Cause: cage 0.3.1 shows a cursor whenever the seat has a pointer, and hides it
only when none exists (`seat.c`, "Hide cursor if the seat doesn't have pointer
capability"). The `vc4-hdmi-*` devices are the HDMI ports' CEC remote inputs.
They are there with no HDMI connected, so the cursor would appear in the truck
as well, not only with this keyboard.

Fix (not yet run on the Pi): `tools/pi/udev/90-f250-kiosk-input.rules` sets
`LIBINPUT_IGNORE_DEVICE=1` on `vc4-hdmi-[0-9]`, installed by `make pi-setup`.
The keyboard's pointer interfaces are left alone (bench only).
To verify: after `make pi-setup`, the command above no longer lists
`vc4-hdmi-0/1`; with the keyboard unplugged, `make pi-run` shows no cursor and
touch still works.
Closes: nothing until verified (see the next entry).

## 2026-11-02 — Cursor fix verified; `make pi-run` over SSH fails [BENCH]

Same Pi. `tools/pi` copied from `4e462a3` with rsync (the Pi's checkout is
`3b27c69` plus the copied files); `make pi-setup` run on the Pi by the owner.
The rule is at `/etc/udev/rules.d/90-f250-kiosk-input.rules`.

Cursor: `make pi-run` started on the Pi's console with the keyboard in shows the
cursor (the keyboard's own pointer interfaces). Unplugging the keyboard removes
it, and the dashboard stays up. With the keyboard out, libinput lists only:

    Device:  10-0038 generic ft5x06 (79)   Capabilities: touch
    Device:  pwr_button                    Capabilities: keyboard

`Gdk-Message: Unable to load  from the cursor theme` in `app.log` is the
app's GTK cursor lookup and had no visible effect.

SSH: `make pi-run` started over SSH fails after 10 s (two tries, 18:57 and
18:58). `app.log`:

    [libseat] [seatd/seat.c:80] Could not open terminal for VT 0: Permission denied
    [libseat] [libseat/libseat.c:73] Seat opened with backend 'builtin'
    [backend/backend.c:105] Timeout waiting session to become active
    [../cage.c:335] Unable to create the wlroots backend

Cause: `loginctl list-sessions` shows the console login on `tty1` with
`seat0` and the SSH sessions with no seat. libseat cannot use logind for a
session without a seat, so it falls back to its built-in seatd. That
needs to open the VT, which the user can't (`seatd` the daemon isn't
installed; `libseat1` 0.9.1).
Fix: TODO. The cage wiki's way is a systemd unit with its own VT and a PAM
session (`PAMName=`, `TTYPath=`), which gets a logind session on `seat0`
([Starting Cage on boot with systemd](https://github.com/cage-kiosk/cage/wiki/Starting-Cage-on-boot-with-systemd)).
Closes: the cursor fix (verified). Not the SSH start (see the next entry).

## 2026-11-02 — `make pi-start` / `pi-stop` over SSH [BENCH]

Same Pi, display and image; keyboard unplugged. `tools/pi` and `Makefile`
copied from the working tree with rsync. Simulator only, transmits nothing.
Run over SSH from the Mac: `make pi-start`, `make pi-status`, a `grim`
screenshot, then `tools/pi/service.sh stop`. Two cycles, 19:11 and 19:12.

Result:
    start      systemd-run unit f250-dashboard (transient), PAMName=login on tty7.
               loginctl: new session on seat0, tty7 (SSH sessions have no seat).
               cage: "connector DSI-1: Modesetting with 800x480 @ 60.029 Hz".
               Gateway, recorder and app running; processes in session-N.scope
    screen     grim screenshot: Home, SIMULATED, "Link up", 14/14 current,
               800x480, no letterboxing
    stop       systemctl stop signals run.sh only (KillMode=mixed); run.sh stops
               app, recorder, gateway: "Session saved in …", `stopped:` in
               session.txt, no processes left, tty7 session closed, chvt back to 1
    logs       first cycle: `journalctl -u f250-dashboard` had only systemd's own
               lines, because PAM moves the processes to the session scope. Fixed
               with SyslogIdentifier; second cycle: `journalctl -t f250-dashboard`
               has run.sh, cage and app output

Verdict: pass [BENCH, simulated data]. The dashboard can be started and stopped
over SSH. Not shown: starting it at boot (not set up), the owner looking at the
screen during the run (the screenshot is cage's output), the MX+.
Closes: the SSH start from the previous entry.

## 2026-11-02 — First MX+ session on the Pi: key on, then idle [TRUCK]

Hardware: the Pi 5 and display from the entries above, in the truck; OBDLink
MX+ `00:04:3E:85:EA:FC` in the DLC over Bluetooth (RFCOMM). No added wiring.
Run by the owner: `make pi-start TRANSPORT=obdlink TRANSMIT=1` at `4b586ac`,
19:50:05–19:56:17 (6 min 12 s), then `make pi-stop`. `obd-console` in a second
SSH session. Session: `~/f250-data/20261102-195005-obdlink/` on the Pi
(`traffic/adapter-traffic.1.log`, 12 838 lines; `obd-console-1793674333.log`).
Transmit opt-in (ADR-0007): `TRANSMIT=1`, read-only services only; nothing
outside `01 03 07 09 22` and the init `AT` commands appears in the traffic log.
Pairing itself was not logged (no `bluetoothctl` transcript).

Result:
    connect    one RFCOMM connect failure ("Connection reset by peer", os error 104),
               then connected; the first ATZ got no answer for 7.5 s, the second
               did: "ELM327 v1.4b". Init ATE0 ATL0 ATS0 ATH1 ATAT1 ATSP6 all OK
    adapter    raw ATRV 12.2V key on, 13.5–13.6V later (engine running);
               raw ATDPN 6 (matches the ESP32's protocol 6 on this truck)
    responders 7E8 and 7E9 both answer the 01 PIDs; 221674: 7E9 62 16 74 …, 7E8 7F 22 31
    values     at idle (console `pids`, 310 s): rpm 689.75, speed 0, ect 50 °C,
               iat 18 °C, load 38.8 %, baro 85 kPa, trans_temp 49.72 °C. Only
               trans_temp is VERIFIED_ON_TRUCK; the SAE PIDs use published
               formulas but have no verification-log entry for this session
    throughput 13.3 requests/s over 310 s (console `stats`); p50 65–84 ms,
               p95 96–127 ms. Failures: rpm 1/834, speed 5/533, load 2/361,
               trans_temp 1/268, ect/baro/iat 0
    run.sh     `make pi-stop` stopped it cleanly, but systemd marks the unit
               `failed` because run.sh exits 130 on SIGTERM (cosmetic, see below)

**A dropout, and its cause in the traffic log.** Times are ms since connect.

    17860 TX 010C ... 18084 / 18226 RX      replies slow from ~30 ms to 200–360 ms
    18294 TX 010D
    18795 TX (bare CR)                      500 ms timeout → client sends CR to provoke a prompt
    18925 RX >                              the LATE prompt of 010D; the client takes it
                                            as the answer to the CR and goes Idle
    18996 TX 010D
    18999 RX 7E803410D00                    3 ms later: the ELM's REPEAT of 010D (a bare CR
                                            repeats the last command), paired with the new request
    ...                                     replies stay one request behind; commands are sent
                                            before the prompt
    20855 TX ATRV → RX 7E803410D00          an ATRV "answered" with a speed reply
    21770 RX STOPPED                        the ELM aborted a command (a byte arrived mid-request)

What followed (gateway.log, which has no timestamps; times from the traffic log):
link DEGRADED ↔ RECOVERING_SOFT about ten times; from 24.8 s to 78.8 s only
ATRV went out (every 2–6 s), so the dashboard had no fresh PID data for 54 s.
From 80 s to ~145 s rpm, speed, ect and trans_temp were barely polled
(backed off; load and iat were), then full polling resumed without any
intervention and stayed clean to the end (≈13 requests/s, 140–370 s).

Interpretation (from this log; not yet reproduced on the bench):
- The recovery step is wrong for an ELM327. A bare CR means "repeat the last
  command", and the client treats the first `>` after it as the CR's answer,
  even when it is the timed-out request's own late prompt. One latency spike
  above 500 ms is enough to put replies out of step. The ESP32 firmware has
  the same step (`docs/esp32/OBD_PROTOCOL.md`, "Timeout → bare CR").
- Values were not mis-assigned across PIDs here: the positive-response echo
  check rejected mismatched replies (gateway: "speed: … Invalid ×1"), and a
  same-PID repeat carries that PID's own, one-cycle-old value.
- Why the latency spiked at 17.9 s is unknown (key on, engine off; Bluetooth?).
- Whether this is how the ESP32-era "frozen PID" started is a hypothesis for
  3.5.7, not shown.

Verdict: partial pass. The Pi drives the MX+ end to end: connect, init,
read-only polling at ≈13 requests/s, live values on the dashboard [TRUCK]. It
also shows a recovery bug that turns one slow reply into ~2 minutes of
degraded data. Not shown: a logged pairing transcript (3.5.2), recovery from a
real adapter freeze (H19), a drive.
Closes: nothing. 3.5.2 still needs the `bluetoothctl` transcript.
Follow-ups: fix the timeout recovery in `crates/elm` (and note it for the
ESP32); timestamps in gateway.log; `SuccessExitStatus=130` for the pi-start unit.
Update, same day: the recovery is fixed in `crates/elm` [SIM]. After a timeout
the client sends nothing and waits up to 1 s for the late prompt, then probes
with `ATI`. A test replays the 18294–18999 ms sequence above. Not yet run on the
truck. The ESP32 firmware still sends the bare CR (noted in
`docs/esp32/OBD_PROTOCOL.md`).

## 2026-11-02 — Second MX+ session, with the timeout-recovery fix: idle [TRUCK]

Same Pi, display and MX+, in the truck. Owner ran `make pi-start
TRANSPORT=obdlink TRANSMIT=1` at `d74f9af` (the ELM client waits for the late
prompt, then probes with `ATI`; no bare CR), 20:29:01–20:32:33 (3 min 32 s),
engine running at idle. No `obd-console` this time. Session:
`~/f250-data/20261102-202901-obdlink/` (`traffic/adapter-traffic.1.log`,
9 789 lines). Values below were decoded from the traffic log on the Mac
(SAE J1979 formulas; trans_temp with the registry's `((A*256)+B)/8` °F from
7E9), not read from the dashboard.

Result:
    connect    first try; ATZ answered in 881 ms ("ELM327 v1.4b"), init all OK
    gateway    gateway.log has only "listening on unix:/tmp/f250/vehicle.sock":
               no disconnect, no DEGRADED, no recovery
    timeouts   none. 2 488 request→prompt times: 51 under 50 ms, 2 010 at
               50–99 ms, 424 at 100–199 ms, 2 at 200–499 ms, none ≥ 500 ms;
               mean 82 ms. No bare CR, no ATI probe, no STOPPED
    throughput 222–258 requests per 20 s window (≈ 11–13/s) for all 210 s
    adapter    ATRV 13.8–13.9 V
    values     rpm 662.75–1281.50 (idle ≈ 690, one blip), speed 0, ect 54 °C
               throughout, iat 25 °C, load 7–46 %, baro 85 kPa,
               trans_temp 46.3–46.5 °C
    responders 7E8 and 7E9 both answer 010C: |difference| median 0.75 rpm,
               p95 3.75, max 58 (897 pairs). Run 1: median 0.25, p95 2.75

Same decode of the first session (19:50, `20261102-195005-obdlink`): rpm 0
until ≈ 215 s (key on, engine off), then ≈ 690 at idle, max 1084.75; ect
55 → 50 °C; iat 47 → 18 °C after the engine started; trans_temp 48.6–50.8 °C.

Verdict: pass for a clean session [TRUCK]: polling steady at ≈ 12 requests/s
for 3.5 min with no link events. It does **not** test the recovery fix: no
request timed out, so the new path never ran. That evidence needs a run where
a reply goes past 500 ms (longer sessions, a drive).
ECT reads flat at 54 °C for the whole run while being answered fresh
(different request each time), so this is not a transport freeze; whether
54 °C is right needs the cluster gauge or a scan tool beside it. ECT falling
55 → 50 °C at idle in the first session is unexplained (cold evening?), also
unchecked against the gauge.
Closes: nothing.

## 2026-11-02 — Dashboard Power button shuts the Pi down [BENCH]

Same Pi and display, indoors, simulator (transmits nothing). Pi at `eacb081`.
The owner started the dashboard (session `20261102-212819-sim`), tapped Power,
then Cancel, then Power and Shut down; the screen went dark. After the green
light stopped, they unplugged and replugged the Pi.

Result:
    offered    session.txt "power btn: offered": logind's CanPowerOff was "yes"
               in the kiosk session (polkit allow_active; no sudo, which needs a
               password on this Pi)
    shutdown   session.txt, in order: "power off: requested from the dashboard",
               then "stopped: 2026-11-02T21:28:47-07:00" (written by run.sh's
               ordered stop: app, recorder, gateway), then `systemctl poweroff`
    data       recorder export of a copy of the session database: 408 samples,
               32 events, last sample 26.9 s into the 28 s run; reads cleanly
    earlier    over SSH, `make pi-run` correctly said "No Power button" (no seat),
               then cage timed out; run.sh now refuses that case at once

Verdict: pass [BENCH, simulated data]. The button appears in a session that
owns the screen and runs the clean stop before powering off. Not shown from
logs: the OS shutdown itself (this Pi keeps no persistent journal and no
wtmp), only the owner seeing the screen go dark; how the run was started
(console or `make pi-start`) isn't recorded; Cancel was seen by the owner, not
logged; nothing in the truck yet.
Closes: the shutdown part of roadmap 3.5.3 on the bench.

## 2026-11-05 — USB CAN adapter: factory firmware is slcan [BENCH]

Jhoinrch RH-02 Pro plugged into the Pi 5 (Raspberry Pi OS, kernel
6.18.50+rpt-rpi-2712), Boot switch up, nothing on its terminals. The owner ran
`tools/pi/can.sh status`:

    No can0.
    slcan-looking serial ports:
      /dev/serial/by-id/usb-Openlight_Labs_CANable2_b158aa7_github.com_normaldotcom_canable2.git_206C34844546-if00
    Bus 001 Device 002: ID 16d0:117e MCS CANable2 b158aa7 github.com/normaldotcom/canable2.git

Result: the factory firmware is the CANable 2.0 **slcan** firmware,
normaldotcom/canable2-fw at commit `b158aa7` (its latest, 2022-07-07). This
settles the manual's contradiction.

Read from the firmware's source at that commit (not measured):

- `M1` (silent) sets `FDCAN_MODE_BUS_MONITORING` only while closed, and `O`
  (open, `can_enable()`) then sets `FDCAN_MODE_NORMAL` unconditionally. So the
  silent mode never takes effect.
- There is no `L` command (it falls to "invalid command"). `L` is what the
  kernel's slcan driver sends for `listen-only on`, and the firmware sends no
  ACK/NACK, so the kernel would not know it failed.

So with the factory firmware the adapter always ACKs frames on the bus, and the
listen-only first session (ADR-0007, ADR-0012) can't be done with it.

Mainline candleLight_fw doesn't support the STM32G431. Decision: flash
**Candlelight 2.5** (Elmue, MIT), which does, maps gs_usb listen-only to
bus-monitoring mode, and enumerates as `1d50:606f` for mainline `gs_usb`.
`tools/pi/can.sh flash` does it from a pinned commit (`12aa9fa`) with SHA-256
checks. Default build: "Multiboard" (internal RC oscillator, like the factory
firmware), because this unit shipped with old firmware and may predate the
25 MHz crystal its manual says RH-02 boards have "since 2026".

Also checked on the Pi [BENCH, adapter not flashed]: `can.sh flash` downloads
both builds and verifies their checksums, deletes a tampered file and refuses,
and stops when the adapter isn't in DFU mode; `can.sh listen` refuses with the
slcan firmware. `dfu-util` 0.11-3 is in the Pi's apt sources (now in
`make pi-setup`).

Closes: the factory-firmware question (compatibility matrix). Open: flashing
and `driver gs_usb` + `LISTEN-ONLY` on the bench.

## 2026-11-05 — USB CAN adapter flashed with Candlelight 2.5 [BENCH]

Same adapter and Pi, Pi at `5ca173a`. The owner ran `tools/pi/can.sh flash`
(default Multiboard build) with the Boot switch down, then switched it up and
replugged. The firmware file on the Pi (`~/f250-data/firmware/`) passed the
script's SHA-256 check. Kernel log and `lsusb -v` (read over SSH):

    20:00:08 usb 1-1: Product: DFU in FS Mode
    20:01:51 usb 1-1: New USB device found, idVendor=1d50, idProduct=606f, bcdDevice=26.10
    20:01:51 usb 1-1: Product: Candlelight 2.5 - Multiboard
    20:01:51 gs_usb 1-1:1.0: Configuring for 1 interfaces
    iManufacturer ElmueSoft (netcult.ch/elmue)

`tools/pi/can.sh status`:

    can0: driver gs_usb, state down
    can state STOPPED (berr-counter tx 0 rx 0) restart-ms 0
    gs_usb: tseg1 1..256 tseg2 1..128 sjw 1..128 brp 1..512 brp_inc 1
    gs_usb: dtseg1 1..32 dtseg2 1..16 dsjw 1..16 dbrp 1..32 dbrp_inc 1
    clock 160000000

Verdict: pass. The adapter enumerates as `can0` under mainline `gs_usb` with
no daemon; 160 MHz CAN clock; FD timing ranges present. Not yet shown:
listen-only (`can.sh listen`, needs sudo), the terminator readings, and any
frame on a bus.
Closes: flashing (roadmap 4.1).

## 2026-11-05 — USB CAN adapter: listen-only accepted [BENCH]

Same adapter (Candlelight 2.5 Multiboard), nothing on its terminals. The owner
ran `tools/pi/can.sh listen`:

    can0: <NOARP,UP,LOWER_UP,ECHO> ... state UP
    can <LISTEN-ONLY> state ERROR-ACTIVE (berr-counter tx 0 rx 0) restart-ms 0
    bitrate 500000 sample-point 0.875
    tq 12 prop-seg 69 phase-seg1 70 phase-seg2 20 sjw 10 brp 2
    clock 160000000
    bus-errors 0, error-warn 0, error-pass 0, bus-off 0; RX 0 packets, TX 0 packets

Verdict: pass for what a bench with no bus can show. The driver and firmware
accept listen-only at 500 kbit/s and the interface comes up error-active with
zero counters. Not shown: that the adapter really sends no ACKs. That needs a
second CAN node transmitting with the adapter as the only receiver (its frames
should then go unacknowledged); the firmware source maps listen-only to the
FDCAN's bus-monitoring mode, which is the evidence for now. The 87.5 % sample
point is the kernel's default for 500 kbit/s; the truck's own sample point is
unknown, and the listen-only capture's error counters will show whether it
matters.
Closes: listen-only on the bench (roadmap 4.1), except the no-ACK proof.
Open: the terminator readings and the breakout's continuity
([wiring sign-off](../wiring/dlc-can-adapter.md#sign-off)).

## 2026-11-05 — CAN adapter terminator and DLC breakout checks [BENCH]

Multimeter, adapter unplugged from everything. The owner confirmed:

- termination switch up: CAN H–CAN L does not read ≈ 120 Ω (terminator off)
- switch down: ≈ 120 Ω (terminator on); switch then left up
- the DLC breakout's continuity: plug pin 6, 14 and 5 to the wires that go to
  CAN H, CAN L and GND

Exact readings weren't recorded. Verdict: pass. Signed off in the
[wiring sheet](../wiring/dlc-can-adapter.md#sign-off).
Open (need the truck): DLC 6–14 ≈ 60 Ω with ignition off, adapter
disconnected and then connected; the 5V terminal left unconnected.

## 2026-11-06 — AGL 22.0.1 image as it comes, before deploy [BENCH]

Hardware: Raspberry Pi 5 Model B Rev 1.0, 8 GB. Ethernet. CAN adapter
unplugged. No HATs.
Image: AGL Vimba 22.0.1 `agl-ivi-demo-flutter-raspberrypi5`, flashed to SD,
first boot, nothing deployed.
Setup: on the Pi over SSH as root (agl.md §3 step 4):
`cat /etc/os-release; uname -r; cat /etc/default/flutter;
systemctl is-enabled systemd-networkd kuksa-can-provider can-dev-helper`

Result:
    ID=agl
    NAME="Automotive Grade Linux"
    VERSION="22.0.1 (vimba)"
    VERSION_ID=22.0.1
    VERSION_CODENAME="vimba"
    PRETTY_NAME="Automotive Grade Linux 22.0.1 (vimba)"
    CPE_NAME="cpe:/o:openembedded:agl:22.0.1"
    6.18.33-v8-16k
    FLUTTER_VERSION=3.38.3
    FLUTTER_RUNTIME=release
    LIBCAMERA_LOG_LEVELS=*:ERROR
    enabled          (systemd-networkd)
    enabled          (kuksa-can-provider)
    enabled          (can-dev-helper)

Verdict: works. The Pi 5 boots the 22.0.1 image and takes a root SSH login
over Ethernet. Release, kernel 6.18.33 and Flutter 3.38.3 match what the
manifest and our pins say, so `make deploy`'s engine check should pass. Both
KUKSA CAN units and systemd-networkd are enabled out of the box, as ADR-0015
expected from the source: masking them is the first thing `stage1-setup.sh`
does. The `-v8-16k` suffix is the kernel's local version (by its name, a
16 KB page-size build; not checked further). Not recorded: which hostname
reached the Pi, and what HDMI0 showed.
Closes: the "(on the image)" half of the systemd-networkd and demo CAN rows
in the compatibility matrix.

## 2026-11-06 — 7" panel dark under AGL: the overlay was on the wrong DSI port [BENCH]

Hardware: as in the previous entry, plus the original 7" display and the
22-way to 15-way cable, as on Raspberry Pi OS. CAN adapter unplugged.
Image: AGL 22.0.1 with Stage 1 deployed (`make deploy`, `--check` all ok),
`dtoverlay=vc4-kms-dsi-7inch` (no port parameter, so DSI1).
Read over SSH from the dev Mac.

Result, before the fix (owner: the panel stays dark after the reboot):
    card1 drm-rp1-dsi 1f00130000.dsi (DSI1), DSI-2 "connected", CRTC active
    with agl-compositor's 800x480 XR24 framebuffer; the dashboard renders
    (agl-screenshooter of DSI-2 shows the Home screen, simulated data)
    backlight 11-0045: brightness 255, bl_power 0
    edt_ft5x06 11-0038: touchscreen probe failed ... error -121
    I2C bus 11 = rp1/i2c@80000; bus 10 = rp1/i2c@88000 (DT aliases)

The backlight number proves nothing: the rpi-panel-attiny-regulator probe
(rpi-6.18.y) only writes registers and never reads one back, so it binds
with no panel on the bus. The touch controller's -121 (no ACK) shows nothing
is on DSI1's I2C. The Raspberry Pi OS entry's `dmesg` (2026-11-02) has
`1f00118000.dsi` and `edt_ft5x06 10-0038`: DSI0 and its bus.

Fix: `dtoverlay=vc4-kms-dsi-7inch,dsi0` in `agl/boot/config-f250.txt`,
installed with `stage1-setup.sh`, reboot. After:
    drm-rp1-dsi 1f00118000.dsi: Attach DSI device name=tc358762 ... lanes=1
    edt_ft5x06 10-0038 probes, no -121; input "10-0038 generic ft5x06 (79)"
    card1-DSI-1 connected; agl-compositor, f250-dashboard, -gateway and
    -recorder active; agl-screenshooter of DSI-1 shows the Home screen

Owner, after the fix: the dashboard shows on the panel and taps work.

Verdict: works. Under AGL 22.0.1 with Stage 1, the 7" panel on DSI0 shows
the dashboard fullscreen at 800x480 (flutter-auto, the compositor's
background surface, simulated data with the SIMULATED badge), and touch
works. Not shown: backlight dimming (check 4), the ribbon with a HAT fitted
(H3).
Closes: agl.md bring-up checks 1 (CAN safety, `--check`), 2 (display),
3 (touch), 5 (dashboard); H30.

## 2026-11-06 — Compositor abort after a deploy; the dashboard and compositor restart as a pair [BENCH]

Hardware and image as in the previous entry, Stage 1 deployed.

Owner: after a second `make deploy` (the obd-console fix), the panel is on but
black with a blinking cursor at the top (the text console).

Result:
    02:14:03  setup restarts f250-dashboard; the new flutter-auto logs
              "Wayland Dispatch Error: Connection reset by peer";
              agl-compositor: "code=dumped, status=6/ABRT"; no restart
              (the image's unit has no Restart=), so tty7 shows the console
    reproduced: `systemctl stop f250-dashboard` leaves the compositor running;
              `systemctl start f250-dashboard` then aborts it (core dump
              02:21:28). A second homescreen client per compositor run is
              what crashes it. Which assertion: unknown, no debug symbols

Fix (ADR-0016 addendum): the dashboard is BindsTo/PartOf/WantedBy the
compositor with no Restart= of its own, OnFailure= restarts the compositor,
the compositor gets Restart=on-failure (drop-in), and stage1-setup swaps
homescreen apps around a compositor restart. After deploying it:

    make deploy     setup restarts the pair; no new core dump; --check passes
                    (the drop-in and "agl-compositor.service running" are checked)
    kill -ABRT agl-compositor  02:23:39 dumped; 02:23:41 compositor and
                    dashboard started again (restart counter 1)
    kill -KILL flutter-auto    02:23:48 dashboard failed; OnFailure restarted
                    the compositor; 02:23:49 both running
    agl-screenshooter          the Home screen on DSI-1 afterwards

Verdict: works. A crash of either one, or a deploy, no longer leaves the
panel on the console. Not tested: a dashboard that crashes repeatedly (the
recover unit allows 5 restarts a minute, then stops).
Closes: nothing; check 7 (Power button) is still to do.

## 2026-11-06 — AGL bring-up checks 7, 8 and 9: Power button, CAN listen-only, RTC [BENCH]

Hardware and image as in the previous entry. USB CAN adapter (Candlelight
2.5, gs_usb) plugged in after `--check` passed; no CAN bus attached. No RTC
cell on J5.

Result:
    7 Power    The dashboard's Power button shut the Pi down (owner). The
               "power off: requested" journal line couldn't be read: the
               image's journal is volatile ("no persistent journal was found")
    8 CAN      f250-can status: can0, driver gs_usb, DOWN (nothing brought it
               up at boot). f250-can listen: <LISTEN-ONLY> ERROR-ACTIVE,
               500000 bit/s, sample point 0.875, berr-counter tx 0 rx 0,
               TX 0 packets
    9 RTC      rtc0 = rpi-rtc; dmesg "trickle charging enabled at 3000000uV"
               (our dtparam at the time); charging_voltage 3000000; at boot
               "setting system clock to 1970-01-01T00:00:08" (no cell, power
               was off); later hwclock -r and the system clock agree, synced
               from the network

Verdict: works, within what the bench shows. 7: the Power path powers off
(exit 42 → dashboard-stopped). 8: the AGL kernel and our override leave the
adapter down at boot and accept listen-only, as on Raspberry Pi OS; the
no-ACK proof still needs a second node. 9: the RTC and the charging
parameter work on AGL; holding time (H20) needs the cell. The charging line
is now commented until the rechargeable cell is fitted.
Closes: agl.md checks 7, 8 and 9 (H20 stays open).

## 2026-11-06 — Persistent journal on the AGL image [BENCH]

Hardware and image as in the previous entry.

Before: `journalctl -b -1` → "no persistent journal was found". `/var/log`
is a link to `volatile/log` on the `/var/volatile` tmpfs; journald has only
`RuntimeMaxUse=64M`. SELinux: disabled (`sestatus`).

Setup: `make deploy` with the journald drop-in (`Storage=persistent`,
`SystemMaxUse=50M`) and `var-volatile-log-journal.mount` (bind
`/var/lib/journal` → `/var/volatile/log/journal`, before
systemd-journal-flush). A `logger -t f250-test` marker, then a reboot.

Result:
    before reboot  findmnt: /dev/mmcblk0p2[/var/lib/journal] on
                   /var/volatile/log/journal; journal files under it;
                   --check: journal drop-in, mount enabled, mounted: ok
    after reboot   journalctl --list-boots: two boots; journalctl -b -1 shows
                   the marker and the shutdown through "Journal stopped";
                   the mount is back; compositor, dashboard, gateway and
                   recorder active
    unrelated      bthelper@hci0.service failed on this boot (Raspberry Pi
                   Bluetooth helper); not looked at yet

Verdict: works. Logs from before a reboot or a power-off can now be read.
Note the previous boot's first entry is dated 2026-10-27 (the image's build
time): no RTC cell, so early boot timestamps are wrong until network time.

## 2026-11-06 — AGL bring-up checks 4 and 6: backlight, gateway and recorder [BENCH]

Hardware and image as in the previous entry. Simulated data (TRANSPORT=sim).

Result:
    4 Backlight  The owner ran `echo 60 > /sys/class/backlight/10-0045/brightness`
                 and back to 255; no problem reported. Afterwards brightness,
                 actual_brightness 255, bl_power 0. systemd-backlight@backlight:10-0045
                 saves and restores the level across boots
    6 Gateway    f250-gateway and f250-recorder active. obd-console (no
                 options, finds /run/f250/vehicle.sock) lists the signals
                 with live simulated values (seen earlier the same day).
                 /var/lib/f250/: telemetry.sqlite 7.7 MB, -wal 4.3 MB,
                 f250:f250 0640, updated 02:40 (the recorder writes).
                 No sqlite3 on the image to count rows

Verdict: works. Check 6: the gateway serves the API on the AGL socket and
the recorder writes to the SD card. Check 4: the sysfs path takes writes; the
dimming itself was reported by the owner, not measured. Note for Phase 6.7
dimming: systemd-backlight restores the last level at boot, so a level the
dashboard sets at night comes back on the next start.
Closes: agl.md checks 4 and 6. With 1, 2, 3, 5, 7, 8 and 9 earlier today,
every bring-up check that needs no extra hardware passes; 10 (DAC8x) and
11 (NVMe) wait for the HATs.

## 2026-11-06 — systemd watchdog for the gateway and recorder on AGL [BENCH]

Hardware and image as in the previous entry. Simulated data (TRANSPORT=sim).
Setup: `make deploy` with `crates/sd-notify`: both units `Type=notify`,
`WatchdogSec=60` (gateway) and `30` (recorder). Then, over SSH,
`kill -STOP` on the gateway's main PID to freeze it, polling `systemctl show`
every 5 s. Times are the Pi's journal (UTC).

Result:
    after deploy  both Type=notify, active; StatusText "listening on
                  unix:/run/f250/vehicle.sock" and "session 9, recording from
                  unix:/run/f250/vehicle.sock"; WatchdogUSec 1min / 30s;
                  WatchdogTimestamp advancing; --check: all passed
    02:53:32      kill -STOP 1283 (gateway)
    02:53:41      recorder: "no snapshot from the gateway in 10 s; reconnecting"
    02:53:48–54:23 recorder: "the gateway did not start the snapshot stream",
                  every 7 s (5 s timeout + 2 s pause); still running
    02:54:27      systemd: "f250-gateway.service: Watchdog timeout (limit 1min)!",
                  SIGABRT, core dumped, "Failed with result 'watchdog'"
    02:54:29      restart counter 1; new gateway 1626 READY; the recorder is
                  stopped and started with it (Requires=), session 10
    02:55:22      agl-screenshooter: Home screen, "Link up · 49 s", simulated
                  values; the dashboard reconnected by itself

Verdict: works. A frozen gateway is killed and restarted by systemd within
WatchdogSec, and the dashboard and recorder recover without help. While the
gateway was frozen the recorder kept looping on its bounded waits instead of
hanging. What this does not show: the progress gate itself (a gateway whose
watchdog task runs while its control loop is stuck); SIGSTOP freezes both.
That logic is covered by tests `[SIM]` (`crates/sd-notify`). Each watchdog
kill leaves a core dump (`coredumpctl list`); systemd-coredump's limits apply.

## 2026-11-06 — `make logs` against the AGL Pi [BENCH]

Hardware and image as in the previous entry, right after the watchdog test.
Setup: `make logs PI=raspberrypi5.local` from the dev Mac.

Result:
    build/logs/f250-logs-raspberrypi5-20261107-025718.tar.gz, 34 KB:
    journals (f250-gateway, -recorder, -dashboard, agl-compositor, the masked
    KUKSA units, networkd, logind; two boots), kernel logs of both boots,
    setup-check.txt (--check, all ok), services.txt (systemctl status),
    can.txt (can0 DOWN, gs_usb, STOPPED), recorder.txt (telemetry.sqlite
    9.3 MB, f250:f250), storage.txt, system.txt, /etc/default/f250.
    journal-f250-gateway.txt has the watchdog kill from the previous entry

Verdict: works. The collection script runs on the AGL image and the archive
comes back with every section filled. Nothing on the Pi was changed.

## 2026-11-07 — First AGL source build in the build VM stops at task 9,758 [BENCH]

Hardware: the dev Mac (Apple Silicon); the `agl-build` Lima VM (Ubuntu 24.04
aarch64, 12 CPUs, 32 GiB RAM) with its disk on the External drive, which is a
Seagate ST9500325AS, a 5,400 rpm 500 GB laptop hard disk on USB.
Image: AGL 22.0.1 `agl-ivi-demo-flutter`, `raspberrypi5`, from source, at commit 47b7a2f.
Setup: `make agl-build`, started 2026-11-06 22:23.

Result:
    Sstate summary: Wanted 7098 ... Missed 7098 (from scratch)
    07:01  "Timeout while waiting for a reply from the bitbake server (60s)"
           at task 9,758 of 13,261. No ERROR lines; 4 warnings
           (shared sstate, a hash-equivalence timeout in ncurses, two QA notes)
    sar, 22:30–07:00: %iowait 20–80 % (about 52 % average after midnight);
           vda 86–96 % busy at 80–110 operations/s, await 90–330 ms
    06:56–07:13: Ubuntu's unattended-upgrades upgraded 14 packages in the VM
    No out-of-memory kills, swap almost unused. Disk used: 116 GB
    (downloads 41 GB, sstate-cache 9.8 GB)

    Resumed 09:36 (same tree): "Sstate summary: Wanted 2391 Local 502
    Missed 1889 Current 4707 (73% complete)"

Verdict: partial. The aarch64 build host gets through three quarters of a
from-scratch build with no build errors, so the host itself is not the
problem so far. The disk is the bottleneck. The BitBake client gave up when
its server stopped answering, and that happened while the automatic upgrades
added load to an already saturated disk; the timing points to that, but it is
not proven. Since then `setup-build-host.sh` turns off automatic apt updates.
Still unknown: whether the remaining 27 % (the Flutter engine and image
assembly among it) builds on aarch64, and whether the image boots.

## 2026-11-06 — CAN adapter on the truck: DLC resistance and first listen-only capture [TRUCK]

The owner measured DLC pins 6–14 with the ignition off and the adapter
disconnected: **≈ 62 Ω**, the two HS-CAN terminators in parallel (expected
≈ 60 Ω). Then connected the adapter through the DLC breakout (switch up, per
the bench check) and ran `tools/pi/can.sh listen` and `tools/pi/can.sh capture
120` (Pi still at `5ca173a`; session `20261106-090751-candump`).

Result: 85 390 frames in 120 s (712/s), 14 IDs, all 11-bit; no error frames;
error-active before and after with every error counter at 0; no gap over
50 ms. Census and analysis: [CAN_CENSUS.md](../diagnostics/CAN_CENSUS.md).

Verdict: pass. 500 kbit/s is right, and the adapter, breakout and listen-only
setup work on the truck. The truck's state wasn't recorded; the data looks
like key on, engine off.
Closes: the DLC resistance check with the adapter disconnected.
Open: the 6–14 reading with the adapter connected (a clean capture says the
bus is healthy but doesn't prove the adapter's terminator is off); the 5V
terminal check.

## 2026-11-07 — CAN adapter on the truck: idle and drive captures, one dropout [TRUCK]

The owner confirmed DLC 6–14 still reads ≈ 60 Ω with the adapter connected
(switch up). Two listen-only captures: idle with turn signals and two P→R→P
cycles (`20261107-113429-candump`, 242 s), then a drive
(`20261107-113837-candump`, 120 s). Analysis:
[CAN_CENSUS.md](../diagnostics/CAN_CENSUS.md).

Result: no error frames and every error counter at 0 in both. The drive has
no gap over 20 ms. **The idle capture has a 122 s silence** (+105.0 s to
+227.4 s): no frames in the log, and the kernel's RX count agrees. The bus
values on both sides of it are the same steady idle, so the truck didn't go
quiet; the interface wasn't reset and reported no error state. Cause unknown:
adapter or USB stall, or a wiring contact. The Pi's journal is volatile and
the Pi was powered off after the drive, so no kernel log survived.

Verdict: the adapter path works on the truck, but it can drop out silently.
`tools/pi/can.sh capture` now saves `kernel.log` (kernel messages during the
capture), `counters.log` (RX counts and CAN state every 5 s) and a gap
report in `session.txt`, and warns when frames stopped. Tested piecewise on
the Pi; not yet in a real capture.
Closes: the DLC 6–14 check with the adapter connected.
Open: the cause of the dropout; the 5V terminal check.

## 2026-11-07 — Correction: the CAN "dropouts" were wall-clock jumps [TRUCK]

The 122 s "silence" in the idle capture (entry above) was not a dropout.
Session `20261107-131852-obdlink` (MX+ polling, `CAPTURE=1`) showed the same
thing, a 391.6 s gap in the frame times, while the capture's `counters.log`
jumped from 13:19:02 straight to 13:25:39 with only about 5 s of frames
counted in between. Nothing stopped: the Pi's wall clock jumped forward, and
candump stamps frames with the wall clock. The idle capture likewise holds
exactly 120 s of frames, the length `capture 120` records.

Why the clock jumps, from this boot's journal:

    rpi-rtc: setting system clock to 1970-01-01T00:00:09 UTC (9)
    systemd: System time advanced to timestamp on /var/lib/systemd/timesync/clock: 13:28:41
    systemd-timesyncd: Initial clock synchronization to 13:32:09

`/sys/class/rtc/rtc0/battery_voltage` reads 0 and `charging_voltage` 0: no
working RTC battery, charging not enabled. So each boot starts at the last
shutdown time, and the clock jumps forward by however long the Pi was off
when NTP answers (here, on home Wi-Fi in the driveway). Away from Wi-Fi the
clock stays behind for the whole drive.

Verdict: the adapter, USB and wiring path have not lost frames in any
capture. `can.sh capture` now records the uptime in `counters.log` and
compares the wall clock with the monotonic clock at the end, so a jump is
labelled as one. Fix for the clock itself: the RTC battery and
`dtparam=rtc_bbat_vchg=3000000` ([Clock](../setup/raspberry-pi.md#clock),
H20).
Closes: the "unexplained dropout" from the entry above.

## 2026-11-07 — First AGL source build completes in the build VM [BENCH]

Hardware: as in the previous entry (the `agl-build` VM on the 5,400 rpm External drive).
Image: AGL 22.0.1 `agl-ivi-demo-flutter`, `raspberrypi5`, from source, at commit f0ca844.
Setup: after the stop in the previous entry, `make agl-build` again. The
Flutter engine's fetch had been cut off at 07:01 and its half-made checkout
made the retry fail ("remote origin already exists"); deleting
`tmp/work/aarch64-agl-linux/flutter-engine/3.38.3/sources/gn` let it fetch again.

Result:
    09:51  Sstate summary: Wanted 2130 Local 251 Missed 1879 Current 4968 (73% complete)
    14:01  Tasks Summary: Attempted 13261 tasks of which 9790 didn't need to be
           rerun and all succeeded. 1 warning (hash-equivalence database inside
           the build directory; now set beside sstate)
           bitbake exit 0 after 247 min
    BitBake time over both runs: about 12 h 45 min (8 h 38 min + 4 h 7 min)
    agl-ivi-demo-flutter-raspberrypi5.rootfs-20261107165116.wic.zst, 620 MB,
      sha256 20733e4691a58963f120a9a1077b04785b47b19a2d1433ad8417677a3ce771ed,
      with .wic.bmap and .manifest, copied to /Volumes/External/agl-images/
    Manifest: kernel 6.18.33-v8-16k, flutter-engine 3.38.3, agl-compositor
      0.0.24, flutter-ics-homescreen (the same kernel and Flutter as the
      prebuilt image in the 2026-11-06 entry)
    Disk at the end: VM 116 GB used (downloads 49 GB, sstate-cache 15 GB);
      the VM's disk file on External 103 GB. Peak during the build not measured

Verdict: works, for the build. An aarch64 Ubuntu VM on the Mac builds AGL
22.0.1 for the Pi 5 from source, Flutter engine included. Not shown: that the
image boots, or that it behaves like the prebuilt image. The next step is to
flash it to a spare card and run the agl.md bring-up checks.

## 2026-11-07 — CAN adapter in active mode on the truck (session B) [TRUCK]

The owner confirmed the adapter's 5V terminal is unconnected (the last row of
the [wiring sign-off](../wiring/dlc-can-adapter.md#sign-off)), unplugged the
MX+, switched `can0` to normal mode (`can.sh active`) and ran the gateway over
it (session `20261107-143822-can`, 97 s idle).

Result: 1672 frames transmitted, TX errors 0, bus errors 0, error-active with
both error counters at 0 from start to stop; 74 013 frames received (762/s,
the broadcasts plus the answers), no silence, no clock jump. Signal results:
[VERIFICATION_LOG](../diagnostics/VERIFICATION_LOG.md).

Also in the capture's `kernel.log`: `hwmon hwmon2: Voltage normalised` at
14:38:25, three seconds after the start: the Pi's supply had dipped below its
undervoltage threshold just before. The Pi rebooted before it could be checked
(`vcgencmd get_throttled` was 0 on the next boot). The temporary truck power
(roadmap 3.5.3) needs watching; next time run `vcgencmd get_throttled` before
powering off.

Verdict: pass. The adapter transmits on the truck cleanly. The wiring
sign-off is complete.
Closes: the 5V terminal check; active mode on the truck.

## 2026-11-07 — The source-built AGL image boots on the Pi and runs Stage 1 [BENCH]

Hardware: the bench Pi 5 and 7" DSI panel, on the SD card the prebuilt demo
image had been on (that card was re-flashed).
Image: `agl-f250-source-22.0.1-20261107.wic`, the image from the previous
build entry decompressed with `zstd -d` (3,037,933,568 bytes, as in its `.bmap`).
Setup: flashed from the Mac; `ssh root@raspberrypi5.local` (empty root password,
from `agl-devel`); key installed; `make deploy PI=raspberrypi5.local`; reboot.

Result:
    first boot     joins the network as raspberrypi5.local; kernel
                   6.18.33-v8-16k; os-release "Automotive Grade Linux 22.0.1 (vimba)"
    ssh-copy-id    hangs: its probe login succeeds with no password and waits
                   at a shell. Ctrl-C, then append the key by hand (agl.md)
    make deploy    ran through all seven stage1-setup.sh steps, no errors
    after reboot   systemd-analyze: 0.86 s kernel + 9.8 s userspace;
                   stage1-setup.sh --check: all checks passed (0 warnings)
    check 1        both KUKSA CAN units masked, networkd override, can0 absent
    check 2        card1-DSI-1 connected; agl-compositor active; the dashboard
                   loaded its AOT at 800×480 fullscreen; the owner sees the
                   dashboard on the panel
    check 3        "generic ft5x06" touch input present; the owner tapped the
                   nav bar and it responds
    check 4        backlight max_brightness 255
    check 6        gateway (sim, drive_cycle) and recorder active; obd-console
                   pids: eot 93.16 degC, trans_temp 58.65 degC, eot_ect_delta
                   5.17 degC Valid; recorder session 2 writing telemetry.sqlite
    check 7        dashboard Power: the Pi powered off; on the next boot
                   journalctl -b -1 shows "power off: requested from the
                   dashboard" at 02:37:53 and "Journal stopped" at 02:37:56
    unrelated      bthelper@hci0.service failed: "Can't init device hci0:
                   Operation not possible due to RF-kill". Also failed on the
                   prebuilt image (2026-11-06, persistent journal entry); not looked at yet

Verdict: works. The image built in the aarch64 VM boots and behaves like the
prebuilt 22.0.1 image for Stage 1. The VM stays the build host (ADR-0004).
Still to do on this card: check 8 (CAN listen-only), when the adapter is back.

## 2026-11-08 — The agl-f250 image (meta-f250) boots and passes Stage 1's check [BENCH]

Hardware: the bench Pi 5 and 7" DSI panel; the USB CAN adapter (gs_usb,
`1d50:606f`) was plugged in, not connected to any bus.
Image: `agl-f250-22.0.1-f16fc60.wic`, built in the build VM (now in
`~/agl-build-vm` on the Mac's SSD) from commit f16fc60 with `make agl-build`,
2,901,618,688 bytes, sha256 `486c3990…14ce90`. Before flashing, the image was
mounted read-only in the VM: `/etc/f250-release`, the five tools in
`/opt/f250/bin`, the `config.txt` block, the dashboard bundle, IDs 950, the
masks, the `00-f250.preset`, the wants links and `libsqlite3.so.0` all present.
Setup: flashed from the Mac; key installed by hand; **no `make deploy`**:
everything checked below came from the image.

Build fixes on the way (all [SIM] in `make agl-test`, then this build):
`CLEANBROKEN` (the repo's Makefile has no `clean`), `DEPENDS += "sqlite3"` (the
cargo class unbundles rusqlite), and the disable preset (`preset-all` fails on
a masked unit that a package presets enabled).

Result:
    first boot     raspberrypi5.local; os-release "Automotive Grade Linux 22.0.1
                   (vimba)"; kernel 6.18.33-v8-16k; /etc/f250-release
                   F250_SRCREV=f16fc60…; rpm: f250-system, f250-services and
                   f250-dashboard 0.1+git0+f16fc60bd0-r0
    boot time      systemd-analyze: 0.82 s kernel + 11.1 s userspace
    --check        /opt/f250/share/agl/scripts/stage1-setup.sh --check: all
                   checks passed (0 warnings)
    check 1        both KUKSA CAN units masked (is-enabled: masked), networkd
                   override present; can0 (the adapter) present, STOPPED, down
    check 2        card1-DSI-1 connected; agl-compositor active; the dashboard
                   loaded its AOT at 800 x 480 fullscreen; the owner sees the
                   dashboard on the panel
    check 3        ft5x06 touch input present; the owner confirms touch works
    check 6        gateway (sim, drive_cycle), recorder and dashboard active;
                   /run/f250/vehicle.sock f250:f250 0770; agl-driver in group
                   f250 (950); recorder session 1 writing telemetry.sqlite
                   (linked against the image's libsqlite3 3.51.3);
                   obd-console pids: eot 93.86 degC, ect 88.43 degC, trans_temp
                   61.03 degC, boost 32.98 kPa
    check 7        dashboard Power: the Pi powered off; on the next boot
                   journalctl -b -1 shows "power off: requested from the
                   dashboard" (dashboard-stopped) at 05:56:50 and "Journal
                   stopped" at 05:56:53, so the persistent journal works too
    failed units   none (bthelper@hci0 active this time; it failed on RF-kill
                   on the 2026-11-07 card)
    clock          journal times read Oct 27 until NTP synced (the image's
                   build-time clock floor); NTPSynchronized=yes by 05:50 UTC

Observed: EOT − ECT read STALE in four of five samples, VALID 5.38 degC in one.
`stats`: 15.8 requests/s; EOT and ECT were each read 41 times in 128 s (about
every 3 s, not their 500 ms), so the two inputs were often more than the
delta's 2 s skew limit apart. The scheduler stretching low priorities is the
known issue in [gateway.md](../setup/gateway.md#poll-intervals-and-the-throughput-budget);
nothing about the image.

Verdict: works. The image built from the layer gives the same head unit as
the prebuilt image plus Stage 1, with no sideload.
Still to do on this card: check 8 (CAN listen-only with the adapter on a bus).

## 2026-11-08 — The trimmed agl-f250 development image passes the bench checks; units sandboxed [BENCH]

Hardware: the bench Pi 5 and 7" DSI panel; the USB CAN adapter (gs_usb,
`1d50:606f`) plugged in, not on any bus. Ethernet.
Image: `agl-f250-22.0.1-33d8324.wic` (ADR-0021: AGL's compositor image plus
the head unit, no demo), built in the build VM from commit 33d8324,
1,718,406,144 bytes, sha256 `6a5b9b1b…4c01c0`. Flashed from the Mac; root's
key came from the image (`F250_AUTHORIZED_KEYS`), nothing installed by hand,
no `make deploy`.

Result:
    first boot     on the network about 55 s after power-on;
                   `ssh root@raspberrypi5.local` with the built-in key;
                   /etc/f250-release F250_SRCREV=33d8324…; rpm: f250-system,
                   f250-services, f250-dashboard 0.1+git0+33d8324979-r0
    boot time      systemd-analyze: 0.77 s kernel + 8.3 s userspace
                   (11.1 s userspace on the demo-based f16fc60 image)
    --check        all checks passed (0 warnings); flutter-ics-homescreen
                   "not installed"
    services       f250-gateway, f250-recorder, f250-dashboard,
                   agl-compositor, avahi-daemon, connman, bluetooth active;
                   ofono inactive and disabled; no failed units;
                   graphical.target
    CAN            gs_usb loaded; can-raw and can-isotp present as modules;
                   can0 STOPPED, down
    gateway        sim (drive_cycle); obd-console pids all Valid
    disk           / 785 MB used of 1.4 GB
    Bluetooth      hci0 present, but **Powered: no**: connman's settings have
                   `[Bluetooth] Enable=false` and the controller is rfkill
                   soft-blocked (bthelper: "Failed to set power on"). The MX+
                   over RFCOMM would need it on; not fixed here (ADR-0021).

Sandbox (ADR-0021 §10). Tried first as runtime drop-ins in
`/run/systemd/system`, then the edited unit files copied over the image's in
`/etc/systemd/system` (`systemd-analyze verify`: clean), all four services
restarted. After 75 s: all active, NRestarts 0 (past both watchdogs), no
errors in their journals, obd-console still reading live values.

    systemd-analyze security    before   after
    f250-gateway                 6.8      1.6
    f250-recorder                5.3      0.2
    f250-dashboard               9.2      0.6

With the sandbox on, the owner confirms: the gauges move on the panel, touch
works, and the dashboard's Power button turned the Pi off (it then stopped
answering on the network).

Not covered: the gateway's sandbox with the `obdlink` (serial, RFCOMM, TCP)
and `can` transports; only the simulator ran.

Verdict: works. The trimmed development image replaces the demo-based one on
the bench. The sandboxed units go into the next build.
Still to do: boot `agl-f250-release` (key-only SSH, password refused); CAN
check 8.

## 2026-11-08 — The agl-f250-release image boots; root by key only [BENCH]

Hardware: as above. Image: `agl-f250-release-22.0.1-33d8324.wic` (ADR-0021),
1,085,904,896 bytes, sha256 `61c45d8e…8cd5e5`. Built from the same commit as
the development image above, so **without** the 759f807 sandboxes. Flashed by
the owner; nothing installed by hand.

Result:
    login          `ssh root@raspberrypi5.local` with the built-in key: works
    passwords      /etc/shadow: no account has a usable password (root `*`).
                   sshd -T: permitrootlogin prohibit-password,
                   permitemptypasswords no. An empty-password login with no
                   key is refused for root, agl-driver and f250 ("Permission
                   denied (publickey,password)")
    --check        all checks passed (0 warnings)
    services       f250-gateway, f250-recorder, f250-dashboard,
                   agl-compositor, avahi-daemon, bluetooth active; ofono
                   inactive; no failed units
    tools          absent: gdb, strace, perf, screen, mc, rpm, opkg, dnf,
                   systemd-analyze. Present: candump, lsusb, blkid, mkfs.ext4,
                   rsync
    disk           / 525 MB used of 851 MB

`systemd-analyze` isn't on the release image, so exposure scores are measured
on the development image; the units are the same files.

Verdict: works. The release image locks root to the built-in key.
Still to do: boot `agl-f250-release-22.0.1-759f807.wic` (the sandboxed
units) and check its services run.

## 2026-11-08 — Sandboxed release image (759f807): no dashboard on a fresh card; fixed [BENCH]

Image: `agl-f250-release-22.0.1-759f807.wic`, flashed by the owner. The
panel stayed empty.

    cause          flutter-auto aborted (SIGABRT, core dump) at start:
                   "filesystem error: in create_directories: Read-only file
                   system [/home/agl-driver/.flutter-auto]". ProtectHome=
                   read-only allowed writes only to ~/.cache and
                   ~/.flutter-auto, and only if they already existed; on a
                   fresh card ~/.flutter-auto doesn't. Three crashes, then
                   agl-compositor hit its start limit, so the panel stayed empty.
    missed because on the development image the directory was already there
                   from earlier runs without the sandbox.
    tried          ProtectHome=yes with private directories: "Failed to
                   connect to Wayland display. Permission denied" (it also
                   hides /run/user).
    fix            StateDirectory= and CacheDirectory= f250-dashboard (systemd
                   creates them, owned by agl-driver, 0700),
                   HOME=/var/lib/f250-dashboard,
                   XDG_CACHE_HOME=/var/cache/f250-dashboard; home read-only,
                   nothing written there.
    test           the fixed unit copied to /etc/systemd/system, both
                   directories deleted, reboot: compositor and dashboard
                   active, no restarts; flutter-auto, Mesa's shader cache,
                   fontconfig and GStreamer write only in the new
                   directories; --check passes. bthelper@hci0 failed this
                   boot (rfkill; see the Bluetooth note above).
    owner          with the fixed unit on the 759f807 release card: the
                   dashboard shows on the panel, touch works, and Power turns
                   the Pi off.

Verdict: works. The sandboxed release image needs the fixed unit, so 0233cca
is the release image for the truck (`agl-f250-release-22.0.1-0233cca.wic`).

## 2026-11-08 — Gateway's CAN transport inside its sandbox, on vcan [BENCH]

Card: the 759f807 release card with the fixed dashboard unit. Every file
from `agl/rootfs/` matches 0233cca, and the binaries are the same (0233cca
changed only the dashboard unit). The Pi's USB CAN adapter was plugged in,
but not used: the test ran on a virtual interface, so nothing went on a bus.

    setup          modprobe vcan; ip link add vcan0 type vcan; up.
                   /etc/default/f250: TRANSPORT=can TRANSMIT=1 CAN_IF=vcan0
                   ENABLE=eot; systemctl restart f250-gateway
    transmit       requests on 7DF at the scheduled rate (candump); no
                   system-call or address-family denial, NRestarts=0. With
                   nothing answering: SUSPECT → BACKOFF → QUARANTINED and
                   link DEGRADED ⇄ RECOVERING_SOFT, as designed.
    receive        a shell responder (candump | cansend) answered SAE 01 0C
                   and 01 05 from 7E8 with arbitrary values. Both PIDs stayed
                   ACTIVE at ~4 Hz; the traffic log in /var/lib/f250/traffic
                   records each TX/RX pair.
    reverted       /etc/default/f250 restored (TRANSPORT=sim), vcan0 deleted.

Verdict: the gateway's sandbox allows the SocketCAN transport. Not tested:
`f250-can active` on a real `can0` with the sandboxed gateway (the truck
drive will be the first), the obdlink serial and RFCOMM transports.

## 2026-11-08 — Wi-Fi never comes up after boot on AGL: connman loses wlan0; patched [BENCH]

Same card. `connmanctl enable wifi` worked, but `connmanctl scan wifi`
answered "Not implemented" and `connmanctl services` listed only Ethernet.
The radio is fine: brcmfmac loads firmware 7.45.265, rfkill shows wlan
unblocked, wpa_supplicant runs.

    symptom        connman logs lo, eth0 and can0 at start, never wlan0.
                   `ip link set wlan0 down; up` makes it appear ("Adding
                   interface wlan0 [ wifi ]"), and the scan then lists the
                   nearby networks. After a reboot, with WiFi Enable=true in
                   /var/lib/connman/settings, it is missing again.
    cause          connmand -n -d: the startup link dump returns three
                   NEWLINK messages (lo, eth0, can0: 1468 + 1528 + 1008
                   bytes) and DONE; wlan0 only arrives later as an event.
                   connman 2.0's netlink_event() (src/rtnl.c) reads into
                   `unsigned char buf[4096]` and ignores truncation. This
                   kernel has CONFIG_PAGE_SIZE_16KB=y, so NLMSG_GOODSIZE is
                   8 KiB less overhead and a dump packs more than 4096 bytes
                   into one message: wlan0's record was cut off. (Kernel
                   source of this build: include/linux/netlink.h,
                   net/netlink/af_netlink.c.)
    not the cause  systemd-networkd lists wlan0 as unmanaged; connman's
                   NetworkInterfaceBlacklist doesn't match it.
    fix            meta-f250 patches connman to read 32768 bytes, the most
                   the kernel puts in one message
                   (recipes-connectivity/connman). Both images need a
                   rebuild.

Verdict: on 759f807/0233cca, Wi-Fi works only after something toggles wlan0,
so the Pi can't join a phone hotspot on its own.

## 2026-11-08 — Release image e82719f: connman sees wlan0 at boot [BENCH]

Image: `agl-f250-release-22.0.1-e82719f.wic` (sha `e01ec7ec812ab724…`),
flashed by the owner, booted on Ethernet. `/etc/f250-release`: e82719f.

    boot           gateway, recorder, dashboard active. connman's log:
                   "wlan0 {create}", "Adding interface wlan0 [ wifi ]" at
                   start, with nothing toggling the link.
    scan           connmanctl enable wifi; scan wifi: "Scan completed",
                   the nearby networks listed.

Verdict: the connman patch works.

    hotspot        the owner joined the phone's hotspot with connmanctl
                   (agl.md, Wi-Fi): wlan0 10.238.106.42/24, saved with
                   AutoConnect=true; the clock synchronized over it.
    reboot         rejoined on its own, same address; gateway, recorder,
                   dashboard active.

The Pi is ready for the truck session (can.md, On the AGL image).

## 2026-11-08 — Gateway traffic log carries its rotation across starts [BENCH]

The gateway built from the working tree (arm64, `--features rfcomm`) run by
hand on the e82719f card, three times for 4 s each on vcan0, with
`--traffic-log /root/traffic-test`. Nothing on a bus; the installed gateway
untouched.

    start 1        current=1, adapter-traffic.1.log (23 lines)
    start 2        current=2, file 1 kept, adapter-traffic.2.log written
    start 3        current=3, files 1 and 2 kept, adapter-traffic.3.log

Verdict: works. The image still has the old gateway, which truncates file 1
at every start, until the next image build.

## 2026-11-08 — Release image 7f9fa37: root fills the card on the first boot [BENCH]

Image: `agl-f250-release-22.0.1-7f9fa37.wic` (sha `bb9da0e574ddef93…`),
flashed by the owner to the 7.3 GB bench card (15333376 sectors).
`/etc/f250-release`: 7f9fa37. Checked over SSH as root ([ADR-0022](../architecture/adr/0022-grow-root-on-first-boot.md)).

    first boot     f250-grow-root: "/ is /dev/mmcblk0p2, partition 2 of
                   /dev/mmcblk0: 899 MiB, 6451 MiB after it". sfdisk moved
                   p2's end from sector 2120907 to 15333375 (start 278528
                   unchanged, p1 untouched); its own re-read failed ("Device
                   or resource busy"), as in the loop test, and partx gave
                   the kernel the new size. systemd-growfs: "Successfully
                   resized "/" to 7.1G bytes". About 2 s in all.
                   lsblk: mmcblk0p2 7.2G. df -h /: 7.0G, 527M used, 6.2G
                   free (was 851M with about 250M free on e82719f).
                   gateway, recorder, dashboard active; stage1-setup.sh
                   --check: all checks passed (0 warnings).
    second boot    after `systemctl reboot`: "7351 MiB, 0 MiB after it",
                   no table write (sfdisk -d identical before and after),
                   growfs a no-op; df -h / unchanged; all services active.

Verdict: works on the Pi. At ~120 MB an hour, a candump capture now has
about 50 hours of room. The card has a new SSH host key (re-flashed).

## 2026-11-08 — Release image df61324: all of today's fixes together [BENCH]

Image: `agl-f250-release-22.0.1-df61324.wic` (sha `5003ded3d9b8a7bb…`), the
merge of the grow-root branch into the connman and traffic-log fixes.
Flashed by the owner to the 7.3 GB bench card, first boot on Ethernet.
`/etc/f250-release`: df61324. Checked over SSH as root.

    root           f250-grow-root ran on the first boot (sfdisk, then
                   systemd-growfs "resized / to 7.1G"). df -h /: 7.0G,
                   528M used, 6.2G free.
    Wi-Fi          connman logged "Adding interface wlan0 [ wifi ]" at
                   boot; `connmanctl scan wifi` lists the networks; the
                   owner joined the phone hotspot (AR, connected).
    services       f250-gateway, f250-recorder, f250-dashboard,
                   agl-compositor, connman, bluetooth active; no failed
                   units.
    traffic log    temporarily TRANSPORT=can, CAN_IF=vcan0, TRANSMIT=1,
                   ENABLE=eot (nothing on the vehicle; vcan is local).
                   Three restarts gave adapter-traffic.1/.2/.3.log and
                   `current` = 1, 2, 3: each start kept the file before
                   it. Each file opens with "opened vcan0" and the 7DF
                   requests. /etc/default/f250 restored to the shipped
                   sim defaults afterwards; vcan0 removed.

Not covered here: the can0 adapter and the truck (the same gateway code ran
[TRUCK] on 9dce16d's card), and the hotspot rejoin across a reboot on this
card (done on e82719f).

Verdict: the image the truck will run works on the bench. Before the drive,
set /etc/default/f250 for CAN (docs/setup/can.md#on-the-agl-image).

## 2026-11-08 — Gateway 38af731 sideloaded: pinned requests go out physically [BENCH]

The df61324 card in the truck, over the hotspot. Only two files changed,
the image's copies kept beside them as `*.df61324`, and the swap noted in
`/etc/f250-overrides`:

- `/opt/f250/bin/vehicle-gateway`: 38af731, built for aarch64 in
  `rust:1-bookworm` (`--features rfcomm`; sha256 `65685290db69c1cc…`).
  The `f250-arm64-build` deploy image wasn't on the Mac, and a full
  `make deploy` would also rerun stage1-setup on a release image.
- `/opt/f250/libexec/gateway-start`: passes `PINNED` (`--can-pinned`).

Check, with `CAN_IF=vcan0` for a moment (no vehicle; nothing answered):
the gateway's traffic log `adapter-traffic.5.log` shows `TX 7E0 03 22 13 10`
×3 and `TX 7E1 03 22 16 74` ×3, and no `7DF 03 22` frame; candump on vcan0
saw 19 `7DF` (the SAE PIDs), 3 `7E0`, 3 `7E1`. Same sandbox, same unit.
Then back to `CAN_IF=can0` (`TRANSPORT=can TRANSMIT=1 ENABLE=eot`, PINNED
unset → physical); gateway, recorder, dashboard active.

Not covered: the truck's answers to the gateway's own physical polls (only
`obd-console raw` has had them so far, VERIFICATION_LOG 2026-11-08) and a
drive. To go back: `PINNED=functional` in `/etc/default/f250`, or restore
the `*.df61324` files.

## 2026-11-09 — Image 288d091: Bluetooth on, make deploy onto a built image, the power key [BENCH]

Hardware: the bench Pi 5 and 7" DSI panel, Ethernet and the owner's phone
hotspot. No CAN adapter, no MX+ powered, no vehicle.
Image: `build/agl/agl-f250-22.0.1-288d091.wic` (the development image),
flashed by the owner. Checked over SSH from the dev Mac as root (key auth;
the re-flashed card's new host key cleared with `ssh-keygen -R`).

Result:
    first boot     f250-grow-root grew root to 6.9 GB (5.8 GB free);
                   `systemctl is-system-running`: running
    --check        all checks passed (0 warnings), with the new Bluetooth
                   section and power-manager's binary and unit
    Bluetooth      connmand runs `-n --noplugin=bluetooth`; rfkill0
                   (bluetooth) soft=0 hard=0; `bluetoothctl show`: Powered
                   yes, PowerState on, Discoverable no, Pairable no
                   (ADR-0023). systemd-rfkill keeps a state file per switch
    Wi-Fi          `connmanctl enable wifi` + `scan wifi`: 10 networks. The
                   owner joined the hotspot (wlan0 10.238.106.42); it
                   rejoined by itself after each of the three reboots below
    make deploy    `SKIP_BUILD=1 make deploy PI=raspberrypi5.local` onto the
                   built image (first time on a meta-f250 image): all eight
                   stage1-setup steps, no errors; the only change was
                   config.toml (rsync --delete removes it, step 6 puts it
                   back, same content). Services, dashboard and --check fine
                   afterwards.
                   **Found:** 139 files under /opt/f250 and the bundle were
                   owned by the Mac's uid/gid (561676754): rsync -a as root
                   keeps the sender's numeric owner; `rpm -V
                   f250-dashboard` flagged them. Fixed in deploy.sh (-rlpt,
                   then chown root:root); a second deploy left 0 such files
    power-manager  reads three KEY_POWER devices: event0 and event2
                   (vc4-hdmi-0/1, the HDMI ports' CEC inputs) and event4
                   (`pwr_button`, the Pi 5's button). Boot window measured
                   from /proc/uptime inside the sandbox ("7s after boot")
      dry run      `power-manager --dry-run --boot-key-ignore-s 0` (service
                   stopped): three presses of the onboard button logged on
                   event4 at 105.3, 125.4 and 128.2 s
      power off    a press at 279 s: "power off: power key after the boot
                   window", power-manager-stopped "power off: the power key,
                   after the boot window", systemd-shutdown synced and
                   powered off (journalctl -b -1)
      boot window  booted with the button; a press at 12.2 s after boot:
                   "ignored: inside the boot window (the supply's ON
                   pulse)"; the Pi stayed on
    dashboard      its Power tab (confirm) powered off through
                   dashboard-stopped, as before: "power off: requested from
                   the dashboard"

Not covered: the DCDC-USB's PSW pulse on J2 (not bought; the onboard
button stands in for it, which the Raspberry Pi docs say J2 duplicates),
pairing the MX+ and the `obdlink` transports in the gateway's sandbox (the
MX+ needs 12 V on its OBD pins), and an incoming pairing attempt against
`Pairable: no`.

Verdict: ADR-0023 and the power key work on the Pi. A TV remote over
HDMI-CEC could also power the Pi off, as it would through logind; there is
no HDMI display in the truck.

## 2026-11-09 — A USB webcam (UVC) on image 288d091 [BENCH]

Hardware: Pi 5 on the bench; Logitech Webcam C250 (`046d:0804`), plugged in
while running, on a USB 2.0 port (bus 3, high-speed)
Image: AGL 22.0.1, `agl-f250` from meta-f250 @ 288d091
(`/etc/f250-release`)
Setup: none. The image has only the GStreamer core (`gstreamer1.0` 1.28.5:
no `v4l2src`, no decoders, no video sinks) and no `v4l2-ctl`, so the check
used a throw-away Python script driving the V4L2 ioctls directly (format
enumeration, `S_FMT`, four mmap buffers, `STREAMON`, 90 frames), run as root
and removed afterwards.

Result:

    dmesg     uvcvideo 3-2:1.0: Found UVC 1.00 device <unnamed> (046d:0804)
              (plus its microphone as a USB audio device)
    nodes     /dev/video0 capture (root:video 0660), /dev/video1 metadata
    formats   YUYV and MJPG, each at 640x480, 640x400, 640x360, 352x288,
              320x240, 176x144, 160x120; 30/25/20/15/10/5 fps
    MJPG      640x480: 90 frames, first after 388 ms, 26.8 fps over the run
              by driver timestamps (the 384 ms start-up gap included),
              13.6 kB per frame; a real picture (the ceiling and its fan)
    YUYV      640x480: 90 frames, first after 156 ms, 28.9 fps, 614400
              bytes per frame, luma 71-240

Verdict: works — a UVC camera needs no vendor driver on the AGL kernel, and
streams 640x480 at about 30 fps in both formats. It does not prove anything
about the ADR-0009 rendering choice, latency, CPU, three cameras on the USB
bus, or a truck camera (this webcam is a bench stand-in). Before camera-manager
can use GStreamer, the image needs at least the V4L2 and JPEG plugins
(gst-plugins-good) and a sink, and the service needs the `video` group.

## 2026-11-09 — GStreamer camera pipelines on image 6114c52 [BENCH]

Hardware: as in the entry before: Pi 5 on the bench, the 7" DSI touchscreen,
the Logitech C250 webcam on USB 2.0
Image: AGL 22.0.1, `agl-f250` from meta-f250 @ 6114c52
(`/etc/f250-release`), flashed fresh by the owner; the dashboard running
(`f250-dashboard.service`, simulated data)
Setup: none on the image. Pipelines run from SSH; the `waylandsink` one as
`agl-driver` (in `video`) with `XDG_RUNTIME_DIR=/run/user/1001
WAYLAND_DISPLAY=wayland-0`. Screen captured with `agl-screenshooter`.

Result:

    elements  v4l2src, jpegdec, videoconvert, videoscale, appsink,
              waylandsink, fpsdisplaysink, videotestsrc all present
              (gst-inspect-1.0 --exists); multifilesink is not (not needed)
    v4l2-ctl  --list-devices: "UVC Camera (046d:0804)" on /dev/video0
              (+ /dev/video1 metadata); the Pi's ISP (pispbe) on video20-35
    MJPEG     v4l2src ! image/jpeg,640x480,30/1 ! jpegdec ! videoconvert !
              BGRA ! fakesink: 300 buffers in 10.46 s (~29 fps), rc 0
    YUYV      v4l2src ! video/x-raw,YUY2,640x480,30/1 ! videoconvert !
              BGRA ! fakesink: 300 buffers in 10.21 s (~29 fps), rc 0
    frame     v4l2src num-buffers=1 ! image/jpeg ! filesink: a real
              picture (the ceiling light), 16 kB
    screen    ... jpegdec ! videoconvert ! waylandsink: agl-compositor made
              the camera window the active app. It covered the whole
              800x480 screen, the dashboard's status bar included, with the
              640x480 picture centred and black bars left and right. When
              the pipeline ended, the dashboard came back by itself

Verdict: works — the image can capture, decode and show a UVC camera with
GStreamer alone. Seen in screenshots, not timed: no latency or CPU figure
yet (the CPU sample failed to catch the pipeline). As a plain xdg-shell app,
the camera window hides every dashboard alert while it is up, so this is not
yet an acceptable way to show it: the ADR-0009 spike still has to choose
between an `agl-shell` surface with alerts drawn on it and a Flutter texture
fed through `appsink`.

## 2026-11-09 — Camera rendering spike (ADR-0009): a camera window in an activation area [BENCH]

Hardware: as before: Pi 5, the 7" DSI touchscreen, the Logitech C250 webcam
Image: AGL 22.0.1, `agl-f250` from meta-f250 @ 6114c52; dashboard and
gateway running, simulated data
Setup (bench only, restored afterwards): a `[window_activation_area]` table
(x 0, y 96, width 800, height 320) appended to the dashboard bundle's
`config.toml`, then `systemctl restart agl-compositor` (never the dashboard
alone: bench-log 2026-11-06). For the alert check, `/etc/default/f250` set
to `SCENARIO=ficm_sag START=300`. Pipelines run as `agl-driver` as in the
entry before. Both files were put back and the compositor and gateway
restarted; `config.toml` has no activation area again.

What the image offers (read on the Pi and in the pinned sources:
ivi-homescreen `dd6d9224`, ivi-homescreen-plugins `2163242e`, agl-compositor
`05cf370a`):

    renderer   flutter-auto draws with Vulkan (log: VK_KHR_wayland_surface,
               V3D device 55701c33): meta-agl-flutter's
               flutter-auto_aglflutter.inc swaps the EGL backend for Vulkan
               on raspberrypi5 when the distro has vulkan
    textures   its external textures are GL only ("kFlutterDesktopGpuSurface
               TypeGlTexture2D is only supported at this time"; pixel buffers
               "not implemented")
    plugins    compiled in: audioplayers_linux, go_router, nav_render_view,
               desktop_window_linux, secure_storage (+ url_launcher,
               rive_text per the recipe). Not video_player_linux, camera,
               comp_surf. The camera plugin is marked WIP upstream
    area       the background client's config.toml can set
               [window_activation_area]; flutter-auto sends it with
               agl_shell_set_activate_region, and app windows are placed
               inside it
    grpc       agl-shell-grpc-server listens on 127.0.0.1:14005:
               Activate/DeactivateApp, SetAppFloat/Position/Scale and more

Result:

    placement  a plain waylandsink window opened inside the area: picture
               letterboxed to 427x320 at (187, 96); the status bar (0-44)
               and the nav bar (416-480) stayed visible and live
    alert      with FICM main at ~44 V, the critical "FICM low" banner
               (44-96) showed above the live picture (screenshot)
    startup    first frame handed to the compositor 0.62 s after gst_init
               (GST_DEBUG waylandsink "render buffer buffer: 0"); camera
               open included, window creation included
    CPU        10 s samples, /proc/<pid>/stat: gst-launch (v4l2src ! jpegdec
               ! videoconvert ! waylandsink) 5.0 % of one core,
               agl-compositor 1.2 % (0.4 % without the camera),
               flutter-auto 3.0 % (5.0 % without); the whole Pi ~4 % busy
    latency    not measured: the image has no GStreamer latency tracer, and
               glass-to-glass needs a second camera (owner)
    after      the dashboard came back by itself when the pipeline ended

Verdict: option B (a separate camera process whose window the compositor
confines to an area below the alert banner) works on this image without
rebuilding anything, and keeps the status bar and critical alerts visible.
Not shown: glass-to-glass latency, GPU load, three cameras, hiding and
showing the window without restarting the pipeline (needs a gRPC client), or
what happens to touches on the camera window.

## 2026-11-09 — Camera rendering spike: glass-to-glass latency of option B [BENCH]

Hardware: as before; the webcam aimed at the Mac's monitor, in a dim room
Image: AGL 22.0.1, `agl-f250` @ 6114c52, the test activation area in the
dashboard's `config.toml` as in the entry before
Setup: `tools/dev/latency-clock.html` full-screen on the Mac (a millisecond
clock redrawn every display frame, 60 Hz). The webcam filmed it; the Pi
showed the camera with `v4l2src ! image/jpeg,640x480,30/1 ! jpegdec !
videoconvert ! waylandsink` in the activation area. The owner photographed
the Mac and the Pi together with a phone, five times. The Pi reset once
while being moved (power lost: the previous boot's journal ends with no
shutdown); everything came back by itself and the camera was restarted.

Result (latency = the Mac's clock minus the clock in the camera picture):

    photo 1   Mac 153.976-153.996 (two clock frames in one exposure),
              Pi 153.89x                              ->  80-105 ms
    photo 2   Mac 156.426-156.44x, Pi 156.3?? (last two digits smeared)
                                                      ->  27-145 ms
    photo 3   Mac 158.726, Pi 158.6?? (smeared)       ->  27-126 ms
    photo 4   Mac 349.679-349.699, Pi tenths caught changing 5 -> 6
              (~349.60)                               ->  70-110 ms
    photo 5   Mac 353.035-353.055, Pi 352.9?? (hundredths ~5-8)
                                                      ->  60-100 ms
                                                          (bound 45-155)

    why smeared  the webcam's auto exposure had picked 40.6 ms
              (exposure_time_absolute 406) with exposure_dynamic_framerate
              on: one frame spans 2-3 clock updates, and the frame rate may
              drop below 30 fps in the dim room. Set to manual 8 ms, gain
              255, dynamic framerate off: the digits came out sharp in a
              screenshot, but the owner saw the picture turn "very choppy",
              cause not looked into. No photos were taken that way. The
              webcam was set back to aperture-priority auto exposure.

Verdict: about 90 ms glass to glass: the two readable photos give 80-105 ms
and 70-110 ms, and all five are under about 155 ms. Possibly a little more: the phone's rolling shutter
reads the Pi (lower in the frame) slightly after the Mac, which makes these
numbers low by up to its readout time. The webcam's long exposure in dim
light smears the digits; more light on the clock would sharpen them. This
is a 30 fps webcam through MJPEG; a truck camera or a capture device will
differ and needs its own measurement.

## 2026-11-10 — camera-manager as a service, two webcams, and recording numbers [BENCH]

Hardware: Pi 5 on the bench, the 7" DSI touchscreen, two USB webcams on the
same RP1 controller (`xhci-hcd.1`, its USB 2 bus): the Logitech C250
(`046d:0804`, port 2) and a Logitech C920 HD Pro (`046d:08e5`, port 1). The
USB CAN adapter is on the other controller
Image: AGL 22.0.1, `agl-f250` @ 6114c52, with `make deploy` of `acbce44`,
then again with the shutdown fix (`fix(camera-manager)` below)
Setup: `/etc/default/f250` gained `CAMERA_FRONT` (C920) and `CAMERA_REAR`
(C250) by USB port (`/dev/v4l/by-path/platform-xhci-hcd.1-usb-0:1:1.0-video-index0`
and `...usb-0:2:1.0...`); the file before that is kept as
`/etc/default/f250.before-cameras`. Moves sent with `camera-ctl`; the
switch isn't wired. Screenshots with `agl-screenshooter`. Measurements with
`gst-launch-1.0` by hand while camera-manager had no camera up. The room
scene (a desk, a ring light) is not a road: MJPEG sizes depend on the scene

Result, camera-manager (agl.md check 14):

    service    f250-camera-manager active; /run/f250-camera/camera.sock is
               agl-driver:f250 srwxrwx---; power-manager logs "camera-switch
               moves go to camera-manager at unix:/run/f250-camera/camera.sock"
    registry   GStreamer wrote /var/cache/f250-camera/gstreamer-1.0/
               registry.aarch64.bin from inside the sandbox
    frames     `gst-launch-1.0 -v ... identity name=f250_frames silent=false`
               on GStreamer 1.28.5 prints exactly one
               "f250_frames: last-message = chain" line per buffer (60 of
               60): ADR-0026 decision 3 holds
    rear       `camera-ctl move back`: live, first frame after 702 ms; the
               C250's picture letterboxed in y 96-416 under the dashboard's
               camera mode (status chip REAR CAMERA, the strip, the
               Front/Left/Rear/Right/Close bar). Screenshot
    front      `move forward`: the C920, live after 775 ms. `move press`:
               no camera, no gst-launch left, the dashboard back on Home
    killed     `pkill -9 -x gst-launch-1.0` while live: the window went at
               once; the dashboard showed "Rear camera unavailable — the
               pipeline ended. Use the mirrors." with the chip red; live
               again 1.3 s later (backoff 1 s, then 284 ms to the first
               frame)
    alert      gateway on `ficm_sag` @ 300 s: the critical "FICM low" banner
               took the 44-96 strip over the live picture; the camera area
               didn't move; the chip still said REAR CAMERA. Scenario put
               back to drive_cycle
    MDWE       with a drop-in MemoryDenyWriteExecute=yes: live in 275 ms,
               gst-launch 5.2 % of one core with and without it, no
               GStreamer warnings (640x480 MJPEG display pipeline only)
    stop       BUG: `systemctl restart` with a camera live hung 90 s and
               ended in SIGKILL ("State 'stop-sigterm' timed out"). systemd's
               SIGTERM also hit gst-launch; camera-manager took that for a
               failure and restarted it, and the gRPC server waited forever
               on the dashboard's WatchView stream. Fixed (a Shutdown
               command, KillMode=mixed, TimeoutStopSec=10): the same restart
               with a camera live now takes 0.08 s

Result, recording numbers (ADR-0027 "To measure", items 1 and 3). Steady
state is after the first 150 frames: the C920's MJPEG frames grow from
about 100 kB to about 400 kB over its first 5 s, so short runs read low:

    camera, MJPEG mode     fps    kB/frame   Mbit/s   GB/hour
    C920 1920x1080         29.9   391        93.7     42.1
    C920 1280x720          29.9   356        85.2     38.3
    C920 640x480           29.9   144        34.5     15.5
    C250 640x480           30.0    27         6.4      2.9

    both at once   C920 1080p + C250 480p on the same USB 2 bus: both at
                   29.9-30.0 fps, 91.8 + 6.2 Mbit/s, no errors in dmesg
    H.264          neither camera offers it (`v4l2-ctl --list-formats-ext`:
                   YUYV and MJPG only; the 08e5 C920 has no H.264)

    CPU (% of one core, 10 s)                       
    record MJPEG as it comes (filesink /dev/null)   0.1 (C920 1080p and C250)
    decode for display, C920 1080p                  41.8
    decode for display, C920 720p                   31.7
    decode + scale to the 427x320 window, 1080p     45.5
    record + decode through a tee, 1080p            40.9

    touch      the owner tapped the screen (after the shutdown fix): Cameras
               tab Rear, then the camera bar's Front, Rear, Front, Right
               and Close. Every tap reached camera-manager as "(from
               dashboard)"; Right gave "no right camera configured"; Close
               (press) closed it. A switch between cameras took about 1 s
               from the tap: ~0.2 s to stop the old pipeline, 0.65-0.95 s
               to the new camera's first frame

Not measured: x264 encoding (no `x264enc` on the image), Matroska segments
and the power-pull test (no `matroska` or `multifile` plugins on the image).

Verdict: camera-manager works as a service on the Pi with two cameras,
including the no-frozen-frame rule and alerts over a live camera, and the
frame count is verified. Its stop hung; that is fixed and measured. For
recording, MJPEG from a C920-class camera is two to three times ADR-0027's
estimate (94 Mbit/s, 42 GB/hour at 1080p): recording it as-is costs no CPU
but a 250 GB budget would hold about 3 hours of front and rear. Showing a
1080p camera costs about 42 % of one core to decode, so a camera's display
stream should be small.

## 2026-11-10 — A bigger camera picture: buttons on the left, alerts in the status bar [BENCH]

Hardware and image: as in the entry before (two webcams, `agl-f250` @
6114c52 with `make deploy`)
Setup: the owner asked for a bigger picture: the camera buttons as a column
on the left, no camera strip. Camera mode now: the status bar (or an
active alert in its place) at y 0–44; Front/Left/Rear/Right/Close in x
0–220; the camera window right of them. Each activation area below was set
in the bundle's `config.toml` and the compositor restarted (the dashboard
comes back with it); the rear camera was then shown and screenshotted

Result:

    x/y/width/height      bottom edge   window
    220/44/580/436        480           ignored: the camera full-screen over
                                        the status bar and the buttons
    0/44/800/436          480           ignored, the same
    220/96/580/320        416           honoured: right of the buttons
    220/44/580/435        479           honoured: the picture fills 580x435
    220/44/580/420        464           honoured

    final     220/44/580/435 in agl/flutter/config.toml, deployed: the rear
              webcam fills the right side; the buttons and status bar stay
              uncovered; with the gateway on ficm_sag the critical
              "FICM low" alert, with its SIM mark, took the status bar
              above the live picture

Verdict: agl-compositor 0.0.24 ignores an activation area whose bottom edge
is the screen's (y + height = 480), though a right edge at the screen's
(x + width = 800) is fine; why is not looked into. One row short works.
A 4:3 picture is now 580x435 instead of 427x320 (1.85 times the area),
and alerts still show above a live camera.

## 2026-11-10 — Front and rear recording on the Pi (ADR-0027) [BENCH]

Hardware: as in the entries before: the Pi 5, the 7" DSI touchscreen, the
C920 (front, USB port 1) and the C250 (rear, port 2) on one RP1 USB 2 bus.
No data drive is fitted
Image: AGL 22.0.1, `agl-f250` @ 6114c52, with `make deploy` of `7554900`
plus the clock change below (camera-manager built with its `gstreamer`
feature)
Setup:
- The image has no `matroska` or `multifile` plugins. The build VM's
  `tmp/deploy/rpm/aarch64` has them from the same build (1.28.5-r0), and
  `rpm -i` installed `gstreamer1.0-plugins-good-matroska`,
  `gstreamer1.0-plugins-good-multifile`, and the two libraries matroska
  needs that the image lacked, `libgstriff-1.0-0` and `libgstpbutils-1.0-0`.
  These are the package names for meta-f250. They stay installed.
- A stand-in for the data drive: a 2 GiB tmpfs mounted at
  `/var/lib/f250/storage` (RAM, not the SD card), with `video/` made
  `agl-driver:f250 0750` as stage1-setup.sh does for a drive.
- Bench settings in `/etc/default/f250-bench`, added to the unit by a
  drop-in: `DATA_DRIVE=1`, `RECORD_CAMERAS=front,rear`,
  `RECORD_SEGMENT_S=10`, `RECORD_MAX_GB=1`, `RECORD_MIN_FREE_GB=0`,
  `RECORD_PROTECTED_MAX_GB=1`, `RECORD_CLIP_BEFORE_S=20`,
  `RECORD_CLIP_AFTER_S=10`, `RECORD_UNCLEAN_PROTECT_MIN=1`. Both cameras at
  the default caps (640×480 MJPEG, 30/1).
- Removed afterwards, with the tmpfs: the Pi is back to `DATA_DRIVE=0` and
  recording is off.
- Frames read back with `filesrc ! matroskademux ! identity silent=false !
  fakesink`. Screenshots with `agl-screenshooter` as agl-driver.
- The room was dim.

Result:

    plugins    `matroskamux` on 1.28.5 has max-cluster-duration (Integer64
               ns, default 65 535 000 000) and min-cluster-duration (default
               0.5 s); camera-manager sets the max to 1 s
    clock      timesyncd isn't running on this image (connman keeps the
               time), so /run/systemd/timesync/synchronized never appears;
               `timedatectl` says synchronized. camera-manager now asks
               timedatectl (from inside the unit's sandbox it works): "clock
               trusted", names carry the time (b00001-s000000-
               20261111T005842Z.mkv)
    start      both recording from the service and its sandbox: first frame
               771 ms (front), 1208 ms (rear) after the start
    segments   10 s each, on time. Front about 3-4 MB/s (29-43 MB per
               segment), rear about 0.35 MB/s. Read back: front 299 frames
               per segment (30 fps), rear 150 (15 fps: the C250 ran at 30
               on 2026-11-10 in a lit room; low-light exposure, not checked)
    CPU        camera-manager recording both, sync every second: 1.1 % of
               one core (30 s), RSS 21 MB, 19 threads. Plus the rear window:
               4.1 %. Plus the front window (C920 640×480 decode) instead:
               13.4 %
    window     `camera-ctl move back` while rear records: live after 37 ms
               (the display branch joins the running capture; gst-launch
               took ~700 ms). The same capture kept recording through show
               and close. Screenshot: REC FRONT REAR in the status bar (red,
               no SIM: real camera-manager), red dots on Front and Rear,
               Save clip, the rear picture in 220/44/580×435
    cut copy   copying the segment being written (what a power cut leaves
               after the last sync), 4 times: the copy plays to ~0.75 s
               before the moment it was copied (186 frames at 6.95 s, 219 at
               8.06 s); the other 2 copies landed on finished segments
    save clip  `camera-ctl save-clip`: "4 finished segments now, 4 more as
               they finish". protected/ got s12, s13 (the 20 s before), s14
               (being written), s15 (10 s after), front and rear, moved as
               each finished
    retention  past RECORD_MAX_GB=1: "deleted 1 segments (... size 1 ...)"
               at each new segment, oldest first; the saved clip untouched;
               unprotected video stays at ~1.02 GB (enforced as each segment
               starts, so up to one segment per camera over)
    clean stop `systemctl stop` while recording: 356 ms; "run 1 stopped
               cleanly"; .state/clean-stop = 1; the last segment finished
               (273 frames, read back without errors)
    unclean    `kill -9` camera-manager 80 s into run 2: systemd restarted
               it, "run 3", "run 2 stopped uncleanly: protected its last 14
               segments" (7 per camera: 1 minute of 10 s segments plus the
               cut one). The cut segment, killed 1 s in, plays 25 frames
               (front) and 8 (rear) without errors
    no drive   tmpfs unmounted, service restarted: both "not recording: no
               data drive mounted at /var/lib/f250/storage"; save-clip
               refused with that reason. Screenshot: the amber banner "Front
               camera not recording" (+1 more), NOT RECORDING: FRONT REAR in
               the status bar, the Home health line says it
    warnings   none from GStreamer in the whole session

Not measured: a real power cut (no drive is fitted, and a tmpfs loses
everything), a real drive's sync cost, H.264 cameras, and touch (the owner
wasn't at the screen; the buttons were exercised with camera-ctl). The unit's
cgroup reported a 1.1 GB memory peak: that is the tmpfs's pages, charged to
the writer, not camera-manager (RSS 21 MB).

Verdict: recording works on the Pi as ADR-0027 decides, in the service and
its sandbox. One capture per camera, the window joining and leaving it,
1-second clusters, retention, saved clips, and the clean and unclean
stops all behave as designed. Recording costs about 1 % of one core.
Showing a recorded camera is near-instant. Two changes came out of it:
the clock is now trusted from `timedatectl`, not timesyncd's file, and
the image needs four packages (named above).

## 2026-11-10 — Image f3bf43b: recording from the image itself [BENCH]

Hardware: as in the entry before (the Pi 5, the DSI screen, the C920 front
and C250 rear webcams; no data drive)
Image: `agl-f250-22.0.1-f3bf43b.wic` (development, sha256 `392b03d4…`),
built in the VM with camera-manager's `gstreamer` feature and the recording
packages, flashed by the owner
Setup: a fresh card. `CAMERA_FRONT` and `CAMERA_REAR` set again by USB port
in `/etc/default/f250` (`DATA_DRIVE=0`). For the recording check only: a
1 GiB tmpfs at `/var/lib/f250/storage` and a drop-in env file
(`DATA_DRIVE=1`, `RECORD_SEGMENT_S=10`, `RECORD_MAX_GB=1`,
`RECORD_MIN_FREE_GB=0`; the other RECORD_* the file's defaults), removed
afterwards

Result:

    boot       first boot: gateway, recorder, power-manager, camera-manager
               and dashboard active, no failed units. From the image:
               f250-services 0.1+git0+f3bf43be91,
               gstreamer1.0-plugins-good-matroska and -multifile,
               libgstriff-1.0-0, libgstpbutils-1.0-0 (1.28.5).
               /etc/default/f250 has RECORD_CAMERAS=front,rear and the
               RECORD_* recommendations
    defaults   camera-manager's default media is gstreamer; with
               DATA_DRIVE=0, `camera-ctl recording` says "off" and no
               advisory shows
    display    rear and front live through the in-process pipeline. The
               first start after the flash took 1.5 s and 1.7 s (GStreamer
               building its registry in /var/cache/f250-camera); after that
               rear 674-678 ms, front 851-875 ms, three times each, as with
               gst-launch (702/775 ms on 2026-11-10)
    recording  on the tmpfs: both cameras recording within the first 10 s
               segment; names with the time (clock trusted). The rear window
               shown while recording; Save clip: "4 finished segments now,
               14 more as they finish" (the defaults: 120 s before, 60 s
               after, at 10 s segments). Segments read back. `systemctl
               stop`: 365 ms, clean-stop marker 1
    warnings   none from GStreamer this boot

Verdict: the image records with nothing installed by hand, and its
camera-manager shows cameras as fast as the gst-launch path did. The Pi is
left with both webcams set, DATA_DRIVE=0, and recording off.

## 2026-11-10 — Card f3bf43b set up for the truck

The card flashed above goes in the truck (owner). A fresh card has the
image's defaults, so the last drive's settings were set again (the old file
kept as `/etc/default/f250.before-truck`):

    TRANSPORT=can   TRANSMIT=1   (ADR-0007 opt-in: read-only polling)
    ENABLE=eot,map,icp,ipr_duty,ficm_main,battery,fuel_level
    PINNED unset (physical: 7E0/7E1)   DATA_DRIVE=0   cameras as above

The registry on this image carries 118f684's pins (map, icp, ipr_duty,
ficm_main, fuel_level to 7E8), which the df61324 truck card never had.
`can0` stays down at boot (60-canbus-can.network, ADR-0015): on the bench
the gateway logs "Network is down" and retries every ~2 s, and the
dashboard shows the link down. In the truck, after the wiring checklist,
`YES=1 f250-can active` and a gateway restart. Wi-Fi was off and no
hotspot saved on the fresh card: `connmanctl enable wifi` done; the owner
joins the hotspot (agl.md "Wi-Fi: a phone hotspot").

## 2026-11-10 — CAN active after a clean listen, no laptop (ADR-0007 amendment) [BENCH]

The owner wants to drive without a laptop and chose, from three options,
"active after a clean listen" (ADR-0007 decision 1 amended). Installed on
the truck card (image f3bf43b) by copying this checkout's `agl/` and
running stage1-setup.sh: `f250-can-auto.service`, `/opt/f250/libexec/can-auto`,
and gateway-start's passive wait. `/etc/default/f250` gained
`CAN_AUTO_ACTIVE=1` and `CAN_AUTO_CAPTURE=1` (with TRANSPORT=can TRANSMIT=1
ENABLE=... from the entry before). Adapter plugged in; no bus on the bench

Result, after a reboot:

    first boot  BUG: "couldn't put can0 in listen-only" every 5 s. A system
                service has no HOME and f250-can's DATA_DIR defaults to
                ~/f250-data ("HOME: unbound variable"). Fixed: can-auto sets
                HOME and DATA_DIR (/var/lib/f250/captures); agl-test's
                stand-in now needs both
    second boot all services active; the gateway "CAN_AUTO_ACTIVE=1: can0
                isn't active yet, so PASSIVE_ONLY"; can0 LISTEN-ONLY,
                ERROR-ACTIVE, berr-counter tx 0 rx 0; can-auto "not clean: 0
                frames (need 1000) ... staying listen-only", every 30 s
    no bounce   it no longer re-runs `f250-can listen` while already
                listening: no can0 kernel messages over a window
    earlier     with the gateway (--transmit) running against the listen-only
                interface for a minute: TX 0 packets, error counters 0 (the
                adapter can't send in listen-only), so its polls can't spoil
                the check; the gateway now waits passive anyway

Not yet run: the switch to active, which needs the truck's bus. agl-test
covers it with stand-ins: a clean window goes active and restarts the
gateway; no frames, errors, error-passive or no adapter stay listen-only.
On the truck: Pi boot, then a 30 s listen, so polling starts about a
minute after the Pi has power; `journalctl -u f250-can-auto -b` says what
it did.

## 2026-11-10 — The drive with CAN_AUTO_ACTIVE: CAN went active, the gateway never polled [TRUCK]

Card f3bf43b with the entry above's settings, in the truck, no laptop. The
owner reported "it never connected to the can". Read afterwards from the
Pi's persistent journal: two boots in the truck, stamped 2026-10-27 15:02
(no RTC, no network for NTP); the second ran 23 min.

    can-auto   both boots: listen-only at 7.7 s, "clean: 21350 frames in
               30 s, ERROR-ACTIVE, no errors" at 37.7 s, can0 active, the
               gateway restarted, the capture started. As designed
    gateway    restarted at 37.7 s, then again "can0 isn't active yet, so
               PASSIVE_ONLY", and stayed passive for the whole drive: no
               polls (the capture's TX 0 packets)
    capture    23 min, 983 253 frames, no bus or controller errors, no gaps
               over 1 s; rx_dropped 21 509 (2.2 %: the host didn't keep up;
               not looked into). Copied off the card for analysis

Cause: gateway-start judged the mode with `ip link show`, which inside the
gateway unit's sandbox fails silently (rc 1, no output) while
`/sys/class/net/can0/operstate` reads `up`. Reproduced on the bench in the
unit itself. The older check that refuses TRANSMIT=1 on a listen-only
interface used `ip` the same way, so it never worked inside the unit either.
agl-test hadn't caught it: its checks ran the script outside any sandbox,
with a missing interface.

Fix: f250-can records the mode it sets (`/run/f250-can/can0.mode`:
listen-only, active, down), and gateway-start reads that and sysfs's
operstate, never `ip`. A replugged adapter comes up down, which overrides a
stale file. agl-test has 7 more checks (425). On the Pi: the real chain with
a 0-frame threshold (bench only, no bus) went listen-only → clean → active
→ gateway restarted with `--transmit` inside its sandbox, polling. Back to
boot state afterwards (can0 listen-only, gateway passive, can-auto
listening).

## 2026-11-10 — "Not polling the truck" on screen, and can-auto checks the gateway [BENCH]

`make deploy` of `8ce09d1` onto the truck card (f3bf43b): the gateway, the
dashboard and agl/ now come from the deploy, not the image. No bus.

    waiting    the gateway runs with --passive-reason; the banner reads
               "Not polling the truck: The CAN adapter is down, waiting to
               hear the truck's bus (CAN_AUTO_ACTIVE)", red, first, "+1 more"
               (Vehicle data lost); Home's health line says the same.
               Screenshot. Before this change the same state showed only
               "Vehicle data lost", with the reason hidden
    the chain  can-auto run by hand with a 0-frame threshold (bench only):
               listen-only, clean, active, "the gateway is polling
               (--transmit)" on the first try; the banner gone, the link
               down for want of answers (no truck)
    restored   can0 down, then f250-can-auto restarted: listen-only and
               listening, the gateway passive with its reason

On the truck: the banner should show for the first ~40 s after the Pi gets
power, then clear as polling starts. If it stays, `journalctl -u
f250-can-auto -b` has an error line.

## 2026-11-10 — can-auto's listen window: 30 s → 3 s (owner)

From the drive's boot journal: firmware ~4 s, Linux and every service up by
~9 s, then the 30 s listen window, polling from ~38 s. The window was an
arbitrary choice; the truck sends ~712 frames/s, so 1000 arrive in ~1.4 s.
Now 3 s by default (`CAN_AUTO_LISTEN_S`, ~2100 frames), the same checks
(≥ 1000 frames, ERROR-ACTIVE, both error counters 0). Set on the truck card
(`CAN_AUTO_LISTEN_S=3` in /etc/default/f250, the new can-auto copied over);
on the bench it listens in 3 s windows and stays listen-only with no bus.
Expected on the truck: polling ~12 s after the Pi gets power, so the "Not
polling the truck" banner for about that long. Not yet driven.

## 2026-11-10 — "Not polling the truck" waits 10 s (owner) [BENCH]

`make deploy` of `3882e6f`. With no bus (the gateway passive from the start),
dashboard restarted: screenshot at 6 s, only the existing "Vehicle data
lost"; at 18 s, "Not polling the truck" first with its reason, "+1 more".
On the truck, polling should start ~12 s after power, so a normal start
never shows it. Not yet driven.

## 2026-11-11 — The vector map on the Pi 5 (ADR-0032) [BENCH]

Hardware: Pi 5 with the 7" DSI panel, on the bench, no CAN bus, no GPS fix,
no data drive (the 7 GB card only)
Image: AGL 22.0.1 card (the truck card); only the dashboard replaced, with
`make deploy-build` of `adad6be` (libapp.so and flutter_assets copied by
hand; the old ones kept in `/root/dashboard-backup-20261111` on the Pi).
Gateway, CAN and the other services untouched
Map: 178 MB vector extract of the lower-48 build (Protomaps 20261111),
-114,40.4,-111,45 to zoom 15, opening on downtown Salt Lake City at zoom 14,
at `/var/lib/f250/storage/maps/map.pmtiles` on the card
Method: `agl-screenshooter` as `agl-driver` every ~0.4 s (unchanged frames
dropped) and `top -b -d 1`, while the owner opened Nav, waited, then zoomed
and dragged for about a minute. "Undrawn" is the share of the map area still
the page background (238,240,243); grey beyond the extract's edge is not
counted

Result:

    Nav opened   63% undrawn at the first frame, 19% at +0.8 s, filled by
                 +1.7 s (±0.4 s, the sampling interval)
    gestures     undrawn patches three times (up to 39%), each filled within
                 about a second; otherwise the map kept up
    CPU          dashboard (flutter-auto) up to ~300% (three of four cores)
                 while zooming and dragging, back to 3-5% within a second or
                 two of the finger lifting; 3-5% on Home and on an idle map
    log          `Unhandled Exception: Cancelled` 7 times in two sessions:
                 vector_map_tiles' CancellationException for tiles dropped
                 mid-gesture. Nothing on screen; no crash
    seen         labels, road shields, parks and water by day; attribution
                 "© OpenStreetMap contributors · Protomaps · data 2026-11-11"

Verdict: works, by day. Usable without a raster fallback; it costs most of
the CPU while the map moves. Not shown: the night style, the map following
a moving fix (no GPS on the bench), and a full-size map from the NVMe (not
fitted; reads are by offset, so size shouldn't matter, but unmeasured).
Also seen: the Nav tab says "Navigation service unavailable" (no navigation
socket on this card); not part of this test.

## 2026-11-11 — Map update by USB stick (ADR-0033, bench check 17 without the NVMe) [BENCH]

Hardware: the Pi and card of the entry above; a Kingston DataTraveler 3.0
32 GB stick, erased as exFAT (MBR) on the Mac. No data drive
Setup: `f250-map-import@.service`, `80-f250-map-stick.rules` and
`map-import` copied into place by hand, `daemon-reload`, `udevadm control
--reload`. Bench only: a drop-in in `/run` (gone at reboot) set
`F250_MAP_REQUIRE_MOUNT=0`, so the import wrote to `/var/lib/f250/storage`
on the card. The dashboard was rebuilt after the fixes below. Stick written
with `make map-stick` (the 71 MB eastern Idaho extract; later a 940 MB Idaho
and Utah one, 75 s to write on the Mac)

Result (journal, `/run/f250-maps/status.json` every 0.2 s, screenshots):

    udev       plugging the stick in started f250-map-import@sda1 within 1 s;
               exFAT mounted read-only in the unit (exfat module loaded)
    71 MB      copying at +0 s, cp done within 1 s (into the page cache), sync
               to the card ~6 s, checksum 0.6 s, "updated" at +7.4 s. The
               dashboard reopened the map: its open file is the new one, the
               old one freed. The view stays where it was
    940 MB     ~94 MB/s from the stick (10% a second) until pulled
    pulled     stick pulled at 29%: cp "Input/output error", the unit stopped
               (BindsTo), ExecStopPost wrote failed "The stick was removed
               before the map was copied. The old map is kept."; no .part, no
               lock, the old map and its checksum kept; MAP UPDATE FAILED
    night      the dark style drew on the Pi (the screen was in night mode)

    found and fixed (same day, the second run passed):
    - progress stayed at "0%" for the whole 71 MB import: cp finished at once
      and the time went to sync. Now 100% during sync, still "leave the stick in"
    - the installed map was mode 0755 (cp kept the exFAT modes); now 0644
    - a stick left in would copy the whole map again at every start. The
      installed map's SHA-256 is now kept beside it; the same stick again:
      "current", MAP UP TO DATE, "This map is already installed", nothing copied

Verdict: works onto the card. Not shown: onto the NVMe (not fitted; the real
mount check), a stick left in across a reboot, a full 19 GB copy's time, and
a FAT stick.

Follow-up, same evening: the dashboard now treats vector_map_tiles'
dropped-tile `CancellationException` as handled (`ignoreDroppedTiles`,
ADR-0032). Rebuilt and installed; a minute of zooming and dragging (27 s of
dashboard CPU) logged no "Unhandled Exception: Cancelled" (3-4 a minute
before).

## 2026-11-11 — Routing with Valhalla on the Pi 5 (ADR-0035, bench check 18 without a stick) [BENCH]

Hardware: the Pi 5 (8 GB) and card of the entries above. No data drive, no
GPS receiver, no USB stick in this test
Image: the meta-f250 `agl-f250` card from f3bf43b, updated in place:
`make deploy` of 736789c plus the working tree's dashboard and map-import
fixes (committed after this entry), and `valhalla-3.9.1-r0` and
`libprotobuf-lite33.6.0-6.33.6-r0` installed with `rpm -i` from the
`make agl-build` tree (the same packages the images now carry). The new
images built (both have `valhalla 3.9.1` in their manifests) but weren't
flashed
Setup: bench only, `NAV_SIMULATE=1` appended to `/etc/default/f250` (no
receiver; the screen says SIMULATED). Routing data: Kansas, the 312 MB
extract `make route-region` built on the Mac on 2026-11-11

Result:

    import     the stick's folder (written by map-stick.py --routing) copied
               to the Pi's /tmp and imported with `map-import dir`
               (F250_MAP_REQUIRE_MOUNT=0: no data drive): "Routing data
               updated", valhalla_tiles.tar 0644 on the card in 19.4 s
               (tmpfs to the card, mostly sync), its checksum kept. Again:
               "current", nothing copied. Not through udev or a real stick
    sandbox    valhalla_service run with every sandbox line of
               f250-navigation.service as systemd-run properties (User=f250,
               MemoryDenyWriteExecute, SystemCallFilter=@system-service
               ~@privileged @resources, ProtectSystem=strict, PrivateDevices,
               PrivateUsers, ...): routes, exit 0, nothing denied
    per request (systemd's runtime, CPU and cgroup memory peak; the peak
               counts page cache the request read)

               route                      km      cold (cache dropped)      warm (x3)
               Smith Center–Lebanon       23.4    0.36 s, 0.14 s CPU, 44 MB  0.13–0.15 s, 0.12 s CPU, 28 MB
               Wichita–Topeka            233.1    0.92 s, 0.25 s CPU, 84 MB  0.20 s, 0.18 s CPU, 36–37 MB
               Kansas City–Goodland      653.1    0.80 s, 0.19 s CPU, 79 MB  0.16 s, 0.15 s CPU, 32–33 MB

    same answer the three routes' legs (maneuvers, shape, times) are identical
               to ghcr.io/valhalla/valhalla:3.9.1 on the Mac with the same file
    navigation f250-navigation.service ran valhalla_service itself, in its
               sandbox: `navigation --example route` over the forwarded socket
               got a 0.5 km route 0.1 s after asking, guidance to "Arrived"
               as the simulated receiver drove it
    screen     agl-screenshooter, touches through a bench-only virtual
               touchscreen (/dev/uinput): Nav, long-press, "39.8155, -98.4817",
               Route here: the blue line, "Turn left onto CC Road", "3.7 mi ·
               10 min left", "Not checked for heavy vehicles or trailers".
               No map under it: the card's map is Idaho's

    found and fixed (same session):
    - the map-stick notice (a two-line card) covered the route banner's
      "Not checked for heavy vehicles or trailers". While routing it is now
      one small line above End route; a widget test checks the warning stays
      above it. Redeployed and seen on the Pi: "150 ft, Turn left", the
      warning, and the stick's line below it
    - writing ADR-0033's amendment: a map swapped in followed by bad routing
      data reported "failed" and the dashboard wouldn't have reopened the new
      map. The status now lists what changed and says "The map was updated";
      the dashboard reopens on it. [SIM] only (agl-test and app tests)
    - an older bug (ADR-0033's): after a dashboard restart, an import that
      finished before it ("current", 5 min earlier) showed as MAP UP TO DATE
      from the second status read on. Its id is now remembered and skipped;
      redeployed and restarted on the Pi: no chip

Verdict: works. Valhalla 3.9.1, built by meta-f250, routes on the Pi 5
under navigation's sandbox, fast and small for a one-state extract. Not
shown: a multi-state extract (time, memory, the 30 s limit), the import
through udev from a real stick and onto the NVMe, a flashed image of this
commit, rerouting with a real receiver.

## 2026-11-11 — Back in the status bar, link status centred (ADR-0034 amendment) [BENCH]

`SKIP_BUILD=1 make deploy PI=root@raspberrypi5.local` of the working tree
(committed next). The bench Pi now runs on simulated data at the owner's
request (`TRANSPORT=sim`, `TRANSMIT=0`, `CAN_AUTO_ACTIVE=0`; the truck's file is
kept as `/etc/default/f250.truck`, to be put back before a drive), so the
status bar reads "SIMULATED · Link up" and "Not polling the truck" doesn't show.

Screenshots (agl-screenshooter) and taps (a uinput touchscreen):
- Home: the 60 px status bar with the scenario name at the left, the link
  status centred, the clock at the right; the six buttons below it.
- Settings: Back at the very top left, level with the clock; the section
  row starts right under the bar. No header row.
- A tap on Back: Home. Nothing in the dashboard's journal about an overflow.

Not seen: Back and Home together (no screen opens another yet; widget tests
only), camera mode's 44 px bar with this build.

## 2026-11-11 — The NVMe data drive (agl.md check 11 and the data drive) [BENCH]

The owner fitted the NVMe HAT and a 500 GB drive to the bench Pi 5 (our
meta-f250 image on the card, `/etc/version` 20261027150232). The HAT's make
isn't recorded yet. The DAC8x isn't fitted, so stacking (H4) is still open.

    first boot     drive found with `#dtparam=pciex1` still commented:
                   0001:01:00.0 "Patriot P300 NVMe SSD (DRAM-less)",
                   nvme0n1 476.9G, model HYV512X3(HXY). No
                   /proc/device-tree/hat, so not a HAT+ EEPROM turning PCIe on
                   (why it came up isn't known)
    pciex1         `dtparam=pciex1` on, `make deploy`, reboot: still found;
                   current_link_speed 5.0 GT/s, width 1 (Gen 2 ×1). dmesg:
                   "missing or invalid SUBNQN field" (harmless), 32 MiB host
                   memory buffer
    on the drive   an OpenWrt 25.12.2 install (3.3 GB used; looked at
                   read-only). The owner chose to erase it
    format         `f250-storage format /dev/nvme0n1` stopped before writing:
                   our image's fdisk is BusyBox's ("invalid option -- 'w'").
                   Fixed to use util-linux sfdisk (already in f250-system's
                   RDEPENDS): tried first on a 64 MB loop file with an old
                   ext4 on it (wiped; one GPT partition, type Linux, label
                   f250-data), then on the NVMe: nvme0n1p1 476.9G ext4
                   f250-data
    health         nothing: no smartctl in our image. smartmontools added to
                   f250-system's RDEPENDS; not in a built image yet
    data drive     the map (71 MB) and routing data (312 MB) already under
                   /var/lib/f250/storage on the card, which the mount would
                   hide, copied onto the drive first, both checksums matched;
                   then the hidden card copies removed. DATA_DRIVE=1 (in the
                   bench settings and the saved truck settings),
                   stage1-setup.sh: fstab entry, mounted; --check: all passed
    services       recorder on /var/lib/f250/storage/telemetry.sqlite (a new
                   database; the card's old one stays on the card), front
                   camera recording segments into storage/video, navigation
                   routing from the drive's tiles: a 5.6 km route in 0.3 s
    reboot         mounted at boot (rw,noatime), every f250 service active,
                   no failed units, front recording again within 16 s

    not recording  rear: its CAMERA_REAR path (xhci-hcd.1 usb-0:2) has no
                   device; the second camera now shows on xhci-hcd.0 usb-0:1.
                   Left for the owner

Verdict: works. Not shown: drive temperature in the truck, a power loss
while recording, a map stick imported onto the NVMe through udev, a USB SSD.

## 2026-11-11 — Clearing an advisory from the banner (ADR-0036); the rear camera's port [BENCH]

The rear camera (HD Pro Webcam C920) came up on another USB port after the
HAT was fitted: `CAMERA_REAR` now names
`platform-xhci-hcd.0-usb-0:1:1.0-video-index0` in `/etc/default/f250` and the
saved truck file, and front and rear recorded onto the NVMe. The owner then
saved Settings → Cameras on the dashboard (05:01:20), with the same ports and
`record=` empty. Recording is off since then, and that file replaces
`/etc/default/f250`'s cameras. The owner: leave recording off.

Clear, after `make deploy` of the working tree (committed next): the owner's
camera settings file was copied aside, and for a minute the rear camera was
pointed at the empty port with recording on. The banner showed "Rear camera
not recording" with Clear at its right; a tap on Clear (uinput): the banner
gone, the status bar's "NOT RECORDING: R…" still there, and still no banner
20 s later through camera-manager's 10 s retries. The owner's file was
restored byte for byte (`diff`) and camera-manager restarted.

## 2026-11-12 — Main (2455712) on the bench Pi: bench checks 18–22 without a stick or a phone [BENCH]

Hardware: the Pi 5 (8 GB), its card and the NVMe of the entries above. No
DAC8x, no phone, no USB stick, no GPS receiver (`NAV_SIMULATE=1`; the bench
runs on simulated CAN, `TRANSPORT=sim`). Tested from the Mac over SSH, the
screen through agl-screenshooter and a uinput touchscreen.

Image: the meta-f250 card from f3bf43b, updated in place:
- `make deploy` of 2455712 (then of the fixes below);
- the 122 packages the new `agl-f250` image (2455712, built in the VM in
  3 min from sstate) has and the card didn't, installed with `rpm -i` from
  the VM's feed: PipeWire 1.6.8, WirePlumber 0.5.14 and AGL's configs,
  pipewire-tools, flite 1.06 and its voice, gpsd 3.27.5, smartmontools.
  `rpm -i --test` first: no missing dependencies. gpsd's `%post` failed
  (it restarts `gpsdctl@.service` without an instance: harmless on a
  running card, not run on a flashed image). The card now has the image's
  2,602 packages. The image itself wasn't flashed.

The data: the lower-48 map (18.8 GB), routing data (20.9 GB) and search data
went over Ethernet (~83 MB/s; 264, 297 and 59 s) into a stick-shaped folder
on the NVMe, then `map-import dir` (not udev, no stick):

    import     all three in 369 s, checksums matched; "Map, routing data and
               search data updated"; MAP n% and MAP UPDATED on the status bar,
               the line on the Nav screen. Again with only new search data:
               map and routing "already installed: nothing copied", search
               in 40 s
    map        the lower 48 draws on the Pi (Kansas: US 281, Salem)
    routing    from the simulated position in Kansas, page cache dropped
               first: Denver 582 km 0.6 s, Chicago 1,102 km 0.8 s, Seattle
               2,641 km 1.0 s, Miami 2,773 km 1.6 s, Bangor ME 3,045 km 1.9 s;
               warm the same. navigation's cgroup peak 451 MB (with page cache)
    search     0.06–0.35 s per search over the forwarded socket ("1600
               pennsylvania ave washington" → the Oval Office, DC, 0.35 s);
               results name their state (Mankato KS and Mankato MN apart);
               Search → Route here routes

    found and fixed:
    - the lower-48 search index (built 07:48) predated `place.state`
      (07:53), and both said schema version 1: every search on the Pi failed
      with "no such column: p.state". SCHEMA_VERSION is now 2; the old file is
      refused with "search data version 1; this navigation reads version 2
      (rebuild it with make search-region)", seen on the Pi. The lower 48
      rebuilt with states: 5.2 GB, 527 s, 45,183,980 of 45.2 M rows with a
      state. Still open: the import checks the application id, not the
      version, so an old index is swapped in and then refused; and with the
      keyboard up the panel shows only the message's first line (the path)
    - `navigation --example route` failed half the time with "no route N:
      replaced or cleared": the guidance's first message names the route the
      new destination replaces. The example now skips it (a tool fix only)

Audio (check 21 without a phone or DAC): `pipewire`, `wireplumber@audio`,
`@bluetooth`, `@policy` active; `audio.sock` `f250 f250 srwxrwx---`;
`systemd-analyze security`: audio-manager 0.6, navigation 0.9, usb-export 1.5.
Media → **Pair a phone**: `Discoverable: yes`, `Pairable: yes`, 120 s, "F-250",
the countdown on screen; **Stop pairing**: both `no`. No sound card has a sink
(no HDMI connected, the USB cards are the webcams' microphones), so a null
sink with the DAC's 8 positions stood in for the DAC8x (`pw-cli create-node`,
then a bench-only `pipewire.conf.d` file to have it at boot; removed after),
recorded with `pw-record --target bench.dac` and measured with a Goertzel
filter:

    crossover  two tones (40 + 440 Hz) at the "DAC": FL FR RL RR pass 440 Hz,
               40 Hz −24.6 dB; FC and LFE (the sub's two legs) pass 40 Hz
               (−0.5 dB), 440 Hz −59 dB; SL SR silent. As designed (80 Hz LR4)
    DSP cost   f250.speakers 12 µs per 2048-frame quantum (pw-top)
    voice      flite makes a prompt in 0.13–0.15 s; navigation → audio-manager
               → speak-prompt → pw-play works in both sandboxes. A 440 Hz
               Multimedia "music" stream drops ≥ 13 dB (mostly ~40 dB) within
               0.2 s of navigation's request and comes back as the 2.85 s
               phrase ends: AGL's Speech-High cork. The 1 s hold is for the
               phone's AVRCP pause: not testable without a phone
    fader      Settings → Speakers → Front: live, "Front 1 (Rear −2 dB)"

    PROBLEM (fixed in the next entry): the speakers' filter is bypassed when it restarts
    while WirePlumber's policy instance has the chain linked. At boot it
    comes up right (Multimedia → eq-sink → f250.speakers → DAC). After
    `systemctl restart f250-audio-manager`, or a **crossover change on
    Settings → Speakers** (which restarts the filter), `eq-output-stream`
    is linked straight to the DAC. Measured with the 40 + 440 Hz tones
    playing through the restart: from then on FL gets both tones at full
    level (no high-pass: 40 Hz on the doors), RL, FC and LFE nothing, for
    as long as the stream plays (12 s here). The doors' high-pass is off,
    which ADR-0039 says never happens. A new stream starting relinks it
    through the filter (a tone started after the restart measured right),
    and so do a reboot and `systemctl restart wireplumber@policy` (4 of 4).
    Deleting the direct links doesn't make WirePlumber relink: the
    equalizer goes silent. Harmless today (no DAC, no amps), but it must
    be fixed before the amps are connected. Also: "spa.cpu: Can't read
    cpuinfo" from the filter and pw-play (ProcSubset=pid); cosmetic at that
    DSP cost

Saved places and voice (check 22): "saved places in
/var/lib/f250/storage/navigation/places.json (the data drive)"; a route from
the Mac became a recent; while routing, ☆ → name "shop" → **Favourite**: in
`places.json`. **Muted**: `voice.json` `{"muted": true}` on the drive, kept
through a reboot. `echo x > places.json`, restart: kept as `places.json.bad`,
"a new list started", the message on the panel. The test places and the mute
were removed afterwards.

    found and fixed: `/etc/default/f250` is kept across deploys, so the
    bench's file had no `NAV_AUDIO_MANAGER` and navigation logged "voice:
    the log only". navigation-start now uses audio-manager's socket when the
    line is missing (empty still means the journal only). The truck file
    `/etc/default/f250.truck` gets the same default

After a reboot with the bench files removed: all services active, no failed
units, `stage1-setup.sh --check` all passed. At boot navigation logs one
"voice: … transport error" (it starts 0.6 s before audio-manager) and then
connects.

Not shown: the import through udev from a real stick, recordings to a USB
stick (check 19: needs a stick), pairing and playing from a phone, the DAC8x
and the amps, rerouting with a real receiver, a flashed 2455712 image. Also
noticed: Settings → Display wraps "Brightness (night) 40 %" with the % alone
on the next line.

## 2026-11-12 — The speakers' filter kept in the chain: live crossover, relink after a start (ADR-0039 amended) [BENCH]

The open problem of the entry above, fixed and measured on the same Pi, the
same stand-in DAC (a null sink with the DAC's 8 positions, removed after)
and the same 40 + 440 Hz tones.

- Why it happened: WirePlumber's policy instance doesn't relink a chain
  when a smart filter reappears later; it does on any change to its
  `filters` metadata (`linking/rescan.lua`). Written by hand as `f250`
  (audio-manager's user and groups, `systemd-run`) while the tones played:
  relinked through the filter within the next half second.
- The builtin biquads' `Freq` changes live (`pw-cli set-param f250.speakers
  Props '{ params = [ "hp_fl1:Freq" 200.0 … ] }'`): doors' 40 Hz to −56 dB,
  the sub's 40 Hz −24 dB with its low-pass at 20 Hz, back to the exact 80 Hz
  readings, no gap.

So audio-manager now changes the crossover live like the fader, and writes
`f250.speakers.started` into the `filters` metadata after every start of
the filter-chain. `make deploy` of the working tree (committed next), then,
with the tones playing through it all (quarter-second windows at the DAC):

    crossover + ×4 on Settings → Speakers (80 → 120 Hz), then Defaults:
               live each time, the doors' 40 Hz 177 → 37 and back, the sub
               unchanged; no restart in the journal, never full range
    systemctl restart f250-audio-manager:
               full range on FL (no high-pass) for ~1.25 s, then through the
               filter again (before: until the next stream started)
    pkill the filter's pipewire (a crash):
               full range for ~2 s (1 s backoff, 1 s settle), then through the
               filter again

Verdict: fixed for the driver's controls. A crash or restart of the filter
still gives the doors full range for 1–2 s (ADR-0039 Consequences). Not
shown: the DAC8x itself, a phone's stream (A2DP) instead of pw-play.

## 2026-11-12 — Phones screen, the last phone reconnected by itself, speaker sliders (ADR-0039 amended) [BENCH]

`make deploy` of the working tree (committed next) on the same Pi. The
owner's phone was already paired and connected, with a track paused; how it
was paired isn't in the log reviewed here. Its name and address are left
out of this log.

    Media      the full width: the track, its controls, and Phones at the top
               right. The phone's name was cut short with room to spare (the
               name and the empty space split the row); fixed and seen whole
    Phones     the paired phone listed, "Connected", no Connect button for
               it; "A new phone" with Pair a phone beside it
    reconnect  audio-manager wrote /var/lib/f250-audio/last-phone when it saw
               the phone connected. `bluetoothctl disconnect` of the phone:
               "no phone connected: trying … every 20 s for 300 s", Connect
               sent 0.13 s later, the phone connected 1.7 s after that; the
               track and controls back on Media
    Speakers   fader, balance and sub level as sliders the full width,
               crossover −/+ 10 Hz, Defaults at the bottom with the note.
               A tap on the fader near Front (uinput): "Front 8 (Rear −16
               dB)", applied (`speakers.json`); on the balance: "Left 8";
               Defaults put both back. "Applied." used to replace the note
               that the limits are examples; now it sits above it

Not shown: Connect from the list (one paired phone only: it reconnected by
itself before a tap could), switching between two phones, giving up after
300 s with the phone away, a real drag of a slider (the touch tool only
taps), the speakers themselves (no DAC8x).

## 2026-11-12 — A second phone, and a search ending in a ZIP code (ADR-0038, ADR-0039 amended) [BENCH]

Two reports from the owner at the bench Pi. The phones' names and addresses
and the owner's address are left out of this log.

**A phone paired in the window wasn't listed.** The owner paired a second
phone (an iPhone) through Phones: "Paired with …" under Pair a phone, but the
list showed only the first phone, still in use. BlueZ had both connected
(`bluetoothctl info`: `Connected: yes` on both); audio-manager assumed one,
showed the first by name, and left connected phones out of the list. Fixed:
one phone at a time, the newest kept (the other disconnected), every paired
phone listed. `make deploy` restarted audio-manager with both still
connected; it kept the last phone (the iPhone, in `last-phone`) and logged
"… is the phone in use: disconnecting …, one phone at a time"; Phones then
showed the iPhone Connected and the first phone with Connect. Not tapped
(the iPhone was in use).

**An address search found nothing.** A rural address typed as
"<number> <street> trl, <ZIP>" found 0 results; openstreetmap.org's search
found it. Two causes:
- the ZIP code was a word every result had to match, and OSM streets carry
  none: fixed (ADR-0038 decision 4a), the index now places ZIP codes
  (30,468; schema version 3; the lower 48 rebuilt in 469 s, 5.2 GB, copied
  over Ethernet in 69 s, imported in 36 s);
- that house number isn't in OSM: the raw extract around the street has
  ~780 addresses and none on it, and no interpolation lines.
  openstreetmap.org's result (number, street, county, state, ZIP, no town)
  has the form of the US Census TIGER ranges Nominatim adds. Not fixed.

On the Pi after the import: the same query 8 results in 70 ms, ranked from
the ZIP code: the right street first, 6.1 km from the middle of its ZIP code,
marked "no such number". The ZIP code alone: its area (408 addresses).
"main st <ZIP>": that town's Main Street first.

## 2026-11-12 — Disconnect and Delete on Phones (ADR-0039 amended) [BENCH]

`make deploy` of the working tree (committed next). On the panel: the
connected phone's row has Disconnect and a delete icon, the other's Connect
and the icon, all 60 px. "Disconnect" was cut to "Disconn…" at 150 px; widened
(the pairing column narrowed to 270 px) and seen whole. Delete on the
not-connected phone asked again in its row ("Delete …? Pair it again to use
it.", Delete / Keep); the question first ran to "Dele…"; reflowed into two
lines and seen. Keep left both phones paired (`bluetoothctl devices Paired`:
2). Disconnect and Delete themselves weren't tapped on the owner's phones:
end-to-end tests with the simulated phone only ([SIM]); `Adapter1.RemoveDevice`
is UNVERIFIED on the Pi.

## 2026-11-12 — Disconnect reconnected at once; fixed [BENCH]

The owner: Disconnect disconnects, then the phone is connected again at once.
audio-manager's journal: "dashboard: disconnect …", then 1.6 s later "no phone
connected: trying … every 20 s", and "connecting … by itself": audio-manager
itself, twice. The mark that holds a disconnected phone back was cleared by
the next snapshot, in which BlueZ still reported the phone connected. Now it
is cleared only when the phone goes from not connected to connected. The
simulated phone now also stays connected for a moment after a disconnect,
which made the end-to-end test fail before the fix and pass after.

On the Pi after `make deploy` (committed next): Disconnect on the iPhone's
row, then `bluetoothctl devices Connected` once a second for 20 s: 0 every
time, and nothing more in audio-manager's journal. Connect brought it back.
The phone itself didn't reconnect either. Status texts shortened so they fit
beside the wider buttons: "Last used", "Not connected".

## 2026-11-13 — US Census address ranges on the Pi (ADR-0041) [BENCH]

The address-range branch merged into main (73a962e) and `make deploy`ed. The
lower-48 search index from that work (schema 4; 85% of the Census county
files: the Census server refused the rest, see ADR-0041; all 44 Idaho
counties are in) went over Ethernet into a stick-shaped folder (556 s, with
`make test` running on the Mac at the same time) and through `map-import
dir`: 6,962 MB in 60 s, checksum matched. `stage1-setup.sh --check`: all
passed; no failed units.

The owner's address, the query that found nothing on 2026-11-12 (house
number, street, ZIP code; left out of this log): first result now ESTIMATED,
the house number on that street, the right town and ZIP code, 5.9 km from
the middle of the ZIP code; the plain street second. 109 ms round trip from
the Mac. Without the ZIP code the results are ranked from the truck, the
simulated position in Kansas on the bench, so a same-named road in Nebraska
comes first there. Not checked: the estimate against the house's real
position, the Search panel's ESTIMATED label on the panel itself.

## 2026-11-13 — Cover art plumbing and heading up on the Pi (ADR-0042, ADR-0032) [BENCH]

e481bd7 `make deploy`ed to the AGL bench Pi (the 192.168.1.190 card didn't
answer). Stage 1 installed `f250-obexd.service`, `f250-obex.conf` and the
bluetoothd drop-in, and restarted bluetoothd: it runs
`/usr/libexec/bluetooth/bluetoothd --experimental`. audio-manager came back
on its own after the restart ("bluetoothd restarted; trying again in 5 s")
and starts with `--cover-art-file /run/f250-obex/cover-art`.

obexd failed: `--noplugin='*'` leaves obexd with no server, and it exits
"obex_server_init failed" (it needs one server and the Bluetooth transport;
obexd/src/server.c). Now `--plugin=bluetooth,opp`, with user f250 denied
`ProfileManager1.RegisterProfile` in `f250-obex.conf`: obexd is active as
uid 950 (`busctl --system status org.bluez.obex`), logs the refused
registration ("RequestProfile error: …AccessDenied"), and `bluetoothctl
show` lists no OBEX service UUID, so nothing new is offered to phones.
`/run/f250-obex` is f250, 0700. `make agl-test` covers both.

Not seen: a picture. No phone was connected (audio-manager kept trying the
Z Fold8: "InProgress: br-connection-busy"), so ObexPort, the BIP session
and the Media screen's picture are still untested. Bench check 23.

Nav on the panel (screenshots with agl-screenshooter, the simulated
receiver on its first leg, due east): the map turns, east up, the compass
needle points left (north), the truck arrow points up and the map scrolls
down under it. **Problem:** road labels turn with the map, and the
lettered (north-south) roads' names, such as "CC Rd", are drawn upside
down. vector_tile_renderer 6.1.0 keeps a line label right side up from its
angle on the tile only (`_rightSideUpAngle` in symbol_line_renderer.dart),
not the map's rotation. Not fixed yet.

Later the same morning the owner's Z Fold8 connected and played ("Have It
All", Jason Mraz): title, artist, album, time and controls on Media, but
no picture. The screen said why: "Couldn't reach the phone's cover art:
Failed: Transport got disconnected".

- The phone advertises cover art: its AVRCP target record (sdptool, raw) has
  version 1.6, features 0x01d1 (cover art bit 0x0100 set) and an OBEX L2CAP
  PSM 0x1001; BlueZ's player has the same `ObexPort`, so nothing is cached
  or stale.
- btmon, each attempt: L2CAP to PSM 0x1001 accepted, ERTM configured both
  ways, obexd sends a standard OBEX CONNECT (Target
  7163DD54-4A7E-11E2-B47C-0050C2490048), and the phone sends an L2CAP
  Disconnection Request 2.4 ms later with no OBEX response.
- The same path to the phone's Object Push server (L2CAP PSM 0x1005, from
  its record's attribute 0x0200; session opened and removed, nothing sent):
  the phone answered CONNECT with Success (0xA0). So Bluetooth, ERTM and
  obexd work with this phone; only its cover art server drops the client.
- AOSP's own cover art server (AvrcpCoverArtService, AvrcpBipObexServer,
  ObexServerSockets on main, read through a web-fetch agent) never closes
  silently: a refused client gets OBEX 503, this Target gets 200. It isn't
  started below AVRCP 1.6 (the system property's name wasn't read). So the
  phone's own stack decides; why is UNKNOWN without the phone's log.

Next: on the phone, Developer options → Bluetooth AVRCP version 1.6, then
Bluetooth off and on; else a bug report or HCI snoop log from the phone.

Found (the phone over adb, its logcat and `dumpsys bluetooth_manager`, and
obexd with `-d`): AVRCP 1.6 was already set. Android's cover art service
takes **one client per device**, and its `clients` list already held the
F-250; every audio-manager attempt got "RemoteDevice is invalid - creating
ObexRejectServer". After each reconnect (and after the phone's Bluetooth was
turned off and on, twice) a BIP client connected 60 ms after AVRCP did and
asked for an image with a descriptor the phone rejected ("Unrecognized tag
in x-bt/img-Description object: image-descriptor", "Failed to serialize
image with given format"). It wasn't audio-manager's obexd: obexd's debug
log starts its first session 9 s later. It was BlueZ's **mpris-proxy**,
which the image runs for agl-driver: once bluetoothd shows `ObexPort`
(`--experimental`) it starts the user's session obexd and opens its own
`bip-avrcp` session (tools/mpris-proxy.c).

Masked it for every user (`/etc/systemd/user/mpris-proxy.service` →
/dev/null) and stopped it and its obexd: audio-manager's next attempt
opened the session ("cover art: BIP session to … open"), obexd wrote a 33 KB
JPEG to `/run/f250-obex/cover-art` (f250, 0600), and Media showed the
album's picture beside "Casey Jones", Johnny Cash (screenshot). Stage 1 and
the image now mask it; `make agl-test` covers it.

Redeployed (`SKIP_BUILD=1 make deploy`): `stage1-setup.sh --check` all
passed, including "mpris-proxy masked". audio-manager restarted and opened
the session again by itself; Media showed "Tightrope" with its album's
picture, and Next on the panel showed "Stressed Out" with its own, not the
last one's. Not yet seen: a track without a picture, the first track
straight after the phone connects, an iPhone.

## 2026-11-13 — Road names right side up on the turned map (ADR-0032) [BENCH]

The upside-down road names (above): two causes. The patched renderer alone
(`third_party/vector_tile_renderer`, F250_PATCH.md) changed nothing on the
Pi, and logging showed why: the label renderer got rotation 0 while the
camera was at -90°. vector_map_tiles' default raster mode draws each tile
once with rotation 0 (`raster/tile_loader.dart`) and turns the picture. In
vector mode the renderer gets the camera's rotation (-1.571 rad logged in a
widget test at heading 90°), so the dashboard now uses vector mode.

On the Pi after `make deploy` (simulated receiver, the Lebanon loop):
- Heading west (compass needle right): "EE Rd" reads left to right; the
  north-south road names read along their roads.
- Heading south (needle down): "BB Ln" and "US Highway 281" read up along
  their roads, none upside down.
- Heading north: as before.
- `top` on flutter-auto, Nav following, 2 s samples: vector mode 3–5 % of a
  core; raster mode (the build before) 8–10 %. Not measured: dragging or
  zooming, where vector mode redraws on every frame.

In the widget tests vector_map_tiles' module-level label queue doesn't
survive into a second test's fake-time zone, so the day and night map tests
became one session switching day to night. In the app (one zone), leaving
Nav and coming back, and day to night, redraw the tiles (checked in a test).

## 2026-11-13 — The time after Next/Previous in an audiobook (ADR-0039 decision 12) [BENCH]

Owner: in an audiobook player Next and Previous skip inside the chapter,
and Media's time was wrong until a pause. With the owner's household iPhone
playing ShelfPlayer, polling `MediaPlayer1.Position` every 0.5 s around
`busctl … Next`/`Previous` on the stock bluetoothd 5.86: the position went
on counting from the old place through both skips; no Position or Status
PropertiesChanged came until Pause, when BlueZ's GetPlayStatus moved it
(a first run happened to update after Next, so the phone sends something
only sometimes). BlueZ asks for the play status only on connect, a status
change or a track change, and registers for position changes with the
longest interval (profiles/audio/avrcp.c), and its D-Bus API can't make it
ask.

meta-f250 now patches bluez5
(`0001-avrcp-re-read-the-play-status-after-a-transport-key.patch`): 1 s
after Next, Previous or a held key's release, GetPlayStatus. `bitbake
bluez5` built it; its bluetoothd was run on the bench Pi from a /run
drop-in (`/opt/f250/libexec/bluetoothd-avrcp-test --experimental`), not
installed in the image. Same test: after Next the position went from the
stale 14:19 to the phone's 3:01 within 1.5 s; after Previous 3:04 → 2:34
(the app's 30 s back) within 1.5 s; Pause then read 2:37, where it had
counted to (no jump). The test copy is gone again at the next boot: the
image needs rebuilding (`make agl-build`) and flashing for the fix to stay.
Not seen: Media's own screen during the skip (audio-manager follows BlueZ's
PropertiesChanged like any other), other players and phones.

## 2026-11-14 — Call audio on the Pi 5's Bluetooth (ADR-0045 spike S1) [BENCH]

Spike S1 of the calls plan, on the bench Pi (image f3bf43b plus deploys), with
temporary files only (all removed afterwards; `stage1-setup.sh --check`
clean): a WirePlumber drop-in with `bluez5.roles = [ a2dp_sink hfp_hf ]`,
`bluez5.hfphsp-backend = "native"`, `bluez5.telephony.use-system-bus =
true`; a D-Bus policy letting `pipewire` own `org.pipewire.Telephony`; btmon
recording. No DAC yet (it arrives in a few days), so nothing was heard on
speakers: the test was whether call audio crosses into the Pi.

- **BlueZ's own hands-free got in the way.** With `--experimental` (for
  cover art, ADR-0042), BlueZ 5.86's experimental `hfp` profile
  (`profiles/audio/hfp-hf.c`) competes for the phone's hands-free gateway
  ("hfp profile connect failed … Input/output error"). With
  `--noplugin=hfp`, PipeWire's native backend made the service level
  connection with a household iPhone and with the owner's Z Fold8 (Android):
  `AT+BRSF`, `AT+BAC=1,2` (CVSD and mSBC), `+CIND`, `AT+CMER`, `AT+CHLD=?`,
  `AT+CLIP=1`, and registered `/org/pipewire/Telephony/ag1`.
- **The shipped config had the problem too.** Back on the shipped
  `--experimental` alone, bluetoothd's own hands-free connected to the Fold8
  (`/org/bluez/hci0/dev_…/telephony1` appeared): the phone would route calls
  to a truck that has no call audio. The journal shows it trying the Fold8 on
  2026-11-13 as well. Fixed: `50-f250.conf` now runs `bluetoothd
  --experimental --noplugin=hfp`, on the bench Pi and in the repo
  (`make agl-test`); after it, no telephony object on the connected phone.
  The image built at ce717ad doesn't have this yet: rebuild before flashing.
- **SCO crosses HCI on the BCM4345C0.** A call to the Fold8 (from another
  phone): RING and the caller's number and name over `+CLIP`; the transport
  went `active` while ringing (the Fold8 rings in-band) and PipeWire made
  `bluez_input.…`/`bluez_output.…`. btmon: eSCO, air mode Transparent
  (mSBC), 3,959 SCO packets in and 3,924 out in 30 s. Parsed from the
  capture: the incoming frames are mSBC (H2 header, 0xAD sync), 3,786
  different payloads out of 3,959 (the ringtone, not silence). The forum
  claim that this chip sends SCO to its PCM pins by default doesn't hold on
  this kernel and firmware (BCM4345C0 003.001.025): no vendor command was
  needed.
- **Answering over D-Bus, and audio both ways.** A third call: the call
  appeared as `/org/pipewire/Telephony/ag1/call1`, `State` incoming;
  `Call1.Answer` over the system bus answered it; a 600 Hz tone played into
  `bluez_output.…` was heard by the owner on the calling phone; 10 s
  recorded from `bluez_input.…` (deleted afterwards): silent for 7 s, then a
  low signal (peak about −36 dBFS) — the owner didn't speak, so that is the
  far end's background, and a voice through the Pi is still untested. `Hangup`
  ended it.
- **A PipeWire 1.6.8 bug:** `Properties.Get` on `org.pipewire.Telephony.Call1`
  answers "No such interface" for that very interface (the check in
  `call_properties_get` is inverted; fixed on PipeWire's master). `GetAll`
  and the gateway's ObjectManager work.

## 2026-11-14 — Automatic reverse on the Pi, with the truck's `230` values on a virtual CAN interface (ADR-0046) [BENCH]

Image cb62346 plus `make deploy` of the ADR-0046 change, truck settings
(`TRANSPORT=can`, `CAN_AUTO_ACTIVE=1`), no truck bus on the bench.

**The installed services.** gateway-start passed `--transport can` with can0
listen-only (f250-can-auto heard nothing, so PASSIVE_ONLY, no requests). The
gateway logged "reading broadcast 230 on can0, receive-only", and
`/proc/net/can/rcvlist_fil` showed its one filter: can0, `230`, mask `7FF`,
raw. camera-start added `--auto-reverse --gateway unix:/run/f250/vehicle.sock`
(empty `CAMERA_AUTO_REVERSE`, TRANSPORT=can); camera-manager connected through
its sandbox and reports "reverse unknown (no 230 frame yet on can0)". No failed
units; `stage1-setup.sh --check` clean.

**The path end to end, on vcan0.** A second gateway (`--can-if vcan0`, no
`--transmit`) and camera-manager (`--auto-reverse`, the rear webcam, `--media
launch --sink fakesink`) on /tmp sockets, as root; `cansend vcan0` played byte
0 of `230` at about 31 frames a second (vcan0 is virtual: nothing reached can0
or the truck). Times from the start of the replay, read with `camera-ctl view`
every 0.1 s:

| Played | Seen |
|---|---|
| `F0` 1.5 s | not engaged at 0.12 s |
| `10` 3 s | engaged 1.60 s; rear (reverse) starting 1.71 s; live 3.51 s |
| `01` 4 s | not engaged 4.79 s; rear held until 7.01 s (the 2 s hold) |
| `F1`, `10`, `F0` 0.1 s each (2026-11-10's pass through R into P) | engaged 9.02 s, not engaged 9.13 s; **no camera** (the 150 ms debounce) |
| `10` 2 s, then silence | rear (reverse) 11.36 s; **unknown** 13.80 s (no frame for 0.6 s); the rear view stays, "reverse unknown" (camera-policy: until a switch move) |
| `42` after the silence | unknown stays unknown (an undocumented value) |

Notes:
- The webcam took 1.8 s from "starting" to its first frame through
  `gst-launch` (the 2026-11-10 service measurement was 0.7 s, in-process
  GStreamer; the installed camera-manager uses that). To time in the truck.
- The gateway logs each change of state, but not the broadcast going stale
  (that is computed when asked); camera-manager's journal shows it.
- vcan0 removed and the module unloaded afterwards; the installed services
  were not touched.

Next: the truck. Shift into R (the rear camera within about a second), out
of R (gone 2 s later), through R into P (no flash), a cold start already in
R, and the adapter unplugged (unknown).

## 2026-11-14 — Reading input events on the AGL image without evtest [BENCH]

Image cb62346, read-only apart from a throwaway device. Bench checks 24 and
25 said to use `evtest`; the image doesn't have it (nor `libinput`'s front
command, `evemu-record` or `gpspipe`). It does have libinput 1.30.2's tools in
`/usr/libexec/libinput/`. A virtual keyboard made through `/dev/uinput`
(`f250-doc-test`, KEY_F20 only, which audio-manager's knob detection ignores)
pressed F20 three times while `libinput-record /dev/input/event13` ran: it
listed the device's `Event code 190 (KEY_F20)`, then six lines,
`# EV_KEY / KEY_F20 1` and `… 0`, one press and release a second. The device
and the script were removed afterwards (no `f250-doc-test` in
`/proc/bus/input/devices`). agl.md now has an "Input events" section with
the command, and checks 24 and 25 point at it.

## 2026-11-14 — Main (1eee171) deployed on the bench Pi [BENCH]

`make deploy` of 1eee171 onto image cb62346 (the truck settings in
`/etc/default/f250`, kept): it installed the new power-manager unit and
`power-start` (GPS location and clock, ADR-0028 amendment) and the dashboard
bundle; no `config.txt`, logind or connman change, so no reboot. All 13 f250
units running from 22:05, none failed; `stage1-setup.sh --check`: all
checks passed. power-manager logs "display: following navigation's
positions" (NAV_SIMULATE=1 here: a simulated position, which it ignores).
audio-manager came up with calls off (no `--call-mic`).

`camera-ctl move back`: the rear webcam live within 3 s, then closed. The
status bar's camera chip (fix 1eee171) wasn't on screen: "Not polling the
truck" takes the bar's place in camera mode, as designed, since the bench
has no truck bus with `CAN_AUTO_ACTIVE=1`. To see the chip on the panel:
the bench settings, or the truck.


## 2026-11-14 — Home's Phone button and Settings' Diagnostics (2b2ac15, 7f1f93d) on the bench Pi [BENCH]

`make deploy` of 2b2ac15 onto image cb62346 (the truck settings in
`/etc/default/f250`, kept): only the binaries and the dashboard bundle
changed; no `config.txt`, logind or connman change, so no reboot. All f250
units running, none failed; `stage1-setup.sh --check`: all checks passed.
Driven over SSH with a uinput virtual touchscreen and `agl-screenshooter`:

- Home reads Gauges, Media, Nav, Cameras, Phone, Settings. Phone opens the
  Phones screen (the owner's phone connected; calls off, no call
  microphone).
- Settings → Diagnostics opened Diagnostics with Back and Home; Back
  returned to Settings.
- But beside worded Restart and Power, the panel's font (DejaVu Sans Bold)
  left Diagnostics' word scaled down until unreadable, and Cameras and
  Speakers touched their edges. Fixed in 7f1f93d (Restart and Power as
  icons, Diagnostics 150 px wide) and deployed again: every word in the row
  full size; Restart's icon asks "Restart the head unit? Data is saved
  first." and the question closed by itself (nothing confirmed); all units
  running, `--check` passed.

The panel left on Home.

## 2026-11-14 — The Phone screen (6ba02d5, 0ed0b58) on the bench Pi [BENCH]

`make deploy` of 6ba02d5 onto image cb62346 (the truck settings in
`/etc/default/f250`, kept; `AUDIO_PHONEBOOK` isn't set there, so the
default 1 applies): only the binaries, `audio-start` and the dashboard
bundle changed; no reboot. All f250 units running, none failed;
`stage1-setup.sh --check`: all checks passed. audio-manager runs with
`--phonebook-file /run/f250-obex/phonebook.vcf`.

- **PBAP with the owner's Z Fold8** (connected): the read failed twice,
  at start after each deploy. obexd logged `connect_cb: Timed out waiting
  for response`: the phone didn't answer the OBEX connect within obexd's
  10 s. Probably the phone asking its user to allow contact sharing, or
  sharing off for this head unit: **UNVERIFIED**, the owner to look at the
  phone. Nothing was read; no list file was left in `/run/f250-obex`.
- The Phone screen said so with Try again; 0ed0b58 replaced obexd's raw
  "Failed: Timed out waiting for response" with what to do (allow sharing
  on the phone, then Try again).
- The keypad stays locked on the bench (no current vehicle speed: the
  bus isn't heard), as designed. Its note ran to a third line under the
  alert banner and was cut off on the panel's font; 0ed0b58 shortened it
  to one line ("Stop the truck to use the keypad.") and was deployed: it
  fits.
- Calls stay on the phone (no call microphone), so the Call buttons are
  dimmed; dialling wasn't tried.

Only the Phone screen's Contacts (failure state), Keypad and Home were
screenshotted; no contact or call was shown. The panel left on Home.

Later the same evening: the owner allowed contact sharing on the Z Fold8.
audio-manager then read **202 contacts and 100 recent calls** (100 is
`MAX_RECENT`, the most asked for) at 23:36:55, about a minute after the
second deploy and with no "read again" request logged: most likely when
the phone came back after sharing was allowed (the lists are read when
the phone becomes the one in use). The list file was removed after
reading (`/run/f250-obex` held only `cover-art`). The Contacts view
listed them, sorted by name, with the Call buttons dimmed and "Calls
stay on the phone: no call microphone is configured." under them.
Still UNVERIFIED: which vCard version the phone sent (not inspected), and
whether the phone asks again after a reboot of either side.

## 2026-11-14 — Calls turned on with the C920's microphone (256cda1, d048782, and the calls-config fix) [BENCH]

The owner asked for the call microphone to be set up so calls can be made;
the bench Pi's only microphone is the C920 webcam's (the owner's choice for
a bench test; the DAC arrives in two days, so the caller can't be heard on
the bench yet; echo cancellation after a first call).

- **The deploy of 256cda1 left audio-manager failing**: audio-start ran
  `${AUDIO_CALL_MIC//[[:space:]]/}` under `set -u` on a settings file
  without that line; bash 5 stops on it ("unbound variable"), the Mac's
  bash 3.2 doesn't, so `make agl-test` passed. About a minute without
  Bluetooth audio; fixed in d048782 (and a check that the wrappers never
  substitute on a setting), redeployed: all units running, `--check`
  clean.
- **Turning calls on** (`/etc/default/f250` backed up as
  `f250.pre-calls`; `AUDIO_CALL_MIC=alsa_input.usb-046d_HD_Pro_Webcam_C920_…`
  added): `systemctl restart f250-calls-config` hung, the unit (ordered
  before wireplumber@bluetooth) waiting on WirePlumber's restart, which
  waited on the unit. `systemctl kill` cleared it; the script now restarts
  with `--no-block` and finished at once. WirePlumber's Bluetooth instance
  came back with `61-f250-calls.conf`; `org.pipewire.Telephony` is on the
  system bus. audio-manager runs with `--call-mic` and the ring tone through
  `pw-play`.
- **The phone needed to reconnect** to open hands-free: the Fold8 was
  connected (A2DP) from before. `bluetoothctl disconnect`/`connect` from the
  Pi; audio-manager also reconnected it by itself. Then the gateway was
  there (`AudioGateway1`, its call audio link `idle`) and the Phones view
  said "Calls on Darick's Z Fold8 come to the truck."

Not yet: a call. The owner places the first one (below, when done).
To turn calls off: `cp -p /etc/default/f250.pre-calls /etc/default/f250`,
then `systemctl restart f250-calls-config f250-audio-manager`.

Later (2026-11-15 00:16–00:38): six calls placed by the owner from the
Phone screen to another phone, each dialling → alerting → active through
`AudioGateway1.Dial`, recorded on the Pi (states, nodes, links; no names or
numbers).

- **The call audio is two streams**, not devices: in the hands-free role
  PipeWire 1.6.8 makes `bluez_input.<addr>.0` (`Stream/Output/Audio`, the
  phone's voice, factory `api.bluez5.sco.source`, mSBC) and
  `bluez_output.<addr>.1` (`Stream/Input/Audio`, to the phone,
  `api.bluez5.sco.sink`) on the phone's `audio-gateway` device as the
  transport goes `pending` (the phone opened SCO at dialling), with
  `media.role` Communication and `node.autoconnect`. audio-manager looked
  for Audio/Source and Audio/Sink: fixed in d2582e0 (find the streams, pin
  them with `target.object`). `pending` in 1.6.8 means SCO connected and
  waiting for a node to acquire it (backend-native.c), not "not connected".
- **WirePlumber's policy instance had stopped linking any new stream**
  since 22:05:23 (four `wp_properties_get: assertion 'self != NULL'
  failed`, at the time of an earlier deploy's service restarts): the call
  streams and even a `pw-play` sat suspended with no links. `systemctl
  restart wireplumber@policy` fixed it; one audio-manager restart
  afterwards didn't bring it back. On the truck it would silence music
  and calls until a reboot. Cause found and fixed: the next entry.
- **The bench has no sink** (no DAC): a silent `support.null-audio-sink`
  `f250-bench-null` (lingering until PipeWire restarts) and
  `AUDIO_CALL_SPEAKER=f250-bench-null` in `/etc/default/f250`, bench only.
- **With linking back, the last call ran**: both streams `running` for the
  whole call; links `C920 capture_FL/FR → bluez_output…:input_FL/FR` (the
  pin) and `bluez_input…:output_FL/FR →
  input.loopback.sink.role.communication` (AGL's role routing: it won over
  the voice's `target.object` pin, so `AUDIO_CALL_SPEAKER` has no effect
  under AGL's policy), then eq-sink. **The far end heard the C920** (the
  owner, on the phone called): the microphone path works end to end
  through the Pi. The caller's voice reached the Pi's graph (the stream
  ran) but wasn't heard: no DAC yet.

## 2026-11-15 — WirePlumber's policy instance stopped linking: cause, reproduction and fix [BENCH]

The wedge of 2026-11-14 22:05:23 – 2026-11-15 00:37 (previous entry): every
new stream sat `suspended` with no links until `systemctl restart
wireplumber@policy`. Investigated on the bench Pi (WirePlumber 0.5.14,
PipeWire 1.6.8, AGL Vimba 22) with silent WAVs only, into the bench's null
sink; nothing audible, no calls, `/etc/default/f250` not touched.

- **The journal at 22:05:23** had more than the four assertions: two Lua
  errors in WirePlumber's own `linking/rescan-media-role-links.lua`.
  `setVolume` (line 34, from `restoreVolume (om, pmrl)` at line 192) built a
  `Constraint` from a nil value, then the activation callback hit `table
  index is nil` in `linking-utils.lua:19` (`get_flags (nil)`). Each pair of
  assertions is `wp_properties_get (NULL)`: the *priority media role link*
  (`pmrl`) had no properties.
- **Why it wedges everything** (WirePlumber 0.5.14 source,
  `lib/wp/event-dispatcher.c`): the dispatcher runs one event at a time and
  `wp_event_source_dispatch` returns while an async hook is in progress
  (`current_hook_in_async`). Both errors left the hook's transition
  un-advanced, so no later event ran: not the next stream's `select-target`,
  not anything. A restart was the only way out.
- **Why `pmrl` had no properties** — two things together:
  1. WirePlumber records the highest-priority role-based link per media class
     (`lutils.priority_media_role_link`). `prepare-link.lua` removes a
     stream's link when it moves the stream to a new target, without clearing
     that record: upstream issue #1030 ("All new streams corked … until
     wireplumber is restarted"), fixed in 0.5.19 by `bdc17eb2` (2026-10-01),
     with `055c0d5d` and `9ff714b0` (0.5.16) and `ade3b3ef` (0.5.19) nearby.
  2. AGL adds `link:reset ()` before that remove (meta-agl
     `meta-pipewire/recipes-multimedia/wireplumber/wireplumber/0001-linking-reset-link-when-moving-target.patch`,
     Collabora 2024-12-13, "Upstream-Status: Inappropriate"). The reset clears
     the link's properties, so the stale record crashes the hook instead of
     merely corking streams as in #1030.
  The crash comes at the next **removal** of a role-based link (a stream
  linked to a role loopback ends) while the stale record stands. A new role
  link instead replaces the record, with one assertion and no error: that
  was the lone assertion at 00:38:11, as a call started.
- **What moves a role-linked stream here**: whenever a role loopback sink is
  the default sink, the role loopbacks' own streams and the "DSP"-role
  streams (AGL's `eq-output-stream`, our `f250.speakers.out`) link into
  `input.loopback.sink.role.emergency` (priority 99) and are moved as soon
  as a real sink is the default. That happens with no real sink (the bench
  before `f250-bench-null`), and at **every start of the policy instance**:
  its debug log at 00:56 showed `update priority link(…) media role("DSP")
  priority(99)` for both DSP streams while the null sink existed. A
  `target.object` pin does not move a role-linked stream:
  `find-media-role-target.lua` overrides it, which is why the call voice's
  pin lost (previous entry).
- **The exact sequence before 22:05:23 can't be rebuilt**: the persistent
  journal is at its cap (46.9 MB of `SystemMaxUse=50M`) and keeps only a few
  lines from 19:51–22:05. The deploy's restarts end streams, which is all
  the crash needs once a stale record exists.

Reproduction, a role stream R (Multimedia) and the debug log
(`WIREPLUMBER_DEBUG=N,s-linking:D,…` in a runtime drop-in, removed after):

| Sequence | Stock 0.5.14 + AGL patch | With the backport (below) |
|---|---|---|
| R plays; default sink → emergency loopback → null sink; R ends; a new stream | Wedged: the same four assertions and two tracebacks; new stream `suspended`, 0 links; `pw-play` hangs | Linked (`ade3b3ef` already keeps the loopbacks out of the emergency loopback) |
| As above, plus a "DSP"-role stream D linked into the emergency loopback and moved; R and D end | Wedged (2 Lua errors, 0 links) | Linked; the priority link goes back to R's, cleared when R ends |
| Same, backported `rescan-media-role-links.lua` and `linking-utils.lua` with the stock `prepare-link.lua` (the guard alone) | — | Linked; one assertion and `priority media role link for Audio/Sink was removed; now none (F-250 guard)` |
| 3 × stage 1 step 7's restarts with R playing; 5 × `f250-audio-manager` restarts mid-stream; 2 × `wireplumber@bluetooth` restarts; one `make deploy` | — | All linked; no assertion. The phone stayed connected |
| No sink at all (null sink removed): 3 × step 7, 3 × audio-manager | New streams' role links registered but never activated: `eq-output-stream` sits in the emergency loopback (priority 99, cork), #1030's corking. Not the wedge | The same corking while there is no real sink; it clears when one appears. Upstream behaviour: the bench needs `f250-bench-null`, the truck its DAC |

The fix: `agl/rootfs/usr/local/share/wireplumber/scripts/`
(`linking/prepare-link.lua`, `linking/rescan-media-role-links.lua`,
`lib/linking-utils.lua`): the image's 0.5.14 files (with AGL's reset) and
the four upstream commits, plus a guard of ours in
`rescan-media-role-links.lua` that chooses the priority link again when
the recorded one is no longer registered, rather than using it. WirePlumber
looks for scripts in `$XDG_DATA_DIRS` (`/usr/local/share` before
`/usr/share`; `lib/wp/base-dirs.c`), confirmed by `wp-base-dirs` debug
lines. `stage1-setup.sh` installs them, restarts `wireplumber@policy` when
they change and checks them; `f250-system` puts them in the image.

audio-manager now says so if it happens anyway (`routing.rs`): during an
active call it checks the phone's hands-free streams, and while the phone
streams music with no call, prompt or ring tone above it, the music stream;
one without a link for 6 s is logged (`[audio] audio routing: … has had no
link for N s …`) and shown in the banner ("Audio not playing"). Deployed
here; **not yet seen firing on the Pi**: it needs a call or music from the
owner's phone while linking is broken [SIM only].

Bench left: the scripts in `/usr/local/share/wireplumber`, the null sink
recreated as before (the default sink again), stock log level, test files
removed.

## 2026-11-15 — Main (b7794f2) deployed on the bench Pi [BENCH]

`make deploy` of b7794f2 (pushed to origin): the files already matched what
the WirePlumber session had deployed before committing (only the
dashboard's `config.toml` reinstalled); the deploy restarted the services
as usual. All units running, none failed; `stage1-setup.sh --check`: all
checks passed. After the restarts: no `wp_properties_get` assertion in
`wireplumber@policy`'s journal, and a new stream (a short silent `pw-play`
into `f250-bench-null`) linked and played. Calls still on (C920 as
`AUDIO_CALL_MIC`), the Fold8's hands-free gateway present, its 202
contacts and 100 recent calls read again.

## 2026-11-15 — Echo cancellation (c0ca406) on the bench Pi, in place [BENCH]

Not a reflash: the Pi still runs the cb62346 image (`/etc/f250-release`
unchanged), with the canceller's three packages from the c0ca406 image build
installed by hand (`rpm -Uvh`): `pipewire-spa-plugins-aec-webrtc-1.6.8-r0`
(sha256 `62fff988…`), `libwebrtc-audio-processing-2-1-2.1-r0` (`df9a651d…`)
and `pipewire-modules-echo-cancel-1.6.8-r0` (`91611c42…`, already installed,
replaced). `/usr/lib/spa-0.2/aec/` now has `libspa-aec-webrtc.so` beside
`libspa-aec-null.so`. Then `make deploy` of c0ca406: `/etc/default/f250`
kept, `f250-echo-cancel.service` and the helpers installed.

- `f250-echo-cancel` active: "WebRTC on
  alsa_input.usb-046d_HD_Pro_Webcam_C920_05B217AF-02.analog-stereo, reference
  the default sink; the phone gets f250.call-aec". Its `pipewire -c` client,
  idle (no call): 0.2 % CPU, 12.6 MB resident.
- Nodes `f250.call-aec.mic`, `f250.call-aec.reference` and `f250.call-aec`
  present. AGL's WirePlumber policy linked the C920's `capture_FL`/`_FR` to
  the mic stream and `eq-sink:monitor_FL`/`_FR` to the reference: the
  monitor-mode reference does get linked under AGL's policy, here to the
  default sink (`eq-sink`, "Equalizer Sink"), since `AUDIO_DAC_NODE` is empty.
  With the DAC named: still UNVERIFIED.
- audio-manager runs with `--call-mic f250.call-aec`.
- `stage1-setup.sh --check`: all checks passed; no failed units; no
  `wp_properties_get` assertion in `wireplumber@policy`'s journal.
- The client logs `spa.cpu: Can't read cpuinfo` (the unit's `ProcSubset=pid`
  hides `/proc/cpuinfo`); audio-manager's `pw-metadata` logs the same.

Not tested: a call through the canceller (the far end's echo, muting
`f250.call-aec`, its CPU during a call). The reference does hear the caller
here: the voice's pin to `AUDIO_CALL_SPEAKER` (`f250-bench-null` on this
bench) loses to AGL's role routing, so the voice goes through the
Communication loopback into `eq-sink` (ADR-0045, 2026-11-15), the sink whose
monitor the reference captures. Not observed in a call yet.

## 2026-11-15 — The DAC (RaspiAudio 8xOUT): channels, and echo cancellation in a call [BENCH]

The owner's DAC arrived: a **RaspiAudio 8xOUT** (ADR-0014 amendment). Bench
Pi on AGL, image cb62346 with the c0ca406 echo canceller installed in place
(entry above), kernel 6.18.33-v8-16k. A powered speaker on one jack at a
time; the owner's Z Fold8; the C920's microphone for calls.

**Detection.** HAT EEPROM (`/proc/device-tree/hat/`): vendor
"Raspiaudio.com", product "8xOUT", product_id 0x2400, product_ver 0x0001,
uuid all zeros. The firmware loaded `hifiberry-dac8x` from it with the
`config.txt` line still commented: card 3 `snd_rpi_hifiberry_dac8x`
(`RPi-simple`), PCM "HifiBerry DAC8x HiFi snd-soc-dummy-dai-0"; dmesg "no
ADC8x detected". GPIO18–27 in `i2s0` (alt2, `1f000a0000.i2s`), GPIO5 an
input. PipeWire's ACP offered `output:stereo-fallback` (selected, 2
channels) and `pro-audio`; `wpctl set-profile` to `pro-audio` gave one
8-channel sink `alsa_output.platform-soc_107c000000_sound.pro-output-0`,
`AUX0`–`AUX7`, opened S32_LE 48 kHz. audio-manager's `f250.speakers.out`
(the smart filter, `AUDIO_DAC_NODE` still empty) linked itself to it in
order.

**Silent on top of the PoE HAT.** The owner had the 8xOUT on a PoE HAT
(kept for its fan). A spoken clip and a 440 Hz tone at −12 dBFS on all eight
channels, played straight to the DAC node (`pw-play --target … --channel-map
AUX0,…`): nothing on any jack into a working speaker, while ALSA showed
`RUNNING` with `hw_ptr` advancing and nothing muted. The owner moved the DAC
directly onto the Pi's header (PoE HAT removed): the same clip played. Which
of the PoE HAT's pins don't pass through wasn't checked. The Pi now has no
fan: 58 °C shortly after boot on the bench.

**Channel map** (a spoken "channel N" on `AUX(N−1)` alone, in turn, about
−24 dBFS peak), jacks counted from the end furthest from the USB ports:

| Jack | Left | Right |
|---|---|---|
| 1 (furthest) | AUX0 | AUX1 |
| 2 | AUX2 | AUX3 |
| 3 | AUX4 | AUX5 |
| 4 (nearest) | AUX6 | AUX7 |

So audio-manager's default pairs put front, rear and sub on jacks 1–3
(docs/wiring/audio.md).

**At boot.** AGL's WirePlumber is stateless, so the profile went back to
stereo-fallback at the next boot. Installed `62-f250-dac.conf`
(`device.profile.priority.rules`: `pro-audio` for `snd_rpi_hifiberry_dac8x`)
and set `AUDIO_DAC_NODE` and `AUDIO_DAC_POSITIONS=AUX0,…,AUX7` in
`/etc/default/f250`, `.truck` and `.bench-sim` (backups `*.pre-dac`). After
a reboot: "Built-in Audio Pro" the default sink, `f250.speakers.out`
`AUX0`–`AUX7` on the DAC, audio-manager, the canceller and WirePlumber
active. The canceller's reference (targeting the DAC) was linked to
`f250.speakers:monitor_FL/FR`: WirePlumber hands the smart filter's input
to anything targeting its DAC.

**Call 1: strong echo.** The far end heard themselves clearly; the owner
heard them clearly from the speaker. A 2 s logger of `pw-link -l` and `top`
on the Pi showed the phone's uplink `bluez_output.B0_DE_31_1E_55_96.1`
linked from the C920 directly, not from `f250.call-aec`, although
audio-manager logged "call audio: f250.call-aec → phone". Reproduced with a
`pw-record` stream and `pw-metadata -n default <id> target.object
f250.call-aec`: the metadata was set, nothing moved, and the policy instance
(debug logging through a /run drop-in) logged nothing for it. Cause: AGL's
`50-AGL-media-role-nodes.conf` sets `linking.allow-moving-streams = false`,
so `find-defined-target.lua` reads no metadata and `rescan.lua` registers
no hook for `target.object`. The earlier "the voice's pin loses to role
routing" and "the C920 pin verified" (entries above) were this: neither pin
was read; the C920 was the default source.

**Fix.** `61-f250-calls.conf` gets `wireplumber.settings = {
linking.allow-moving-streams = true }`. Copied to the Pi, `wireplumber@policy`
restarted: the test stream, pinned again, moved from the C920 to
`f250.call-aec:capture_MONO`. `AUDIO_CALL_SPEAKER=f250-bench-null` cleared in
the three settings files (it would now take effect, and the null sink isn't
there).

**Call 2: no echo.** The far end heard the owner clearly and no echo of
themselves; the owner heard the caller clearly. Links during the call: C920
→ `f250.call-aec.mic`; `f250.speakers` monitor → `f250.call-aec.reference`;
`f250.call-aec:capture_MONO` → `bluez_output.….1:input_MONO`; the caller
`bluez_input.….0` → `input.loopback.sink.role.communication` (→ `eq-sink`
→ `f250.speakers` → the DAC). CPU: the canceller's client (pid 500, user
f250) went from 0:07.33 to 0:12.62 over the 109 s call (about 4.9 % of one
core; 0.07 s over 16 s idle); the whole system about 93 % idle on average.

Not tested: muting `f250.call-aec` from the screen, a volume change during a
call, the line level and boot pop (wiring checks 2–3), an amplifier.

Bench left: the DAC directly on the header (no PoE HAT, no fan),
`62-f250-dac.conf` and the new `61-f250-calls.conf` installed, the DAC
settings above, debug logging removed, test files removed. Still image
cb62346 plus the hand-installed rpms.

## 2026-11-15 — A natural voice for directions: Piper (ADR-0048) [BENCH]

The owner found Flite's voice robotic. Same bench Pi, the DAC's front jack
into a powered speaker.

**Choosing by ear.** piper-tts 1.8.0 (PyPI) made the same three-sentence
prompt with five voices with clean licences (en_US ljspeech, kristin, joe,
john, norman, "medium"; sha256 of ljspeech's .onnx `6f52a751…7f22`). The
macOS wheel failed (it looks for espeak-ng data under its CI build path), so
the samples came from the Linux aarch64 wheel in Docker. Played on the Pi
with `pw-play --media-role Speech-High` after the same sentence from Flite:
the owner chose **ljspeech**.

**Piper on the Pi.** libpiper and its CLI built from v1.8.0 (commit
`639388b6`) in debian:trixie for aarch64 (glibc 2.41; the Pi has 2.43),
with onnxruntime 1.22.0's prebuilt linux-aarch64 library and espeak-ng at
the commit Piper pins; installed by hand in `/opt/f250/piper` (100 MB with
the voice). Timings on the Pi 5:

| | Time |
|---|---|
| CLI, a fresh process each prompt | 1.61 s ("Hi."), 1.74 s ("Turn left."), 2.90 s (two sentences, 5.5 s of speech); one core |
| Loading the voice | 1.40 s |
| Loaded: "Turn left." (0.93 s of speech) | 0.22–0.24 s |
| Loaded: one sentence (3.4 s of speech) | 0.87 s |
| Loaded: two sentences (5.5 s of speech) | 1.38 s (first sentence 0.84 s) |
| Flite, "Voice 1. …" three sentences | 0.35 s |

**The service.** `f250-tts.service` (`services/tts`) deployed with
`make deploy`. First start: onnxruntime aborted ("Error in cpuinfo: failed
to parse processor information from /proc/cpuinfo", then an
`OnnxRuntimeException` from its logger) because the unit had
`ProcSubset=pid`. Without it: "Piper 1.8.0 with …/en_US-ljspeech-medium.onnx
loaded in 1405 ms", 107 MB resident, socket `srwxrwx--- f250 f250`, with
`MemoryDenyWriteExecute=yes` and the rest of the sandbox.

**Through navigation's path.** audio-manager's `Speak` called over an SSH
forward of its socket (`buf curl` with `shared/proto`): "In half a mile, turn
right onto US 36." made in 789–889 ms, "Turn left. Then you will arrive at
your destination." in 806–823 ms, played as Speech-High through the
speakers' chain to the front jack. The owner: "Good". With `f250-tts`
stopped, a prompt came from Flite (`speak-prompt`'s fallback); started again
afterwards.

Bench left: Piper in `/opt/f250/piper` by hand (a reflash removes it; the
image falls back to Flite), `f250-tts` running, `AUDIO_PIPER_VOICE` unset
(ljspeech). Test files removed.

## 2026-11-15 — Piper from meta-f250's recipes (ADR-0048 amendment) [BENCH]

`bitbake piper-voice-en-us-ljspeech piper` in the build VM (AGL 22.0.1 tree,
cmake-native 4.3.1, GCC 15.3, glibc 2.43), six runs to a clean build:

| Run | Failed on | Fix |
|---|---|---|
| 1, 2 | `piper-espeak-ng` installed-vs-shipped: `/usr/share/vim/...`, then the empty `/usr/share` | removed in `do_install` |
| 3 | `piper` configure: `Could not find ONNXRUNTIME_LIB` (the cross toolchain's find root is the sysroot) | `-DONNXRUNTIME_LIB=` |
| 4 | `piper-espeak-ng` useless-rpaths on `/usr/bin/espeak-ng` | the target's program removed (unused) |
| 5 | `piper` do_create_spdx: the notices' path joined to S; package_qa buildpaths: onnxruntime's include dir in libpiper's debug info | path relative to S; `-ffile-prefix-map` for it |
| 6 | — | EXIT 0 |

Packages: `piper-1.8.0-r0.aarch64.rpm` (16 MB: libpiper, onnxruntime
1.22.0 and its providers_shared, its LICENSE and ThirdPartyNotices, 401
espeak-ng-data files; provides `libonnxruntime.so.1`), and
`piper-voice-en-us-ljspeech-1.0-r0.noarch.rpm` (58 MB). On the bench Pi the
Docker-built `/opt/f250/piper` was moved aside and the two RPMs installed
(`rpm -ivh`, 98 MB). `f250-tts` restarted: "loaded in 1411 ms". Two prompts
through audio-manager: 891 ms and 831 ms; the owner: "Same, good". The
Docker build was then deleted; `/opt/f250/piper` now belongs to the `piper`
package.

## 2026-11-15 — Image 58beac2 flashed on the bench Pi: Piper from the image [BENCH]

`agl-f250-22.0.1-58beac2.wic` (development image, 2.06 GB) written to the
bench Pi's SD card by the owner with Raspberry Pi Imager. Before, the Pi's
state was saved over SSH (`etc/default/f250*`, `/var/lib/bluetooth`,
`connman`, `f250-audio`, `f250-camera`, `f250-dashboard`, `f250-nav`,
`f250-power`; owners recorded). The NVMe data drive isn't touched by a
reflash.

First boot: `/etc/f250-release` `F250_SRCREV=58beac29…`, AGL 22.0.1,
`piper-1.8.0-r0` and `piper-voice-en-us-ljspeech-1.0-r0` installed,
`f250-tts` active with the image's defaults. Restore: the image's tar is
BusyBox (no `--same-owner`), so the archive was unpacked into a staging
directory as root and copied with `cp -a`. Only the f250 files in
`/etc/default` were restored; the image's own copies of the others stay.
Owners came back as saved (bluetooth `root` 700, f250-audio `f250:f250` 750,
f250-camera `agl-driver:f250`, f250-dashboard `agl-driver` 700). Rebooted.

After the reboot:

- `stage1-setup.sh --check`: 2 failures, both the data drive. The restored
  `DATA_DRIVE=1` with the fresh image's `/etc/fstab`, which has no entry for
  it. `stage1-setup.sh` added `LABEL=f250-data` (and masked `mpris-proxy`
  for every user; the image's preset had already left it disabled). Then:
  `/dev/nvme0n1p1` ext4 on `/var/lib/f250/storage` with its maps, routing,
  search and recordings. "all checks passed (0 warnings)". Recorder
  restarted: session 64 on the drive.
- DAC: "Built-in Audio Pro" is the default sink at boot (62-f250-dac.conf
  from the image); `f250.speakers.out` AUX0–AUX7 → `pro-output-0`
  AUX0–AUX7; the echo canceller's reference on `f250.speakers:monitor`.
- The Fold8 reconnected by itself (paired, trusted, connected) from the
  restored link keys.
- `f250-tts` at boot: "loaded in 3987 ms" (the voice read from the SD card
  cold, against 1411 ms warm). Then audio-manager's `Speak` over an SSH
  forward: "In half a mile, turn left onto U S 36." in 1050 ms and 915 ms.
  The owner: "Yes, same voice". pw-play logs `spa.cpu: Can't read cpuinfo`
  under audio-manager's sandbox; it is a warning and the prompt plays.

Bench left: the 58beac2 image with the truck settings (`TRANSPORT=can`) as
before the flash, Piper from the image's packages. The backup on the Mac
(`build/agl/pi-backup-20261115/`, untracked) holds the phone's link keys.

## 2026-11-17 — RTC cell, search and routing on the Pi, backlight (checks 9, 15, 20) [BENCH]

Bench Pi on image 58beac2, truck settings (`NAV_SIMULATE=1`), the NVMe data
drive with the lower 48 routing tiles (20.9 GB) and search index (7.0 GB).

**RTC (check 9, H20).** The owner fitted the official Raspberry Pi
rechargeable Li-Mn cell on J5 (confirmed by the owner before charging was
turned on). Before: `battery_voltage` 2719655, `charging_voltage` 0; that
boot's kernel set the clock to 1970-01-01 from the RTC (the cell had just
gone in), and network time set it later. `dtparam=rtc_bbat_vchg=3000000`
uncommented in `agl/boot/config-f250.txt`, the same block written into the
Pi's `/boot/config.txt` (old copy `config.txt.pre-rtc-charge`), rebooted:
the kernel logs "trickle charging enabled at 3000000uV" and "setting system
clock to 2026-11-17T22:49:58 UTC" from the RTC; `charging_voltage` 3000000,
`battery_voltage` 2897433, then 2908544 a few minutes later. Not tested yet:
holding the time with the power cut (unplug overnight, then compare
`hwclock -r` with network time before Wi-Fi joins).

**Search (check 20).** `cargo run -p navigation --example search` over an
SSH forward of `/run/f250-nav/nav.sock`, ranked from the simulated fix near
Lebanon, KS. Round trips: "smith center" 24 ms (first search; the index
opens then: "search data: … (Lower 48 states; OSM data 2026-11-11)"),
"main st" 51 ms, "120 n main st" 326 ms (ESTIMATED Census results first,
then OSM addresses), "us 36" 11 ms, "kensington" 64 ms. The stick import
(check 18) wasn't part of this: the files were copied onto the NVMe on
2026-11-12/13.

**Routing and voice.** `--example route` to Smith Center: a 24.5 km,
18 min, 6-maneuver route 0.2 s after the request (Valhalla, lower 48
tiles); guidance followed the simulated position. navigation's first two
prompts went to audio-manager; `f250-tts` said them in 634 and 670 ms and
`pw-play` played them. Not listened to in this check. At boot navigation
logs "voice: audio-manager … transport error" because it starts ~2 s
before audio-manager; it connected by the time the prompts came. The route
example gained `clear` (`route ENDPOINT clear`), used to end the test route.

**Backlight (check 15).** `/sys/class/backlight/10-0045/brightness` is
`root f250 -rw-rw-r--` (the udev rule); `power.sock` `f250 f250
srwxrwx---`. The owner's choice at boot was Night by hand, 40 % (102).
With a new `power-manager` example (`--example display`, the
`SetDisplay`/`WatchDisplay` API), sampling `brightness` every 50 ms:
Day ramps 102 → 255 in about 1 s, Night 255 → 102 the same; night 5 % is
clamped to the 10 % floor (26); `systemctl restart f250-power-manager`
comes back at Night 40 % from `/var/lib/f250-power/display`.
`systemd-analyze security f250-power-manager`: 0.8 SAFE. Left at Night
40 %, as the owner had it. Not done: Auto with `DISPLAY_LATITUDE`/
`DISPLAY_LONGITUDE` set.

Closes: agl.md check 20, the bench part of check 15. H20 stays open.

## 2026-11-17 — Deploy of c2d7501 onto image 58beac2 [BENCH]

`make deploy PI=root@raspberrypi5.local` (HEAD c2d7501: the clock-trust
option, the navigation licences page, 9 commits past the image). The Pi's
`/etc/default/f250*` and `/boot/config.txt` saved first in
`/root/pre-deploy-20261117/`; both unchanged after the deploy (the
config.txt block already matched, RTC charging on). `stage1-setup.sh
--check`: all checks passed (0 warnings). Every f250 service restarted at
01:28:05 UTC and is active, none failed. `camera-manager --help` lists
`--clock always`; the Pi's settings files don't carry `RECORD_TRUST_CLOCK`
(deploy never rewrites them), so it runs with the default (network time).
Recording is off on this Pi (the screen's settings record nothing), so the
option has no effect there until recording is turned on. Not rebooted.

## 2026-11-17 — gps-clock on the bench Pi (ADR-0049) [BENCH]

Deployed with `make deploy` (7137161, then the fix below). stage1 installed
and enabled `f250-gps-clock.service`; it runs as f250, "following
navigation's positions", and leaves no flag: the bench's navigation runs
the simulated receiver (`NAV_SIMULATE=1`), whose positions carry no UTC
time, so nothing is accepted. A hand run with `--dry-run
--accept-simulated` printed nothing past its start line for the same
reason. `systemd-analyze security f250-gps-clock`: 1.3 OK.
`stage1-setup.sh --check`: all checks passed; settings files unchanged.

The privileged part under the unit's own sandbox (`systemd-run` with the
unit file's 62 `[Service]` properties, so user f250, groups f250 and clock,
CAP_SYS_TIME alone, `@system-service @clock`): `date -u -s @<now>` set the
clock (to itself, so no change). The first try at the RTC failed:
`/usr/sbin/hwclock` is BusyBox 1.37's (`/usr/lib/busybox/usr/sbin/hwclock`,
`busybox-1.37.0-r0`; util-linux's isn't installed, contrary to the
manifest note in the compatibility matrix before today), which refuses
`--noadjfile`. With `hwclock -w -u -f /dev/rtc0` (both versions take it)
the RTC was written and read back, and no `/etc/adjtime` appeared.
gps-clock now uses those options, `util-linux-hwclock` is no longer added
to the image, and the fixed build is deployed and running (01:53:34 UTC).

Not tested: a real receiver (H11), so no step or confirmation from GPS yet.

## 2026-11-18 — The volume across reboots (25c6526, ADR-0043 amendment) [BENCH]

Before the deploy, image 58beac2's audio-manager had logged "volume: saved 24,
starting at 15 (the start maximum)" at its last boot: the start cap the
owner's request removes. Deployed 25c6526 with `make deploy`; `stage1-setup.sh
--check`: all checks passed; `/etc/default/f250` unchanged
(`AUDIO_VOLUME_START_MAX` empty, so no start cap).

1. `volume.json` held 19 (set from the dashboard before the deploy).
   `systemctl reboot`: "volume: starting at 19, as saved"; the speakers'
   filter-chain started after it with no `pw-cli` errors.
2. Three `KEY_VOLUMEUP` presses from a temporary uinput keyboard
   (audio-manager found it on its 5 s rescan, as it would a USB knob):
   "knob: volume 22 (-16 dB)", `volume.json` `{"level":22}` and no
   `volume.json.new` left in `/var/lib/f250-audio/`. `systemctl reboot`:
   "volume: starting at 22, as saved".

Not tested: a power cut (key off without a clean shutdown) within seconds of
a change, which is what the new fsync is for; nothing listened to (no
phone playing during the checks); the dashboard's level after the reboot
wasn't looked at on the panel.

## 2026-11-19 — Deploy of 81f69e1 (the screen redesigns) onto image 58beac2 [BENCH]

Hardware: the bench Pi 5 (AGL, `root@raspberrypi5.local`), 7" DSI panel,
NVMe data drive, no CAN bus connected, the owner's phone paired.
Image: 58beac2, with 81f69e1 sideloaded by `make deploy` (`stage1-setup.sh
--check`: all checks passed, 0 warnings; no unit failed).
Setup: `/etc/default/f250` unchanged (the truck settings: TRANSPORT=can,
CAN_AUTO_ACTIVE=1, NAV_SIMULATE=1), so the gateway stays listen-only and the
banner says "Not polling the truck". Screens seen with `agl-screenshooter`,
moved through with a uinput touchscreen.

Result (the panel, DejaVu Sans Bold):
- Home: each button's chip and line show. Gauges: NO DATA, "Vehicle data
  lost", "Trans — · EOT —" (the towing profile, saved earlier); Media and
  Phone: the connected phone; Nav: SIM GPS FIX; Cameras: "Recording off";
  Settings: "Night · 40 %".
- Gauges: range bars on Trans, EOT, ECT, EOT−ECT and FICM, no markers and
  dimmed with no data; no peaks yet (none valid).
- Media: track beside the picture, transport and the volume bar (22).
- Nav: over the real map, the speed reads "—" (no vehicle data) and the
  player strip shows beside Places; the truck marker stays clear.
- Cameras: the truck picker, recording card ("Recording is off").
- Settings › Display: Auto offered (power-manager connected), the step bar.
- Settings › System: read under the dashboard's sandbox (User=agl-driver,
  ProtectSystem=strict, ProtectProc=invisible): image "Automotive Grade
  Linux 22.0.1 (vimba)", uptime, CPU 139 °F; `thermal_zone0/type` is
  `cpu-thermal`. Services: vehicle data "link down", the others connected,
  GPS "simulated".

Problems found (fixed and redeployed the same morning; see below):
1. Cameras: "Not a safety system. Always use the mirrors." is cut off
   ("…mirr…") in the panel's wider font.
2. Settings › System: "Software" shows `/etc/f250-release`, the *image's*
   commit (58beac2), while the dashboard running is 81f69e1 (sideloaded).
3. Settings › System: "Data drive: not mounted" while the NVMe is mounted at
   /var/lib/f250/storage: camera-manager reports no drive while recording
   is off (the cameras' saved settings record nothing), and the page read
   that as unmounted.
Also: Display's "Night · never below 10 %" wraps its "%" in this font.

Verdict: partial — the redesigned screens run and lay out on the panel with
the truck settings and no bus; the System page's file reads work under the
sandbox. Not seen: any screen with live vehicle data, peaks, a playing
track, or a route; the Phone screen (not photographed: the owner's
contacts).

Fixed and redeployed (81f69e1 plus the fixes, uncommitted: the dashboard
says "commit 81f69e1 (uncommitted changes)"); `--check` all passed again, no
unit failed. On the panel: the safety line wraps to two lines, whole;
System shows Dashboard (`F250_COMMIT`, set by `make deploy`) apart from
"Image built from 58beac2"; Data drive reads "not reported while recording
is off"; Display's line reads "Night · min 10 %". The System page's label
column got a gap after "Image built from" ran into its value in this font.


Then switched to simulated data at the owner's request (`/etc/default/f250`:
TRANSPORT=sim, TRANSMIT=0, CAN_AUTO_ACTIVE=0, CAN_AUTO_CAPTURE=0, ENABLE=;
backup `f250.pre-sim-20261119`; f250-can-auto and f250-gateway restarted;
can0 stays listen-only). The gateway runs `--transport sim --scenario
drive_cycle`. On the panel at 3d816d2: Home's Gauges button "NORMAL · Trans
139 °F · EOT 200 °F"; Gauges (towing) with markers on the range bars and
this drive's peaks ("max 200 °F" EOT, "min 47.8 V" FICM) [BENCH, simulated
data].

## 2026-11-19 — Faint music during navigation: undervoltage, and the gateway's reverse stream spinning [BENCH]

Hardware: the bench Pi 5 (no fan since 2026-11-15), RaspiAudio 8xOUT, the
owner's phone playing over A2DP. Image 58beac2, dashboard 3d816d2 sideloaded,
simulated vehicle data since 06:20 (entry above).

The owner heard the phone's music go faint, still audible, while a route
was running (around 06:24–06:30).

What it wasn't (PipeWire): the prompts paused and resumed the music as
ADR-0040 decision 16 says (audio-manager: "Pause the phone's music", the
prompt, "Play the phone's music" 1 s after the last one). A 200 ms trace
through one test prompt: the phone→Multimedia role link corked during the
voice and came back; the Multimedia loopback, Speech-High loopback and
phone stream volumes stayed 1.0; the A2DP transport volume stayed 94/127.
60 s from `f250.speakers`' monitor across four route prompts: music at
about −24 dBFS before and after. AGL's config gives Speech-High "cork"
(never "duck") over Multimedia.

What was: `kernel: hwmon hwmon3: Undervoltage detected!` from 06:25:48
(none in the 2 h 25 min before), 1–7 a minute, and the CPU at 84 °C.
vehicle-gateway and camera-manager each used over a full core (`top`: 111%
each; four tokio workers busy). `perf`: the gateway in
`Api::watch_reverse` (a watch notify), camera-manager in
`reverse_link::follow`. With no reverse reader (`Feed::absent`: the
simulator; also the MX+ alone), `changes.changed()` failed, the stream
swapped in `watch::channel(0).1` (its sender dropped at once), so it failed
again at once and the loop sent reverse messages as fast as camera-manager
read them. In CAN mode before 06:20 the reader existed and the gateway was
idle (2.7 s of CPU in 10 min).

Fix: stop waiting on a feed that can't change; the 100 ms ticks go on.
`tests/reverse_api.rs` now also checks that four messages take at least
250 ms (it failed on the old code: "4 messages in 118.875µs: a flood").

After deploying it (06:47): over 3 min, gateway 0.53 s of CPU, camera-
manager 0.13 s, the Pi 98 % idle (load 0.22), CPU 72 °C and falling, no
undervoltage.

Verdict: the spin is fixed [BENCH]. The faint music lines up in time with
the undervoltage, which the spin's load made worse; that it caused the
faint music is likely, not proven (no faint music was heard while
measuring; the owner said it had come back). Still open: the bench Pi's
supply (undervoltage with the cores busy means little margin; the Pi 5
wants 5 V 5 A) and no cooler (84 °C with two cores busy).

## 2026-11-22 — The knob display's board on the Mac: USB, display, touch, knob (ADR-0044) [BENCH]

Hardware: Waveshare ESP32-S3-Knob-Touch-LCD-1.8 (which variant, battery or
not, not recorded), USB-C to USB-A cable into a USB 2.0 hub on the Mac.
Firmware: `firmware/knob-display` 0.2.0 (this commit), arduino-esp32 3.3.11
through pioarduino 55.03.311; flashed from the Mac with PlatformIO.

Result:
    - The first two cables were power-only: the screen lit, nothing
      enumerated with the plug either way (no IOUSB device, no kernel USB
      events). A cable that flashes an ESP32 worked.
    - With the plug one way round the Mac shows Espressif's "USB JTAG/serial
      debug unit" (303a:1001): the S3's own USB. esptool: ESP32-S3 (QFN56)
      rev v0.2, embedded PSRAM 8 MB, 16 MB quad flash, MAC 28:84:85:4b:f0:40.
      The other way round reaches the second ESP32 (not tried yet).
    - The stock S3 flash was read whole (16 MB) and `verify_flash` matched;
      kept on the Mac only, `build/knob/stock-s3-flash-16MB.bin`, SHA-256
      148a0051…c309ae, with a README giving the restore command.
    - With this firmware: `hidutil` and `system_profiler` show "F-250 knob"
      by TruckDashboard (ioreg prints the dash as "_"), with a CDC port
      (`/dev/cu.usbmodem2884854BF0402`) and a HID device. The serial port
      gives the `H1` hello with a good checksum and the model's report.
    - Log: "display on; touch on (10 touches, 0 failed reads); knob on (35
      steps); PSRAM 8388608 bytes".
    - The owner saw the test pattern as drawn: red, green, blue, white in the
      right quadrants (colour order and orientation right), the four grey arc
      tracks and the edge ring.
    - Turning the knob clockwise raised the Mac's volume (HID Volume
      Increment), anticlockwise lowered it.
    - Uploads after the first: the 1200-baud reset on the TinyUSB port works
      (`board_upload.use_1200bps_touch`); the first try sometimes races the
      loader's port, and a second works.

Verdict: works, for what it covers. The display's start-up commands (from
Waveshare's demo), the panel's QSPI framing, touch, the knob's decoding and
direction, PSRAM (`qio_opi`) and the composite USB device all run on the
board. It doesn't prove: the dial's drawing (not written), the knob on the Pi
(audio-manager's evdev reading, `KEY_VOLUMEUP`), knob-link's frames from a
real gateway, the second ESP32's reflash, daylight readability. Swipes
weren't tried. Bench check 25 stays open.

## 2026-11-22 — The knob's dial drawn with LVGL, fed by knob-link on the Mac (ADR-0044 amendment 2) [BENCH]

Hardware: the knob display board as in the entry above, on the Mac.
Firmware: `firmware/knob-display` 0.2.0 (this commit): LVGL 8.4.0, the dial
in `src/DialUi.cpp`, fonts from Montserrat.
Setup: on the Mac, `vehicle-gateway --scenario drive_cycle`, `navigation
--simulate`, `audio-manager --simulate --sim-call-every-s 90`, and
`knob-link --device /dev/cu.usbmodem2884854BF0402` (the real service, not a
test feeder).

Result:
    - knob-link: "dial on /dev/cu.usbmodem…", the dial's hello, and its
      report: config, data, nav, media and call frames counting, 0 bad
      checksums, 0 malformed; "link up, SIMULATED".
    - The owner looked at the screens: the gauges with the simulated values,
      navigation ("No route": no Valhalla on the Mac, so the turn arrow wasn't
      seen), media (the simulated phone's track, its progress, the volume),
      and swiping between them (12 touches counted).
    - First flash of the rotated EOT and EOT − ECT labels: the owner saw no
      text there. LVGL 8.4 draws a transformed widget through an alpha
      layer and won't create one unless LV_COLOR_SCREEN_TRANSP is 1
      (lv_draw_sw_layer.c); it skipped them with a warning nobody logged.
      With it set the owner saw both, turned along their arcs. LVGL's
      warnings now go to the serial log.
    - Gateway stopped: the dial's report went to "no data" and every slot
      stale with its last value and its age (4 s, then 14 s). A dial
      started with no gateway shows "—" for every slot. Gateway restarted:
      back to current values, "link up".
    - The dial's report printed stale as "n" and nothing as "s" (the state
      letters reversed in main.cpp's log line, not on the screen); fixed.

Verdict: works for what was seen. Not seen: the turn arrow (needs a route),
the call screen (the simulated call comes every 90 s; not confirmed by eye),
the NO DATA ring and tag by eye (the log shows the state), alerts (the
simulated values stayed in range). Flashed last and seen by the owner:
swipes going round (last page to first and back) and the slot named
"DELTA". Not on the Pi yet; bench check 25 stays open.

Later the same day, the navigation page: no routing data on the Mac, so a
script wrote knob-link's N1 frames to the dial's port every 250 ms (knob-link
stopped meanwhile): routing, waiting, the 16 turn kinds (start, straight,
slight/normal/sharp right and left, ramps, fork, merge, roundabout, both
U-turns, ferry, destination) with the distance counting down in miles then
feet, and "Arrived". The dial counted every frame (0 bad checksums, 0
malformed), and the owner saw the arrows and the page as drawn. This shows
the dial's drawing, not knob-link's frames from a real Valhalla route.

## 2026-11-22 — The knob board's second ESP32 reflashed: no Bluetooth (ADR-0044 decision 1) [BENCH]

Hardware: the knob display board, USB-C plug turned over (the S3's USB the
other way), into the Mac.
Firmware: `firmware/knob-display` env `esp32-off` 1.0.0 (this commit),
arduino-esp32 3.3.11.

Result:
    - The Mac sees a WCH CH340 (1a86:7523) at /dev/cu.usbserial-2140.
      esptool: ESP32-U4WDH rev v3.1, dual core, 240 MHz, embedded 4 MB flash,
      MAC 58:2a:bd:5e:26:68.
    - Backup: reads at 921600 and 460800 baud failed ("chip stopped
      responding", "serial noise"); at 115200 all 4 MB in 385 s,
      verify-flash digest matched; SHA-256 f890813f…c386c00a. Its strings
      include TAIJI_KNOB_32, TAIJI_KNOB_AUDIO and TAIJI_KNOB_HID. Kept on
      the Mac only, build/knob/, with a restore command.
    - `make knob-esp32-off PORT=/dev/cu.usbserial-2140`: written at 115200,
      hashes verified. After a reset through the CH340: the ROM's boot lines
      and "knob-esp32-off 1.0.0: no Wi-Fi, no Bluetooth; deep sleep, no wake
      source (ADR-0044)".
    - The owner's phone no longer lists TAIJI_KNOB_AUDIO or TAIJI_KNOB_HID.

Verdict: works. The second ESP32 no longer advertises Bluetooth. Not
measured: its current in deep sleep.
Closes: ADR-0044 "to verify" 2.

## 2026-11-22 — Bench check 25 on the Pi: the knob display with the services (ADR-0044) [BENCH]

Hardware: bench Pi 5 (AGL image 58beac2, simulated data: TRANSPORT=sim,
NAV_SIMULATE=1), the knob display board on a Pi USB port, plug the S3's way
round. The owner's phone connected over Bluetooth.
Firmware: `firmware/knob-display` 0.2.0 (1649023).

Result:
    - lsusb: "303a:1001 TruckDashboard F-250 knob"; interfaces "TinyUSB HID"
      (class 3) and "TinyUSB CDC" (2 + 10).
      /dev/serial/by-id/usb-TruckDashboard_F-250_knob_2884854BF040-if01 ->
      ttyACM0. /proc/bus/input/devices: "TruckDashboard F-250 knob",
      event4.
    - audio-manager at start: "volume knob: /dev/input/event4 (TruckDashboard
      F-250 knob): KEY_MUTE, KEY_VOLUMEDOWN, KEY_VOLUMEUP, KEY_PLAYPAUSE".
    - f250-knob-link (systemd): "dial: knob-display 0.2.0"; the dial's
      report: config, data, nav, media, call frames counting, 0 bad
      checksums, 0 malformed; "link up, SIMULATED"; media from the phone
      ("stopped … volume 21/30").
    - libinput-record on event4 while the owner turned 3 clicks clockwise
      and 3 back, then tapped the screen several times: KEY_VOLUMEUP ×3,
      KEY_VOLUMEDOWN ×3 (one press per click), then KEY_PLAYPAUSE ×7, 1-13 s
      apart. audio-manager: "knob: volume 21 (-18 dB)" (back where it
      started) and Pause/Play to the phone 7 times. The dial counted 10
      touches and 6 knob steps (3 touches were not taps).
    - systemctl stop f250-gateway (22 s): the dial's report "no data", each
      slot stale with its last value and age (8 s, then 18 s); started
      again: "link up", current values.
    - systemctl stop f250-navigation (12 s): knob-link "navigation: transport
      error"; the dial "nav: no data" about 4 s after the stop; started
      again: "nav: no route".

Verdict: works. Bench check 25 passes on the Pi except readability in
daylight (needs the truck). Not checked here: the turn arrow from a real
Valhalla route (the bench Pi has no route set), a phone call on the dial
from audio-manager.

## 2026-11-23 — Bench check 26 on the Pi, in part: Mapbox online, Wi-Fi from the dashboard (ADR-0052) [BENCH]

Hardware: bench Pi 5 (AGL image 58beac2, simulated data: TRANSPORT=sim,
NAV_SIMULATE=1), online over Ethernet (connman `State = online`), Wi-Fi off.
Software: `make deploy` of 7bac87e (services and dashboard), the owner's
Mapbox token in `/etc/credstore/mapbox-token` (root, 0600), written over SSH
from the Mac's environment without being printed.

Image 58beac2 predates ADR-0052 and has **no curl** (it has libcurl4 8.19.0
and the CA bundle). The `curl-8.19.0-r0` RPM from the same Yocto build tree
(`tmp/deploy/rpm/aarch64`, built 2026-11-07, sha256 4d11a016…34263) was
installed with `rpm -i`. A new image has curl from `agl-f250-base.inc`.

Result:
    - curl on the Pi: "curl 8.19.0 (aarch64-agl-linux-gnu) libcurl/8.19.0
      OpenSSL/3.5.8"; https://api.mapbox.com/ answers 200.
    - f250-navigation with `ImportCredential=mapbox-token` (systemd 259):
      "online: Mapbox routes (driving-traffic), map (…) and search (country:
      us) while there is a network". With the file moved away it still
      starts: "online: off (no Mapbox token)", Valhalla routing. Put back,
      Mapbox again.
    - Nav screen (screenshots with agl-screenshooter, taps through a uinput
      touchscreen): Mapbox's night map with "Mapbox · © Mapbox ©
      OpenStreetMap". Search "main st": Mapbox's results ("Main Street,
      STREET · Lebanon, Kansas 66952 · 1.0 mi away" first); navigation's log
      shows no fallback, and the offline index on the Pi wasn't opened.
      Route here: "Mapbox route · live traffic", "Not checked for heavy
      vehicles or trailers", the line on the map; audio-manager logged the
      prompt ("saying \"Turn left onto School Avenue.\"", not listened to).
    - Found and fixed (7bac87e): the Nav screen counted the Pi as online
      only with Wi-Fi on and connected, so on Ethernet it would have stayed
      offline; connman's state is the whole Pi's. The screenshots above are
      after the fix.
    - f250-network: "Wi-Fi from connman", no D-Bus policy error. Settings ›
      System: "Wi-Fi off" (`connmanctl technologies`: Powered = False). The
      Wi-Fi page: Wi-Fi on from the dashboard (Powered = True), Scan listed
      the networks around (secured ones with a lock, an open one "Open");
      Wi-Fi off again from the dashboard (Powered = False, as found).
    - `systemd-analyze security`: f250-network 0.4 SAFE, f250-navigation
      1.1 OK.
    - `stage1-setup.sh --check`: all checks passed.

Verdict: works so far. Not checked: joining a network with a passphrase
through the service's agent (the owner's passphrase), a wrong passphrase,
forget, rejoin after reboot, the hotspot going away mid-route (map back
offline, reroute "Offline route").

## 2026-11-23 — Wi-Fi: "Wrong passphrase" for a right one was WPA3 (ADR-0052 decision 12) [BENCH]

Hardware: bench Pi 5 (AGL image 58beac2, kernel 6.18.33-v8-16k, CYW43455
firmware 7.45.265 "CY", `cyfmac43455-sdio-standard.bin`), services at
7bac87e.

Seen by the owner: the hotspot joined from Settings › System › Wi-Fi; the
home networks "DC" and "DC-24" said "Wrong passphrase" with the right one.

Found:
    - wpa_supplicant: `CTRL-EVENT-ASSOC-REJECT bssid=00:00:00:00:00:00
      status_code=16` before any key handshake; connman: `error
      "invalid-key"`. The hotspot: associated, "Key negotiation completed".
    - The routers' RSN over wpa_supplicant's D-Bus: "DC" (5180 and 2462 MHz)
      KeyMgmt `sae` only, PMF required; "DC-24" `wpa-psk` + `sae`, MFPC on,
      MFPR off.
    - A debug log of a join to DC-24 with a dummy passphrase (keys hidden,
      `DebugShowKeys` false): connman's profile offers PSK and SAE, the
      supplicant picks SAE through brcmfmac's external auth
      (`NL80211_CMD_EXTERNAL_AUTH`); the AP's commit came back with status
      0, then sending the confirm failed: `nl80211: Frame command failed:
      ret=-110 (Connection timed out)`, "Authentication … timed out".
    - Raspberry Pi's `/etc/modprobe.d/rpi-brcmfmac.conf` already sets
      `feature_disable=0x282000` (FWSUP, SAE, DUMP_OBSS in this kernel's
      list), not SAE_EXT (bit 25, which the firmware's "sae_ext"/"extsae"
      cap turns on).

Change: `/etc/modprobe.d/zz-f250-brcmfmac.conf` with
`feature_disable=0x2282000` (`modprobe -c` lists it after Raspberry Pi's
line), brcmfmac reloaded.

Result:
    - DC-24 with the dummy passphrase: "available key_mgmt 0x2" (WPA-PSK),
      associated, then "4-Way Handshake failed - pre-shared key may be
      incorrect", WRONG_KEY: the passphrase is now what decides.
    - DC (WPA3 only): "Failed to select authenticated key management
      type"; connman stayed in "association" with no error, and the
      dashboard said "Joining…" until "Didn't connect within 60 s" while
      connman kept trying (stopped with `connmanctl disconnect`). Fixed in
      the network service: the attempt is stopped and the message says a
      WPA3-only network can't be joined.

Verdict: mixed WPA2/WPA3 networks should now join with the right
passphrase; not yet confirmed with the owner's (the owner joins DC-24).
WPA3-only networks can't be joined on this firmware. Confirmed in the next
entry.

## 2026-11-23 — Wi-Fi: the owner's mixed WPA2/WPA3 network joined; the deploy browned out (ADR-0052 decision 12) [BENCH]

Hardware: bench Pi 5 as in the entry above, services at d2ab640 (the
network service stops a join that runs out of time).

Deploy: the first `make deploy` stopped in stage1's "7. Services": the
kernel logged `hwmon hwmon3: Undervoltage detected!` at 23:06:01 UTC and
the Pi went off. Back at 01:00 UTC, ext4 recovered the root file system
("7 orphan inodes deleted"), and `/opt/f250/share/agl/rootfs/etc/modprobe.d/zz-f250-brcmfmac.conf`,
copied 8 minutes before, was empty. A second `make deploy` finished, and
`stage1-setup.sh --check` passed with no warnings. The undervoltage warning
kept coming this boot (450 lines from 01:00:12 on), so the bench supply or
its cable is marginal.

Joins from Settings › System › Wi-Fi, the owner typing the passphrase:
    - DC (WPA3 only), 03:17:12 UTC: "Failed to select authenticated key
      management type" twice, connman in "association", then disconnected
      at 03:18:12: the network service's 60 s limit stopped the attempt.
      The service doesn't log a failed join, so the message the dashboard
      showed isn't in the journal.
    - DC-24 (WPA2/WPA3), 03:24:30 UTC: associated, "Key negotiation
      completed … [PTK=CCMP GTK=CCMP]", `CTRL-EVENT-CONNECTED`; connman
      lists DC-24 `*AR` beside Wired, state ready. The owner saw it connect.

Verdict: a mixed WPA2/WPA3 network joins over WPA2 with the owner's
passphrase through the dashboard's agent. A WPA3-only network is refused
and the attempt ends at 60 s.

## 2026-11-23 — Losing the network mid-route (ADR-0052) [BENCH]

Hardware: bench Pi 5 (AGL image 58beac2, simulated data: TRANSPORT=sim,
NAV_SIMULATE=1), services and dashboard at d2ab640, the owner's Mapbox
token, the offline map and Valhalla tiles on the data drive, no offline
search index. Online over Ethernet and DC-24 (WPA2/WPA3, joined over WPA2).

How: a route to a long-pressed point ("Route here") while online. Then a
script run with `systemd-run` (SSH goes with the network): both of
connman's technologies off (`connmanctl disable wifi`, `disable
ethernet`), as when the truck leaves the hotspot; panel shots at +10 s and
+30 s; a long-press and "Route here" at +36 s; both back on at +81 s;
shots at +15 s and +45 s after. A 15 min `systemd-run` timer would have
turned both back on had the script failed.

Result:
    - Online, 03:31 UTC: Mapbox's night map, "Mapbox route · live traffic",
      4.8 mi, prompts spoken (journal: "voice: Drive south on DD Road for 5
      miles.").
    - Cut, 03:32:39: connman `State = idle` by +10 s. The panel at +10 s:
      the offline Protomaps map ("© OpenStreetMap contributors · Protomaps ·
      data 2026-11-11"), the route line and the guidance card kept, the
      distance counting down (3.7 mi, then 3.4 mi at +30 s), the simulated
      speed shown.
    - "Route here" while offline, 03:33:18: navigation logged "Mapbox
      unreachable: curl: (6) Could not resolve host: api.mapbox.com;
      routing offline", and the card said "Offline route", 3.2 mi; the
      prompt was spoken ("voice: Drive south on DD Road.").
    - Back, 03:34:00: Mapbox's map again by +15 s; the route stayed the
      offline one (a new route would ask Mapbox once the 60 s skip ends).
      No dashboard or network service errors in the journal.

Found:
    - **Wi-Fi didn't rejoin.** At 03:34:00 connman autoconnected DC-24:
      "Associated", then "Authentication with … timed out" 10 s later,
      `error "connect-failed"`, `State = failure`. connman's autoconnect
      skips a service in failure, and nothing tried again: with Ethernet
      off for 60 s (03:35:39), DC-24 stayed `failure`, `State = idle`. After
      `ClearProperty("Error")` on the service (busctl) it went to idle, and
      with Ethernet off again (03:38:29) connman joined it by itself in 3 s
      (`CTRL-EVENT-CONNECTED`, `State = online`). In the truck, one failed
      handshake when the hotspot comes back would leave the Pi offline
      until someone joins by hand. Not fixed yet.
    - The online map is raster, so when the map turns with the heading,
      Mapbox's labels and shields turn with it: driving south, "Lebanon",
      "Esbon" and the route shields were upside down. The offline (vector)
      map keeps its labels upright.
    - The route kept "Mapbox route · live traffic" while offline; the
      traffic is as of when the route was made.
    - The panel's clock shows UTC: the Pi's time zone is "Universal".

Verdict: guidance carries on through losing and regaining the network, the
map switches both ways, and a new route falls back to Valhalla with
"Offline route". Wi-Fi doesn't recover by itself after one failed rejoin.

## 2026-11-23 — Knob firmware 0.3.0: the boot screen and the cover behind the media page, from the Mac (ADR-0044) [BENCH]

Hardware: Waveshare ESP32-S3-Knob-Touch-LCD-1.8 on the Mac's USB (the S3's
side of the plug). The bench Pi was off, so knob-link ran on the Mac.
Image: knob firmware 0.3.0 (this commit); knob-link, vehicle-gateway
(`--scenario drive_cycle`) and audio-manager (`--simulate`) from this
commit, built on the Mac.
Setup: `pio run -e knob -t upload`; then `knob-link --gateway
tcp:127.0.0.1:50251 --audio tcp:127.0.0.1:50254 --navigation "" --device
/dev/cu.usbmodem…`; tracks skipped with audio-manager's `Control(NEXT)`
from a throwaway client.

Result:
    - Boot screen, no knob-link running: the log said "boot head unit
      starting (USB up, port open)" while a terminal read it, and the dial
      drew the spinner (582 flushes in about 10 s). The owner replugged the
      knob with nothing opening the port and saw "F-250", the arc going
      round, HEAD UNIT STARTING, USB lit, LINK and DATA grey, and after 3
      minutes the amber ring and NO DATA FROM THE PI ("Looks right").
    - knob-link started: "boot done" at its first frames.
    - Cover: knob-link logged "cover 1 (image/bmp): 180 x 180, id
      b0519ded"; the dial counted 433 `A1` lines (1 begin + 432 data), 0
      bad checksums, 0 malformed, and "cover: showing b0519ded; 1 shown, 0
      failed". The 15 s repeat (866 `A1` lines by then) was skipped: still
      1 shown. The owner swiped to the media page: the darkened cover
      behind the title and volume, text readable ("Looks right").
    - Next track: "cover 2 … id 5c88270a", dial "showing 5c88270a; 2 shown,
      0 failed". Next again (the simulated third track has no picture):
      "cover: none 00000000": `A1 none` cleared it.

Verdict: works on the Mac with the simulated phone. Not yet on the Pi
(knob-link there is still the previous build); whether the owner's phone
offers cover art over AVRCP is still unverified (ADR-0042).

## 2026-11-23 — Knob 0.3.0 on the bench Pi: the owner's phone's cover, the boot screen, and a knob plugged in after boot (ADR-0044) [BENCH]

Hardware: the knob on the bench Pi's USB; the owner's Z Fold8 connected over
Bluetooth (audio-manager on real Bluetooth; the gateway simulated).
Image: AGL image 58beac2 with knob-link from 6fb9bc7, built for aarch64 in
`f250-arm64-build` (`cargo build --release --locked -p knob-link`) and
copied to /opt/f250/bin (the old one kept as `knob-link.pre-art`; the old
unit as `f250-knob-link.service.pre-art`).

Result:
    - Found first: the knob, plugged in after boot, was refused every 2 s:
      "…F-250_knob…-if01: Operation not permitted". The unit's
      `DeviceAllow=char-ttyACM` is resolved from /proc/devices when the
      service starts (9.1 s), but cdc_acm loaded only when the knob was
      plugged in (63.9 s), so the rule matched nothing. Fixed:
      /etc/modules-load.d/f250-knob.conf loads cdc_acm at boot.
    - The owner's phone offers cover art: knob-link logged "cover 1
      (image/jpeg): 180 x 180, id 1872ca11"; the dial counted 433 `A1`
      lines, 0 bad checksums, "cover: showing 1872ca11; 1 shown, 0 failed".
      The owner saw the track's real cover, darkened, behind the media page
      ("Looks right").
    - Rebooted with the knob plugged in: systemd-modules-load "Inserted
      module 'cdc_acm'" at 4.58 s, knob-link started at 9.16 s and opened the
      dial at 10.36 s; the dial said "boot done" at 16 s, and the cover
      (another track, id 0259c17f) was showing by 26 s, 0 failed. The owner
      saw the boot screen, then the gauges, not the red NO DATA ring.
    - Replugged after boot: "the dial closed the port" at 04:52:40, "dial
      on …" again at 04:52:44, no "Operation not permitted", and the cover
      came back.

Verdict: works on the Pi with the owner's phone. Closes ADR-0042's open
question for this phone: it offers AVRCP cover art. The image recipe picks
up the modules-load file from agl/rootfs; the bench Pi has it installed by
hand until the next image.

## 2026-11-23 — Knob 0.4.0: Answer, Decline and End on the call screen, from the Mac (ADR-0045) [BENCH]

Hardware: the knob on the Mac's USB.
Image: knob firmware 0.4.0 and knob-link from this commit; vehicle-gateway
(`--scenario drive_cycle`) and audio-manager (`--simulate
--sim-call-every-s 15`: a simulated call rings 15 s after start and after
each call) built on the Mac.

Result (knob-link's log, then audio-manager's):
    - Ringing, tap on Answer: "dial says: call tap at 104,274: answer",
      "Answer pressed: Answer(1)", "Answer(1): done"; audio-manager "knob:
      answer call 1", "call 1 …: Active".
    - Tap on End: "call tap at 178,273: end", "HangUp(1): done";
      audio-manager "knob: hang up call 1", "no call any more".
    - Next call, tap on Decline: "call tap at 255,272: decline",
      "HangUp(2): done"; audio-manager "knob: decline call 2".
    - The owner: the buttons look like the canvas's call row and each did
      what it says ("All worked"). The touch coordinates match the drawn
      buttons (centres 128, 180 and 232 on y = 272).

Verdict: works with the simulated phone. knob-link with the buttons is
installed on the bench Pi (05:14); a real call through it is still to do.

## 2026-11-23 — Wi-Fi tried again after connman gives up (ADR-0052 decision 13) [BENCH]

Hardware: bench Pi 5 as in the entry above. Software: the network service
of 212cebb, installed alone (`/opt/f250/bin/network`, sha256 d51a4ec6…a410,
then `systemctl restart f250-network`), because two `make deploy` runs
browned the Pi out in stage1's "7. Services" (below).

Checked first: user f250 may call connman's `ClearProperty("Error")` on a
service (`su -s /bin/sh f250 -c "busctl call … ClearProperty s Error"`).

How: a script under `systemd-run`, Ethernet off in connman (DC-24 the only
network, as in the truck), Wi-Fi off for 3 s and on again 8 times, each
time waiting for DC-24 to be ready or online; Ethernet on at the end.

Result (05:21–05:25 UTC):
    - 6 cycles rejoined in 2–18 s.
    - Cycles 3 and 7: "Authentication with … timed out", connman `error
      "connect-failed"`, DC-24 in failure 12 s in. The network service
      logged "DC-24: connman gave up joining (connect-failed); clearing it
      so connman tries again (next wait 40 s)" 24 s and 21 s after the
      failure, and DC-24 was ready 38 s and 36 s after Wi-Fi came back.
      Before the fix it stayed in failure (entry above).

Also on the bench, not the truck:
    - **Power.** Both `make deploy` runs after the 23:06 brownout went off
      in stage1's "7. Services", which restarts every service and the
      compositor at once: the kernel's "Undervoltage detected!" ends the
      boot that ran 04:43–04:51 UTC, and the boot after it logged 90 in 29
      minutes. The bench supply or its cable doesn't keep up; the Pi 5 wants
      5 V 5 A. ext4 recovered each time.
    - **mDNS name.** With Ethernet and DC-24 on the same LAN, avahi logged
      "Host name conflict, retrying with raspberrypi5-2" when Wi-Fi joined
      (03:24:33), so `raspberrypi5.local` stopped resolving and `make
      deploy`'s ssh waited on it. `systemctl restart avahi-daemon` took
      the name back. The truck has Wi-Fi only.

Verdict: a saved network that connman gives up on is joined again by
itself.

## 2026-11-23 — Spike S4: the knob display's microphone as the call microphone (ADR-0045) [BENCH]

Hardware: the knob (firmware 0.5.0) on the Mac, then on the bench Pi with
a Logitech Webcam C250 (046d:0804) beside it for comparison (the C920 the
Pi's settings named is no longer here). The owner's Z Fold8 for the call.
Image: knob firmware 0.5.0 (this commit); bench Pi as before.

Result:
    - Schematic (Waveshare 4_OTHER.png, 2_ESP32S3-R8.png): MIC1 is an
      MSM261D4030H1CPM PDM MEMS microphone on the **S3**: PDM_MIC_SCK on
      GPIO45, PDM_MIC_DATA on GPIO46, L/R to ground. Not the second ESP32.
    - The S3 as a USB microphone: arduino-esp32 3.3.11's USBAudioCard
      (TinyUSB UAC1, part of the prebuilt core) at 16 kHz, 16-bit, mono, no
      speaker, in the same composite device as the serial port and the HID
      knob. The Mac listed "TinyUSB UAC1" as an audio input with the serial
      port still there; the Pi's PipeWire listed "F-250 knob Mono"
      (alsa_input.usb-TruckDashboard_F-250_knob_2884854BF040-03.mono-fallback).
      knob-link and the HID knob kept working.
    - Raw PDM (I2S PDM RX, 16 kHz): a constant offset of 1303 (-28 dBFS);
      after a DC blocker, a quiet room -75 dBFS RMS and the owner talking at
      arm's length -57 dBFS RMS, -39 peak; 70 046 ms read, 0 not taken. A
      fixed gain of x16 (+24 dB) added.
    - On the Pi, both recorded at once with pw-record (16 kHz mono) while
      the owner talked: knob 35.0 s, loudest 10 % of half-second windows
      -26.0 dBFS, quietest 10 % -49.9 (23.9 dB apart), no zero runs, no
      clipped samples. The C250's stream stopped after 11.4 s: -25.3 and
      -41.5 (16.2 dB apart). The recordings went to the owner to listen to;
      not kept.
    - AUDIO_CALL_MIC set to the knob's node (/etc/default/f250, the old file
      kept as f250.pre-knob-mic), f250-echo-cancel restarted: "echo-cancel:
      WebRTC on alsa_input.usb-TruckDashboard_F-250_knob…". Real calls on
      the Fold8: audio-manager "call audio: f250.call-aec → phone"; the far
      end heard the owner clearly ("Sounded good"). End on the knob hung up
      both calls (knob-link "End pressed: HangUp(1)", "HangUp(1): done";
      audio-manager "knob: hang up call 1", "no call any more"); the calls
      weren't answered from the knob, so Answer on a real call is still to
      see.

Verdict: the knob's microphone works as the call microphone through the
echo canceller, and on the bench it separates speech from the room better
than the C250. Not yet in the truck (road noise, where the knob sits).
Closes: spike S4 (ADR-0045), on the bench.

## 2026-11-24 — Mapbox's vector map on the Pi: labels across tiles, 1x sprites (ADR-0052 decision 6, ADR-0032) [BENCH]

Hardware: bench Pi 5 as in the entries above, on Ethernet; Nav on the
simulated receiver near Lebanon, Kansas, night style. Software: uncommitted
work on 84ef025, built by `make deploy-build`. Only these were installed,
because a full `make deploy` has browned the Pi out:
- `/opt/f250/bin/navigation` (sha256 d8fcf529…4885);
- the dashboard's `lib/libapp.so` (85bba671…0407).

Each was followed by `systemctl restart`.

Copying the whole bundle with `rsync --delete` (the first try) removed the
links that stage1 adds to it, and the dashboard stopped on start ("cannot
open shared object file: libflutter_engine.so"). Restored as stage1 does:
`config.toml`, `data/icudtl.dat` and `lib/libflutter_engine.so`. Copy
`libapp.so` alone.

What was seen on the panel:
- **Vector map, as first built.** Roads, water, town names and route
  shields are drawn by the dashboard and stay upright when the map turns.
  Every US route shield was broken: half a 281 shield beside half of a
  blue one, and a red road-closure sign over half of a 36 shield.
- **Cause: the sprite sheet.** Mapbox's 2x sheet is 4416 × 2172 pixels.
  Cut from that sheet as if it had been shrunk to 4096 wide, the 281 and 36
  shields give exactly the halves seen on the panel. So the Pi's GPU
  evidently holds no more than 4096 pixels, and the engine shrank the sheet.
  The Mac draws the same sheet correctly. **Fix:** navigation now serves
  Mapbox's 1x sheet (2208 wide) to a screen of 1 pixel per logical pixel,
  which the Pi's panel is (`GetMapStyleRequest.pixel_ratio`). After it, the
  281, 36 and K-181 shields were whole on the panel, with the map turned.
- **Labels at tile edges.** Upstream, a label that didn't fit inside its own
  tile was dropped. With labels placed across tiles (ADR-0032, amended
  2026-11-24), Lebanon, Esbon, Salem and the shields near tile edges show.
  Placing labels top layer first at first drew lower layers' icons over
  shields; icons are now collision-checked too.
- **CPU.** The dashboard used 5–12 % of a core following the truck on Nav
  (`top`, 6 samples 2 s apart), against 5–7.5 % before the label change.
- **Power.** No "Undervoltage detected" in the 10 minutes sampled. The
  owner says the supply is a Nintendo Switch adapter. That gives 5 V at
  1.5 A, against the Pi 5's 5 V 5 A; its 15 V output isn't usable by the
  Pi.

Not checked: the offline map on the Pi since the label change, the day
style on the Pi, and the 1x sheet on a 2x screen.

Verdict: Mapbox's vector map works on the bench Pi, with whole and upright
shields and names.

## 2026-11-25 — DCDC-USB's PSW on J2 blocks boot; PSW moves to BCM4 (ADR-0013, H21) [BENCH]

Hardware: the truck Pi 5 board (MAC …ee:7f) with the AGL card, at
192.168.1.190. A mini-box DCDC-USB in AUTOMOTIVE mode with the 5 V jumper
(the timer preset wasn't recorded). VOUT reaches the Pi's USB-C through a
USB-C-to-bare-wire lead, measured at 5.1 V with no load. The owner did
the wiring and the meter work; the journal was read over SSH.

- **PSW on J2 at power-on:** the Pi stayed on its red LED and didn't boot.
  With PSW left off, it booted.
- **PSW connected after boot:** the key-off pulse shut the Pi down (owner,
  after rewiring).
- **The meter's continuity mode** warbled across PSW with the supply
  powered, instead of a steady tone.
- **Voltage:** none on either PSW pin against the DCDC-USB's GND, with
  the supply on and IGN on, PSW disconnected from the Pi (owner). Wiring
  check 2.
- **The Pi's own button:** two presses by the owner, each a clean power-off
  (`journalctl -u f250-power-manager`):

      boot -2   power key on /dev/input/event9 at 34.3 s after boot (about 19:58:58 UTC)
                power off: power key after the boot window
      boot -1   power key on /dev/input/event9 at 114.7 s after boot (20:09:41 UTC)
                power off: power key after the boot window

  event9 is `pwr_button`. Wiring check 3.
- **Journal:** the system journal for three earlier boots (19:51–19:56 UTC)
  is missing; only per-user entries remain, and the journal folder holds one
  damaged (`~`) file. Power was most likely cut while it was being written.

The manuals say the supply pulses PSW at ignition on as well as after
OFFDELAY (QIG p. 3). J2 goes to the Pi's power chip, which acts before Linux
runs, so the boot window can't ignore that first pulse. The supply can't be
set to skip it: SCRIPT mode is timed only (USB manual p. 7).

Verdict: PSW doesn't work on J2. The owner chose BCM4 through 1 kΩ, with no
optocoupler, since PSW drives no voltage
([ADR-0013 amendment](../architecture/adr/0013-dcdc-usb-power-supply.md#amendment-psw-on-a-gpio-not-j2-owner-2026-11-25),
[wiring](../wiring/power-and-inputs.md#psw-on-a-gpio)). Not yet done:
- the pulse on a pulled-up line (wiring check 2b);
- the `PSW` gpio-key line on the Pi;
- a full key cycle on BCM4.

Later the same day, the PSW line was added to the Pi's `/boot/config.txt`
(backup `config.txt.pre-psw-20261125`), and the Pi was rebooted. Nothing was
wired to BCM4 yet.
- `/sys/kernel/debug/gpio`: `gpio-4 (GPIO4 |PSW) in hi ACTIVE LOW`, so the
  pull-up holds it high.
- `/proc/bus/input/devices`: the kernel names the device `button@4`
  (event4), not after the label.
- power-manager: "reading the power key on /dev/input/event4", alongside
  `pwr_button` (now event10) and the HDMI CEC inputs.

## 2026-11-25 — PSW on BCM4 shuts the Pi down; the GNSS receiver on the Pi (ADR-0013, ADR-0049) [BENCH]

Hardware as in the entry above. The owner wired PSW through 1 kΩ to BCM4
(pin 7), with its ground to pin 9, and reported "it works". The journal was
read over SSH. Times are UTC.

**PSW on BCM4.** Three boots in a row came up with PSW connected (boots -2,
-1 and 0 at the time of reading). In two of them, power-manager saw the PSW
device (event4, `button@4`) and powered off cleanly:

    boot -2   22:08:44 boot window over
              22:09:11 power key on /dev/input/event4 at 57.2 s after boot
              22:09:11 power off: power key after the boot window
    boot -1   22:11:10 boot window over
              22:11:37 power key on /dev/input/event4 at 57.2 s after boot
              22:11:37 power off: power key after the boot window

- Both pulses came **57.2 s after the kernel started**, to the tenth of a
  second. The owner disconnected ACC early in each boot, and the supply
  didn't register it right away. So the off-delay seems to count from a
  fixed point near power-on, not from the moment ACC was pulled. Whether the
  supply ignores IGN for a while after power-on isn't documented. The timer
  preset wasn't recorded.
- Each test ended with a full power-off by the owner. That explains the next
  boot 42 s after boot -1 powered off, sooner than HARDOFF would have cut it.
  HARDOFF itself wasn't timed.
- Check 2b (the pulse on a pulled-up line) wasn't reported before wiring.

Verdict: the PSW pulse on BCM4 shuts the Pi down, and the ON pulse no longer
stops it booting. Still to time with ACC pulled well after boot:
- OFFDELAY from the moment ACC goes off;
- HARDOFF after the pulse;
- what happens when ACC returns during HARDOFF (H23).

**GNSS receiver.**
- **USB:** `1546:01a7 U-Blox AG [u-blox 7]`, at
  `/dev/serial/by-id/usb-u-blox_AG_-_www.u-blox.com_u-blox_7_-_GPS_GNSS_Receiver-if00`
  (`/dev/ttyACM0`).
- **gpsd 3.27.5:** driver `u-blox`, and the device was activated by itself
  (`USBAUTO`).
- **Fix within a minute of boot:** a 3D fix, 11 satellites used, HDOP 0.96,
  eph 18 m, and gpsd's time agreed with the network-synced clock. Where the
  antenna sat wasn't recorded.
- **navigation:** `/etc/default/f250` had `NAV_SIMULATE=1` from before a
  receiver was fitted. It is now set to 0 (backup `f250.pre-gps-20261125`),
  and navigation restarted: "position from gpsd at 127.0.0.1:2947", then
  "Fix3d, current (gpsd 3.27.5: /dev/ttyACM0)".
- **power-manager's day/night:** "following navigation's positions".
- **gps-clock:** "network time keeps the clock: nothing to do". The Pi was on
  the network, so a clock step from GPS wasn't exercised. The boot clock
  still starts at 2026-10-27 before network time.

Not checked: the dashboard's Nav screen with the real position (no
screenshot taken); gps-clock without a network; whether this is the planned
G-Mouse or a clone (H11; gpsd's `u-blox` driver suggests the receiver
answers u-blox's own protocol, which doesn't settle it).

**Timer preset 5 s / 60 s.** Later the same day, the owner set the jumpers to
the 5 s / 60 s preset. With ACC pulled after boot, the owner timed the pulse at
about 5 s after ACC off, and the 5 V cut about 60 s after the pulse.

    boot -1   22:24:47 power key on /dev/input/event4 at 745.1 s after boot
              22:24:47 power off: power key after the boot window
              22:24:50 journal stopped

From the pulse to a halted Pi took about 3 s, well inside the 60 s
HARDOFF. Still open:
- the boot window (`BOOT_KEY_IGNORE_S=30`) is longer than OFFDELAY, so a
  key-off within about 25 s of key-on is ignored, and the Pi is cut 60 s
  later without a clean shutdown;
- whether ACC drops for more than 5 s while cranking (H22).

**Boot window 30 s → 3 s.** Lowered so it is shorter than the 5 s OFFDELAY
(owner). On the Pi: `/etc/default/f250` (backup
`f250.pre-window-20261125`), then a restart of power-manager:
"presses before 3s are ignored", followed by "boot window over" straight
away. The repo default is also 3 now.

After the restart, power-manager also read event14, the knob display
("TruckDashboard F-250 knob", USB). Its key bitmap has `KEY_POWER` because
the Arduino `USBHIDConsumerControl` descriptor declares the whole
consumer-usage range. The knob's firmware sends only volume up/down and
play/pause (`firmware/knob-display/src/main.cpp`), so it can't send power.
The phone's AVRCP device has no `KEY_POWER` and isn't read.

## 2026-11-29 — H.264 front and AHD rear cameras at 1080p, full-width camera mode, tap to close [BENCH]

The AGL card on the bench board (192.168.1.190), image `58beac2`, with
this day's services and dashboard (`make deploy`) and FFmpeg's H.264
decoder installed by hand (`rpm -i`, below). No truck, no CAN adapter.

**The cameras.**

- **Front: "HD USB Camera", `32e4:2210`** (`USB Cam Manufacturer`), UVC on
  the Pi's port `xhci-hcd.1` 2. MJPEG, YUYV and **H.264**, each 640×360 to
  1920×1080 at 30, 20 or 15 fps. 1080p30 H.264: Baseline profile, level
  5.1, Annex B with SPS/PPS in the stream, a keyframe every 60 frames (2 s),
  about 3.2 Mbit/s streamed and 2.3 Mbit/s recorded in a dim room
  (17.3 MB/min). Its 640×480 mode crops the sides of the 16:9 picture
  (frames compared side by side); 1080p shows all of it.
- **Rear: an AHD 1080p camera through a 1080p AHD-to-USB adapter,
  MACROSILICON `ff02:afa1` ("AFN_CAP")**, UVC on port `xhci-hcd.0` 2.
  MJPEG 640×480 to 1920×1080 (30 fps at 1080p, up to 60 at 720p and
  below) and YUYV (5 fps at 1080p); **no H.264**. The camera draws its own
  parking lines. At 1080p the picture has more detail than 640×480 scaled
  up (the same region compared at full size), so the adapter passes real
  AHD 1080p. MJPEG 1080p30 recorded at **493 MB per minute (66 Mbit/s,
  about 30 GB an hour)**; its controls are brightness, contrast, saturation
  and hue only, no JPEG quality.

**FFmpeg's H.264 decoder on the image.** The image had no `h264parse` and
no H.264 decoder. `gstreamer1.0-libav` and `ffmpeg` carry
`LICENSE_FLAGS = "commercial"`, accepted for those two recipes only
(`agl-build.sh`), as `meta-agl-ic-container` does. Built in the VM (`bitbake
gstreamer1.0-libav gstreamer1.0-plugins-bad`, 5 min from sstate) and
installed with `rpm -i` after `rpm -i --test`: `gstreamer1.0-libav`,
`gstreamer1.0-plugins-bad-videoparsersbad`, `libgstcodecparsers-1.0-0`,
`libavcodec62`, `libavformat62`, `libavfilter11`, `libavutil60`,
`libswresample6`, `libswscale9` and `libtheora` (which `libavcodec62`
needs). `h264parse` and `avdec_h264` then load. The image recipe has them
from now on: `make agl-build` on 47eeb90 (3 min, all from sstate) put the
same packages in both images, `build/agl/agl-f250-22.0.1-47eeb90.wic` and
`agl-f250-release-22.0.1-47eeb90.wic` (their manifests list
`gstreamer1.0-libav` and `videoparsersbad` 1.28.5 and FFmpeg 8.0.3's
libraries). Neither image is flashed yet.

**Settings** (`/etc/default/f250`, backup `f250.pre-h264-20261129`;
per-camera caps are new in camera-manager, `--camera-caps`):

    CAMERA_CAPS_FRONT=video/x-h264,width=1920,height=1080,framerate=30/1 ! h264parse ! avdec_h264
    CAMERA_CAPS_REAR=image/jpeg,width=1920,height=1080,framerate=30/1 ! jpegdec

**Showing them** (camera-manager's log, `top`):

| | First frame, nothing recording | First frame while recording | camera-manager CPU while shown |
|---|---|---|---|
| Front, H.264 1080p30, `avdec_h264` | 397 ms | 172, 840, 1518 ms (waits for the next keyframe, ≤ 2 s) | ~16 % of one core |
| Rear, MJPEG 1080p30, `jpegdec` | 273 ms | 27, 41, 44 ms | ~33 % of one core |

Recording front and rear with neither shown: camera-manager ~2 % of one
core. Load average 1.1 with the front shown; SoC 57 °C (no fan).

**Recordings** (recording turned on for the test in the camera settings,
then put back to off as the owner had it): one-minute segments in both
folders. The front segment (H.264 as it came): 58.0 s, 1,740 frames at
30 fps, 29 keyframes; ffmpeg decodes it all. Its first two packets are the
camera's SPS and PPS alone (33 and 1,052 bytes), which ffmpeg reports as
"missing picture" and skips. The rear segment: MJPEG 1920×1080 at 30 fps.
The test segments (~1 GB) are left on the drive for retention.

**Full-width camera mode** (ADR-0009 amendment, owner 2026-11-29): the
activation area is now x 0, y 44, 800×435, and **agl-compositor honours it
at x 0** (screenshots). Both cameras' 16:9 pictures show whole at x 13–785,
y 44–478 (773×435), with bars at the sides, below the alert bar. Nothing
cropped.

**Tap to close** (`services/camera-manager/src/touch.rs`): camera-manager
finds the panel, `/dev/input/event11` "10-0038 generic ft5x06 (00)"
(`BTN_TOUCH`, `INPUT_PROP_DIRECT`), from inside its sandbox
(`SupplementaryGroups=input`, `DeviceAllow=char-input r`). Taps from a
uinput virtual touchscreen (800×480, `INPUT_PROP_DIRECT`):

- On the front camera's picture at (400, 260) and (600, 300): closed,
  "switch: press (from touch)".
- On the Cameras screen's Front button: the front camera opened and
  **stayed open** (the touch went down before the camera showed).

Not checked: a finger on the real panel (the virtual device goes the same
way through the compositor and the reader), reverse from the truck's 230
frame (no CAN adapter on the bench), and the H.264 image build itself.

## 2026-11-29 — Boot time: `quiet`, U-Boot, the SD card [BENCH]

The AGL card on the bench Pi (images of `47eeb90`'s software, recording off,
both cameras and the NVMe plugged in). Each figure is from one boot,
measured with `systemd-analyze` and the boot's journal; "dashboard" is
flutter-auto's first accessibility tree, just after its first frame. "Before
Linux" is the previous boot's last journal entry to this kernel's start
(clock-synced), so it holds the end of shutdown as well as the bootloader.

| Boot | Before Linux | Units start | Compositor ready | Dashboard |
|---|---|---|---|---|
| As it was (a power-on, then a reboot) | — / 9.4 s | 4.5 / 4.6 s | 11.8 / 12.0 s | 13.3 / 13.3 s |
| `quiet` added to `cmdline.txt` (two reboots) | 9.4 / 9.0 s | 2.1 / 2.1 s | 7.9 / 7.6 s | 9.9 / 8.8 s |
| `quiet`, and the firmware starts `Image` itself (`tryboot`, no U-Boot) | 8.6 s | 2.1 s | 7.3 s | 8.6 s |

- **The console was the biggest cost.** `console=serial0,115200` without
  `quiet`: every kernel and systemd status line goes out the serial port,
  and from 2.4 s to 4.5 s systemd logged one line about every 40 ms.
  `quiet` brought the dashboard 3.4–4.5 s sooner. Left on the bench card
  (backup `/boot/cmdline.txt.pre-quiet-20261129`); the image doesn't have it.
- **U-Boot costs about 0.8 s** (one boot). `/boot/tryboot.txt` is
  `config.txt` plus `kernel=Image`; `systemctl reboot
  --reboot-argument="0 tryboot"` booted it once (`chosen/bootloader/tryboot`
  1), and every later boot uses `config.txt` again. So the Pi 5 firmware
  boots AGL's kernel without U-Boot, which is what booting from NVMe needs
  ([NVMe on the Pi 5](compatibility-matrix.md#nvme-on-the-pi-5-agl-2201)).
  `tryboot.txt` is left on the card.
- **The bootloader's own time isn't known.** 8.6–9.4 s from the last journal
  entry to the kernel includes the end of shutdown (unmount, sync); a ping
  trace can't split them (the network stops 1.2 s before the journal does).
  Needs a stopwatch on a power-on or the bootloader's UART log
  (`BOOT_UART=1` is set). EEPROM config, from the `rmem4` nvmem device:
  `BOOT_UART=1`, `POWER_OFF_ON_HALT=0`, `BOOT_ORDER=0xf461` (SD first),
  `PSU_MAX_CURRENT=5000`. U-Boot: `bootdelay=-2`, `boot_targets=mmc usb pxe
  dhcp`.
- **The SD card is busy all through the boot.** 79 s after a `quiet` boot,
  `mmcblk0` had served 294 MB with 35.8 s of summed read time; `nvme0n1`
  242 MB in 2.1 s. `dd` with `iflag=direct`: the card (7.3 GB "USDU1",
  SDR104) 92 MB/s at 4 MiB and 10 MB/s at 4 KiB; the NVMe 440 MB/s and
  186 MB/s. The largest reader at boot: `tts` (piper, 107 MB resident),
  started alongside the dashboard. Not measured: the boot with the root
  filesystem on the NVMe.
- **No boot splash.** `psplash-start.service` is skipped
  (`ConditionFileIsExecutable=/usr/bin/psplash`): the image's `psplash`
  package has only `psplash-systemd` and `psplash-write`, so the screen
  stays dark until the compositor.

## 2026-11-29 — `quiet`, no U-Boot, the splash and the voice on demand, from the 4963644 build [BENCH]

ADR-0053 on the same AGL card. `make agl-build` on `4963644` (3 min). The
built image's boot partition, mounted read-only in the VM, has
`kernel_2712.img` byte-identical to `Image` (Linux 6.18.33-v8-16k, the same
build as on the card) and no `u-boot.bin`, `boot.scr` or separate `Image`.
Its `cmdline.txt` ends in `quiet logo.nologo vt.global_cursor_default=0`,
its `config.txt` is identical to the card's, and its manifest has
`psplash-f250` and no `psplash-portrait-config`. The card wasn't reflashed.
These went on by hand:

- `/boot`: `kernel_2712.img` and `cmdline.txt` from the build. Backups:
  `/var/lib/f250-boot-backup-20261129.tar` (the whole partition),
  `/boot/kernel_2712.img.u-boot`, `/boot/cmdline.txt.pre-4963644`. `Image`
  and `boot.scr` are still on the card, unused.
- `f250-services` 4963644 (`rpm -U`; it installs only under `/opt/f250`) and
  `psplash-f250` (`/usr/bin/psplash` → `psplash-f250` through
  update-alternatives); `psplash-portrait-config` removed.
- From the repository: `f250-tts.path`, `f250-tts.service`,
  `f250-audio-manager.service` and `audio-start`. The old ones are in
  `/var/lib/f250-units-backup-20261129/`. `/etc/default/f250` is unchanged.

| Boot (reboots) | Before Linux | Units start | Compositor ready | Dashboard |
|---|---|---|---|---|
| Before `quiet` (from the entry above) | 9.4 s | 4.5–4.6 s | 11.8–12.0 s | 13.3 s |
| 4963644: `quiet`, no U-Boot | 9.0 / 8.3 s | 2.1 / 2.1 s | 6.9 / 6.8 s | 8.6 / 9.6 s |

- **No U-Boot works.** `systemd-analyze`: 0.82 s kernel + 6.8–7.1 s
  userspace. `chosen/bootloader/tryboot` 0, so it was a normal boot from
  `config.txt`. Compared with `quiet` alone, the gain is inside the
  variation of two boots: the dashboard at 8.6–9.6 s against 8.8–9.9 s.
- **The splash runs.** `psplash-start@fb0.service` started at 2.8–3.3 s
  ("warning: FBIOPUT_VSCREENINFO failed, double buffering disabled"), and
  psplash-systemd quit it at 7.7–8.7 s, when systemd reached its target.
  No crash on these two boots. AGL's "crash on first boot" can only show
  on a freshly flashed card. psplash run by hand (`-n`, no VT switch) and
  `/dev/fb0` read back gave the 800×480 image, unrotated. **Not seen on the
  panel yet:** the owner hasn't watched a boot.
- **The voice waits for a destination.** After boot, `f250-tts.service` was
  inactive, `f250-tts.path` active, and `/run/f250-tts` absent. A
  `SetDestination` through navigation's socket at 49.04 s, in order:
  navigation "asked audio-manager to get ready", audio-manager "voice
  wanted" and "woken (/run/f250-audio/voice-wanted)", systemd "Started F-250
  voice" at 49.05 s, then "Piper 1.8.0 … loaded in 2260 ms" at 51.37 s. The
  route was then cleared and its entry in the recent destinations deleted.
  No prompt was spoken in this test; that path is unchanged.
- Used memory after boot: 500 MB, without the voice (it holds about 107 MB
  once loaded).

## 2026-11-30 — The splash on the panel; the voice from the Navigation screen and resuming a route, from the d41848c build [BENCH]

Same AGL card and board (192.168.1.190), no truck bus, no GPS receiver.

- **The splash shows on the panel** (owner, 2026-11-30: "The boot splash
  shows."). It was only read back from `/dev/fb0` before.
- `make agl-build` on `d41848c` (the tree's uncommitted files allowed, not
  built in). `f250-services` and `f250-dashboard` d41848c installed by hand
  with `rpm -U --oldpackage` (rpm compares the hashes as versions). Before:
  `f250-services` 4963644 and a hand-copied dashboard, kept in
  `/var/lib/f250-staging-d41848c/` (`opt-f250-bin-before.tar`,
  `dashboard-before.tar`). The dashboard's `config.toml` was the same in both.
  navigation, the dashboard and audio-manager restarted.
- **The voice loads when Navigation is first shown (ADR-0053).** Voice not
  loaded, no wake file. Nav tapped on Home (a uinput touchscreen):
  audio-manager "dashboard: voice wanted" about 0.25 s after the touch,
  systemd "Started F-250 voice", Piper loaded 2.3 s later. No destination.
- **Resuming a route after a restart (ADR-0054).** A destination set through
  navigation's socket ("Test: Smith Center", 39.7792, -98.7851): `route.json`
  written on the data drive with it; guidance ROUTING, "Waiting for a current
  position", no offer. Rebooted: navigation logged "offering the destination
  Test: Smith Center, set 0 min ago", and Home showed "Resume the route to
  Test: Smith Center?" with "bench test · set at 3:50 AM", Resume and ✕, over
  the bottom row of tiles. Resume set the destination again (guidance ROUTING
  with its name, `route.json` rewritten), opened the Navigation screen and
  loaded the voice. Rebooted with the route still on: offered again; ✕
  removed the bar and `route.json`, and the Nav tile read "No route". The
  test destination was deleted from the recent destinations afterwards.
- "Set at" and the status bar's clock are both UTC here: the card has no
  local time zone set (3:50 AM was 8:50 PM on the Mac's clock, UTC−7). Not changed.
- Not tested: arriving (no GPS), a real power cut instead of a reboot, the
  24 h limit on the Pi.

## 2026-11-30 — The bench Pi's time zone: America/Boise [BENCH]

The card was on `Universal`, so the dashboard's clock and "set at" showed
UTC (owner: set it). `timedatectl set-timezone America/Boise`, `/etc/timezone`
rewritten to match, the dashboard restarted: the status bar read 8:54 PM
(`timedatectl`: 20:54 MST, RTC 03:54 UTC). Backups:
`/etc/timezone.pre-boise-20261130`, `/etc/localtime.pre-boise-20261130.link`.
Images built from now on carry it (`DEFAULT_TIMEZONE`, `F250_TIMEZONE` in
`agl-build.sh`).

## 2026-11-30 — The clock's time zone from the position, with a stand-in for gpsd [BENCH]

ADR-0055 on the same AGL card and board, with no GPS receiver.
`f250-services` and `f250-dashboard` 946fbfd installed by hand (`rpm -U
--oldpackage`). Backups of the previous binaries, dashboard, `/etc/default/f250`
and power-manager's location are in `/var/lib/f250-staging-946fbfd/before.tar`.
navigation read a stand-in for gpsd instead of the receiver: a Python script
on 127.0.0.1:2948 sending gpsd's JSON (VERSION, DEVICES, a 2D TPV once a
second at a position read from a file, without a time, so gps-clock had
nothing to use). It ran as a transient unit, with `NAV_GPSD=127.0.0.1:2948`.

- **The first fix sets the zone at once.** In Kansas (39.78, −98.79):
  navigation logged "time zone: America/Chicago from the position (was
  none)", and the status bar read 10:33 PM while the Pi's clock read 21:33
  MST.
- **A new zone waits for the hold.** The position moved to Boise at
  21:33:19. At 30 s the clock still read 10:33 PM; at 21:34:20 (61 s)
  navigation took America/Boise and the clock read 9:34 PM. `timezone.json`
  then held America/Boise.
- **Kept across a restart.** With the stand-in reporting no fix, navigation
  restarted with "America/Boise from before this start", and Settings ›
  Display read "Time zone: America/Boise (MST) · last GPS position", on one
  line at the panel's font.
- power-manager took the stand-in's position as GPS (its "Location: GPS"),
  and rewrote its saved location. Restored afterwards from the backup, with
  `/etc/default/f250`; the stand-in stopped, `timezone.json` removed, and
  navigation, power-manager and the dashboard restarted. The bench Pi's
  clock is on the image's America/Boise again until a receiver has a fix.
- Not tested: a real receiver, a drive across a zone line, the lite data's
  error near a border.

## 2026-12-03 — `make update` and `f250-backup` on the bench Pi (ADR-0056 part 1) [BENCH]

Hardware: Pi 5 (board …ee:7f) with the 7" DSI panel, NVMe data drive
(`DATA_DRIVE=1`, `/dev/nvme0n1p1` at `/var/lib/f250/storage`); on Wi-Fi at
192.168.1.190 (`raspberrypi5.local`; the saved host key for that address is
the Pi OS card's, so the name was used).
Image: development image 58beac2, with services and dashboard 946fbfd
installed by hand before this; then packages from `07ed300` (build 370) and
`b0ee453` (build 371) by `make update`.
Setup: the bench's live CAN settings in `/etc/default/f250` (adapter not
plugged in), real GPS, the cameras' caps lines.

Result:

- **Versions.** `rpm -U --test` took `0.1.370+git0+07ed300767` as newer than
  the installed `0.1+git0+946fbfd313` and `0.1+git0+58beac2961`, with no
  `--oldpackage`; 371 over 370 likewise.
- **Settings replaced by the first update (found, fixed).** Build 370's
  `rpm -U` printed `warning: /etc/default/f250 saved as
  /etc/default/f250.rpmsave` and installed the defaults: Yocto's
  `package_rpm.bbclass` writes `CONFFILES` as plain `%config` (`rpm -q
  --qf '[%{FILEFLAGS:fflags} %{FILENAMES}\n]'` shows `c`, no `n`). The
  services restarted on the defaults; the bench settings were copied back
  from `.rpmsave` (identical to a tar taken before, `cmp`) and the services
  restarted again, within about a minute. Fixed in `b0ee453`: `f250-system`'s
  `%pre` copies the file aside and `%post` puts it back with the defaults as
  `.rpmnew`; `make update` also puts it back after rpm.
- **371 over 370:** `/etc/default/f250`'s sha256 the same before and after;
  the leftover `.rpmsave` (identical) removed by the new `%post`; no
  `.rpmnew` (the defaults didn't change between the builds). The swap
  itself, run on the Pi with the installed package's `%pre`/`%post`
  (`rpm -q --qf %{PREIN}`) against a scratch root: settings kept, defaults
  in `.rpmnew`.
- `make update` restarted 14 running `f250-*` services and started
  `f250-backup.timer`; no `f250-*` unit failed after either update.
- **Backup.** The timer's first run (sandboxed service): `saved
  20261203T201311Z-daily (273 paths, 2036 KiB)`, with the bench settings,
  the root-only SSH host key (0600) and `/var/lib/bluetooth` (0700). 226 of
  the 273 paths were flutter-auto's Skia shader cache
  (`.flutter-auto/flutter_engine/<engine>/skia/`); left out from `b0ee453`:
  the next daily run saved 132 KiB, no `flutter_engine` path. `make update`
  saved `…-update` before installing.
- **Restore across a reboot.** A marker line appended to
  `/etc/default/f250` and `/var/lib/f250-power/display` set to 0644, then
  `f250-backup restore 20261203T201311Z-daily --yes`: staged, rebooted;
  `f250-backup-restore.service` ran at 3.2 s and finished at 4.3 s
  (`restored the settings from 20261203T201311Z-daily`), before the head
  unit's services. Marker gone, mode 660 `f250:f250` again, `pending/` gone,
  `adopted` written; gateway, dashboard, camera-manager and navigation
  active, no failed unit.

Verdict: works — updating without reflashing, the version order, the
settings kept across an rpm upgrade, the daily and pre-update backups, and a
restore applied early in the boot, on one Pi on bench power. Not tested: an
update in the truck (Wi-Fi in the driveway, ignition), a power cut during an
update, a restore onto a freshly flashed card (other user IDs), the release
image's rpm (built, not flashed).
Backups of the Pi before this: `/var/lib/f250-staging-07ed300/before.tar`
(`/etc/default`, `/etc/systemd/system`, `/opt/f250`).

## 2026-12-03 — Re-encoding the rear camera's MJPEG to H.264 with x264 (ADR-0027) [BENCH]

The AGL card in the bench board (192.168.1.190), development image with
this day's updates, the dashboard, gateway and camera-manager running
(camera-manager idle: recording off, no camera shown). `x264enc`
(`gstreamer1.0-plugins-ugly-x264` and `libx264-165`, built in the VM from
8169f9c's bbappend) installed by hand with `rpm -i`. The rear camera
(AHD 1080p through the MACROSILICON adapter, `/dev/video0`) looked at a lit
room: mostly still, the window bright. **No fan** on this board.

Run with `agl/scripts/x264-bench.sh` from the Mac (`ssh root@… 'bash -s' <
…`): each case records 60 s, CPU counted after a 5 s warm-up. x264: CRF 23
(`pass=qual quantizer=23`), a keyframe every 30 frames, no tune. jpegdec's
output was I420, so no conversion. Every case wrote 30 fps: no frame
dropped by the encoder's leaky queue.

**x264enc's `bitrate` caps constant quality.** The first run gave 2.1
Mbit/s for every preset and size: the file's x264 header said `crf=23.0
vbv_maxrate=2048`. x264enc's `bitrate` (default 2048 kbit/s) is the VBV
ceiling in `pass=qual` too. The script now sets it (`MAXRATE`, 25000 by
default) and the cases were run again.

| Case (1080p30 unless noted) | Ceiling, Mbit/s | GStreamer process, % of one core | Whole Pi, % of 4 cores | Mbit/s | GB an hour | SoC max °C |
|---|---|---|---|---|---|---|
| MJPEG as it comes | — | 1 | 2 | 68.2 | 30.7 | 57.9 |
| ultrafast | 2 (x264enc's default) | 85 | 24 | 2.1 | 0.93 | 60.6 |
| ultrafast | 4 | 88 | 24 | 4.0 | 1.81 | 71.0 |
| ultrafast | 8 | 90 | 25 | 8.1 | 3.63 | 72.2 |
| ultrafast | 25 (CRF decides) | 108 | 30 | 23.7 | 10.7 | 67.2 |
| superfast | 25 | 207 | 54 | 18.7 | 8.40 | 72.7 |
| veryfast | 25 | 365 | 93 | 17.4 | 7.81 | 82.6 |
| ultrafast, 720p30 (the camera's mode) | 25 | 60 | 17 | 15.8 | 7.10 | 73.2 |
| ultrafast with a display branch | 25 | 111 | 29 | 24.6 | 11.1 | 73.2 |

With the 2 Mbit/s ceiling: superfast 124 %, veryfast 181 %, 720p 46 %,
ultrafast with the display branch 85 % (all ~2.1 Mbit/s).

- The process figures include `jpegdec` (about 33–42 % of one core,
  2026-11-10 and 2026-11-29).
- **The view isn't slowed:** the display branch (one jpegdec feeding both,
  fpsdisplaysink into fakesink) averaged 29.95 fps while ultrafast encoded.
  The compositor's share of showing it isn't in these numbers.
- **Heat:** the cases ran one after another with 20 s between, so each
  started warmer (55 → 70 °C); compare the temperatures loosely. veryfast
  reached 82.6 °C. The lowest clock seen was the idle governor's 1.5 GHz;
  during veryfast it stayed at 2.4 GHz, so no throttling showed in that
  minute.
- **Picture** (the last frame of each file, a 480×320 crop at full size,
  compared side by side): the 2 Mbit/s ceiling smears and blocks the flat
  wall; 4 Mbit/s still blocks it; 8 Mbit/s and the uncapped files look
  close to the MJPEG. This camera's picture is grainy, which is why CRF 23
  needs 17–24 Mbit/s.
- Memory: 574 MB used of 8 GB during the runs.

Not measured: a moving scene (driving gives the encoder more to do and
makes a ceiling bite harder), the truck cab's heat, the fan, both cameras
recording at once, and camera-manager doing it (it has no re-encode option
yet; this was gst-launch beside it). The recordings were deleted
afterwards; the x264 packages stay installed.

Verdict: re-encoding the rear camera live fits. ultrafast at 1080p30 with
an 8 Mbit/s ceiling costs about 0.9 of a core (a quarter of the Pi) and
records 3.6 GB an hour instead of 30.7, with a picture close to the MJPEG
on a still scene. The slower presets cost two to four times the CPU for
smaller files at the same CRF, and veryfast took the whole Pi.

## 2026-12-03 — The time stamp as a subtitle track in both cameras' recordings (ADR-0027) [BENCH]

The bench board's AGL card as in the entry before, with a camera-manager
built from this day's working tree (`stamp.rs`, the subtitle track) copied
over `/opt/f250/bin/camera-manager` for the test, and recording turned on
for both cameras in `/var/lib/f250-camera/settings`. Both were put back
afterwards (the original binary, `record=` empty).

- **First try: no recording at all.** The image has no `appsrc`
  (gst-plugins-base's app plugin), and camera-manager then refused to
  record: "front camera not recording: GStreamer has no appsrc", retried
  every 10 s. Fixed in camera-manager (it records video only and says so)
  and in the image recipe (`gstreamer1.0-plugins-base-app`). Installed on
  the Pi with `rpm -i` from the VM's deploy/rpm:
  `gstreamer1.0-plugins-base-app` and `libgstapp-1.0-0` 1.28.5.
- **Second try**, run 8, clock trusted, both cameras at 1080p30:

      front  b00008-s000001-20261203T214459Z.mkv  43.7 MB, 1,800 frames
             subtitle 6,900 bytes: 300 lines, 2026-12-03 21:44:57 UTC
             ... 21:45:56 UTC
      rear   b00008-s000001-20261203T214459Z.mkv  426.6 MB, 1,800 frames
             subtitle 6,900 bytes: 300 lines, 21:44:59 ... 21:45:58 UTC
      camera-manager, recording both   ~1 % of one core (20 s)

  ffprobe on the Mac: stream 0 h264, stream 1 subrip; `ffmpeg -map 0:s:0
  -f srt` gives cues of 200 ms (`00:00:00,051 --> 00:00:00,250`).
- **The front's name is up to 2 s after its first frame**: its stamps
  start at 21:44:57, the name says 21:44:59 (named after the first
  keyframe; one every 2 s). The rear's match.

Not checked: the track shown in VLC or mpv (this ffmpeg has no subtitle
renderer), the untrusted-clock text on the Pi (tested in Linux only), and
an export to USB. The test segments (run 8) are left on the drive for
retention; the two packages stay installed.

## 2026-12-03 — The time stamp's camera-manager kept on the bench Pi, the clock trusted as it reads (ADR-0027) [BENCH]

Bench Pi (AGL, f250-services 0.1.371 b0ee453), camera-manager built from
387e91a in the arm64 build container and installed over the package's
binary (`/opt/f250/bin/camera-manager`; the package's is kept in
`/root/backup/camera-manager.pre-stamp`). `/etc/default/f250` gained
`RECORD_TRUST_CLOCK=always` (the old file is
`/root/backup/f250.pre-trust-clock-20261203`); camera-start passes
`--clock always`.

- A test recording, run 9, the clock synchronized (so this didn't exercise
  an unsynchronized clock):

      front  b00009-s000000-20261204T003429Z.mkv  stamps 00:34:29 ... 00:35:27 UTC
      rear   b00009-s000000-20261204T003429Z.mkv  stamps 00:34:29 ... 00:35:29 UTC

  No "without a time stamp" in the journal.
- Recording put back off (`record=` in the dashboard's settings file), as
  the owner had it. The binary and the setting stay.

A `make update` or reflash puts the package's camera-manager back until the
next `make agl-build` packages this one. Run 9's segments are left for
retention.

## 2026-12-24 — Cover art: "OBEX Connect failed with 0x46" was an old port (ADR-0042 decision 9) [BENCH]

Media showed "Couldn't reach the phone's cover art: Failed: OBEX Connect
failed with 0x46" with the owner's Z Fold8. mpris-proxy was still masked.

- BlueZ's `ObexPort` was 4097 (0x1001). The phone's own records (sdptool)
  had cover art on 0x1007 and its SMS/MMS server on 0x1001.
- `CreateSession` by hand: PSM 0x1001 failed with 0x46, PSM 0x1007 opened.
- BlueZ's cache for the phone (`/var/lib/bluetooth/<adapter>/cache/<phone>`)
  held three AVRCP target records: handles 0x00010052 and 0x00010006 with
  PSM 0x1001, then 0x0001000F with 0x1007.

With bluetoothd stopped, `[ServiceRecords]` was removed from that file (the
original is `/var/lib/bluetooth-cache-backup-20261224` on the Pi). After the
start the phone reconnected by itself, still paired; the cache had one
target record, `ObexPort` was 4103 (0x1007), and audio-manager logged "BIP
session to … open".

At first the paused track had no `ImgHandle` ("No picture for this track").
A few minutes later it had one, still paused on the same track, and obexd
had written the cover to `/run/f250-obex/cover-art`. What made the phone send
the handle wasn't seen. The owner then changed books: a new handle, and the
file held that book's cover (200x200 JPEG, looked at on the Mac). The Media
screen itself wasn't looked at.

`bluetooth-fresh-records` now does this before each bluetoothd start. The
script ran on the Pi on a copy of the old file, under the Bluetooth unit's
main sandbox settings.

**Deployed**, only the script and the drop-in (also their copies in
`/opt/f250/share/agl`), not `make deploy`: the Pi's other software is older
than this checkout. The old cache file was put back while bluetoothd was
stopped; on the start the script logged "forgot the saved service records",
the phone reconnected, still paired, `ObexPort` was 4103 and the session
opened.

**The track already loaded when the session opens gets no picture.** It had
no `ImgHandle` for 70 s, through Play and Pause (BlueZ read the track again
each time, still without one). When the owner changed books the handle and
the cover came within 5 s. So after each connection an audiobook can show
the note until its next chapter. Not fixed.
