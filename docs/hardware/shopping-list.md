# Shopping list

Owned: the Pi 5, the original 7" display, the OBDLink MX+, the ESP32
(2026-11-01) and, from 2026-11-03, a USB CAN adapter (Stage 1 below). Buy in
the order below. Each stage answers questions before money goes on the next.

## Stage 0 — MX+ truck trial (Phase 3.5): nothing to buy

The trial uses what's already owned ([ADR-0011](../architecture/adr/0011-mx-plus-trial-first.md)).
At most:

| Item | Why | Notes |
|---|---|---|
| USB-C PD supply for the Pi in the truck | Temporary power for the trial | Prefer 5 V / 5 A (for example the official 27 W supply, through a 12 V inverter or a USB-C PD car adapter that does 5 A). A 3 A supply works with reduced USB current. **Not** the permanent install |
| microSD card | Raspberry Pi OS | Probably on hand |
| Raspberry Pi 5 RTC battery (official, rechargeable Li-Mn coin cell, JST-SH plug) | Keeps the Pi's onboard RTC running while the power is cut, so logs have the right time after a cold start | Plugs into J5 (BAT). **Not** a CR2032 or other primary cell. Turn on charging: see [Clock](../setup/raspberry-pi.md#clock) |

**Purchase decision:**

- The USB CAN adapter was bought on 2026-11-03, ahead of the trial report
  ([ADR-0012](../architecture/adr/0012-direct-can-usb-adapter.md)).
- **2026-11-04:** power comes from a **mini-box DCDC-USB**, and the
  **CarPiHAT PRO 5 is not bought**
  ([ADR-0013](../architecture/adr/0013-dcdc-usb-power-supply.md)). Its other
  jobs are listed below as separate parts.
- The rest of Stage 1 follows the trial report,
  `docs/diagnostics/mx-plus-trial.md`.

## Stage 1 — CAN bench bring-up (Phases 4–5), decided by the trial

| Item | Why | Notes / alternatives |
|---|---|---|
| mini-box DCDC-USB | Ignition-aware 6–34 V supply; VOUT about 5 V to the Pi; PSW pulse to a Pi GPIO (BCM4) | **Chosen 2026-11-04; on the bench 2026-11-25.** Bench it before the truck: [H21, H23, H25](open-questions.md). [Matrix](compatibility-matrix.md#mini-box-dcdc-usb) |
| USB-C power lead (bare wires to a USB-C plug), heavy enough for 5 A | DCDC-USB VOUT into the Pi 5's USB-C input | Short, to keep the voltage drop low. Not into the GPIO header ([matrix](compatibility-matrix.md#raspberry-pi-5-power-button-and-5-v-input)) |
| 2-wire lead, PSW → GPIO header, with a 1 kΩ resistor | PSW signal → 1 kΩ → BCM4 (pin 7); PSW ground → GND (pin 9) | Not J2: the supply's ON pulse kept the Pi from booting there ([wiring](../wiring/power-and-inputs.md#psw-on-a-gpio)) |
| 5-way switch (navigation switch, microswitch joystick or five buttons) | Picks the camera ([ADR-0024](../architecture/adr/0024-camera-selection-switch-and-can-reverse.md)) | **Digital** contacts closing to ground; not an analog joystick module (the Pi has no ADC). Plus 5 × 10 kΩ pull-ups and 5 × 1 kΩ series resistors (example values, [wiring](../wiring/power-and-inputs.md#5-way-switch)). No opto board: reverse comes from HS-CAN ([H32](open-questions.md)) **Bench candidate (owner, 2026-11-09):** a 5-way navigation button module, EC Buying, Amazon `B0D8T4YQ3Y` ([matrix](compatibility-matrix.md#5-way-navigation-button-module-camera-switch-candidate)) |
| Display FFC, **22-way to 15-way, display type** | Pi 5 ↔ original display | A camera-type cable leaves the screen dark |
| USB candleLight/CANable CAN adapter (`gs_usb`) | Direct CAN from the Pi; listen-only capture | **Bought 2026-11-03:** Jhoinrch RH-02 Pro (CANable 2.0, isolated, switchable 120 Ω). [Matrix](compatibility-matrix.md#usb-can-adapter-jhoinrch-rh-02-pro) |
| OBD-II Y-splitter plus a DLC breakout (male J1962 to wires/terminals) | **Needed to connect the RH-02 Pro**: its CAN side is a screw terminal block. The splitter lets the MX+ and the Pi share the DLC for the dropout experiment; the breakout gives CANH/CANL access for a meter | **Owned** (owner, 2026-11-03). Check its pinout by continuity before use: [wiring](../wiring/dlc-can-adapter.md) |
| Bench 12 V supply (current-limited) | Powers the DCDC-USB without the truck; a switch on its IGN lead stands in for the key | |
| microSD (for Raspberry Pi OS and the AGL prebuilt image) | Staged bring-up (ADR-0005) | |
| USB SSD | Production storage | Or NVMe, once [H4](open-questions.md) is answered |

## Stage 2 — installation (Phase 7)

| Item | Why |
|---|---|
| Inline fuse holders and fuses (constant and ignition feeds) | Protection near the source |
| Wiring, ferrules, grommets, a remote-turn-on lead | Install |
| Rotary encoder (volume knob) | Into the ESP32, or into Pi GPIO |
| USB GNSS receiver (u-blox, gpsd-compatible) | Navigation |
| ASA (or ABS) filament | The printed enclosure ([ADR-0047](../architecture/adr/0047-head-unit-enclosure.md), [enclosure.md](enclosure.md)); not PLA |
| M3 heat-set inserts, M3 screws (6–12 mm) | Joining the printed parts; the model's insert holes are 4.0 mm, set them for the inserts bought |
| 1 mm closed-cell foam tape | The gasket between the glass's border and the dash |
| Quiet 40 mm 12 V fan, inline fuse | The rear box's exhaust, on the switched 12 V |
| Raspberry Pi 5 Active Cooler and a 16 mm stacking header with standoffs | The Pi under the DAC8x (fit UNVERIFIED) |
| USB 2.0 hub | **Only with more than one camera** (ADR-0047 decision 6): the CAN adapter, GPS and knob on one port. USB 2 preferred over the USB 3 candidate (`B0CN3F9Y1Z`): none of these devices needs USB 3, and USB 3 adds 2.4 GHz noise near Bluetooth and the GPS |

## Stage 3 — chosen after measurement (Phase 6)

| Item | Decided by |
|---|---|
| Cameras and capture hardware | UVC first; latency and driver checks ([camera policy](../architecture/camera-policy.md)) |
| HiFiBerry DAC8x | **Chosen 2026-11-04** ([ADR-0014](../architecture/adr/0014-multichannel-dac8x.md)), not bought. Pi 5 only. Check header access first ([H27](open-questions.md)) |
| 3 × 3.5 mm TRS (stereo) → 2 × RCA leads | Front, rear and sub from the DAC8x. Short ones if they meet longer RCA runs behind the dash; strain-relieve the jacks. To join the existing RCA cables (their ends at the radio are male, TODO check): **female** RCA ends, or male leads plus female-to-female couplers |
| ~~New 4-channel amplifier~~ | **Not needed (owner, 2026-12-12):** the truck already has a 4-channel amp, which is kept ([ADR-0014 amendment](../architecture/adr/0014-multichannel-dac8x.md#amendment-2026-12-12-the-truck-already-has-a-4-channel-amp-owner)). Buy one only if that amp fails its checks. Was: **Candidate (owner, 2026-11-15): Taramps TS 400x4**, which meets these criteria (4 × 63 W at 4 Ω, 2 Ω stable, 4 RCA inputs, REM; [matrix](compatibility-matrix.md#taramps-ts-400x4-amplifier-candidate)); mounted outside the head unit box ([ADR-0047](../architecture/adr/0047-head-unit-enclosure.md)). Owner's choice against these criteria: RCA inputs with a 4-channel input mode; about 50–75 W RMS × 4 at 4 Ω; stable at 2 Ω, in case the factory speakers are about 3 Ω ([H29](open-questions.md)); a REM input; small enough for behind the dash or under the rear seat. Crossovers can be flat (the Pi does them) |
| ~~Amplifier power kit for the new amp~~ | **Not needed (2026-12-12):** the existing amp keeps its power wiring. Was: Power wire, a fuse holder within about 18 in of the battery, ground lead, ring terminals. Gauge and fuse from the chosen amp's manual. Or a distribution block with one fuse per amp, if the R150-2's feed is big enough ([H28](open-questions.md)) |
| RCA ground-loop isolator | Only if the engine-running whine test fails ([wiring](../wiring/audio.md#alternator-whine-and-ground-loops)) |
| Small inline fuse for the amps' REM feed | ACC goes straight to both amps' REM ([wiring](../wiring/audio.md#remote-turn-on-acc-straight-to-rem)). **No timer relay** (owner, 2026-11-09); one is only needed if the DAC8x pops at power-up with the amps on ([ADR-0014](../architecture/adr/0014-multichannel-dac8x.md)) |
| USB Bluetooth dongle | Only if the MX+ and A2DP conflict on the onboard radio ([H15](open-questions.md)) |
| EGT thermocouple and amplifier (for example MAX31856) | Optional auxiliary sensor through the ESP32 |
