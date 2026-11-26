# ADR 0013 — Power from a mini-box DCDC-USB; the CarPiHAT is dropped

- **Status:** Proposed (decided by the owner; the PSW-to-GPIO link and the
  timers are pending bench measurement)
- **Date:** 2026-11-04. Amended 2026-11-09 (owner): pulse-only. The DCDC-USB's
  USB port isn't connected, and its timers and output voltage are set by
  jumpers (decisions 2, 3 and 5). Amended 2026-11-16 (owner): no external TVS.
  Amended 2026-11-25 (owner): PSW goes to a GPIO, not J2 (decision 1)
- **Amends:** [power-states.md](../power-states.md),
  [camera-policy.md](../camera-policy.md),
  [audio-routing.md](../audio-routing.md), and Phases 4.3, 5.2, 6.2, 6.6,
  6.7 and 7.1 in [PROJECT_PLAN.md](../../PROJECT_PLAN.md). It settles the
  "CarPiHAT decision is still open" consequence of
  [ADR-0012](0012-direct-can-usb-adapter.md).

## Context

The plan used the CarPiHAT PRO 5 for:

- 12 V→5 V power and an ignition latch
- opto inputs for ignition, reverse, both turn signals and illumination
- two 12 V outputs (the amplifier remote)
- the I2S DAC
- CAN

[ADR-0012](0012-direct-can-usb-adapter.md) already moved CAN to a USB adapter.
Two of the HAT's open questions are still unanswered: its unpublished input
protection (H2) and whether the DSI ribbon clears it (H3).

The owner chose the **mini-box DCDC-USB** for power (2026-11-04). It is a 6–34 V
buck-boost converter. In automotive mode it is ignition-aware and sends an
ON/OFF pulse to a motherboard's power-switch pins. The documented facts and the
gaps are in the
[compatibility matrix](../../hardware/compatibility-matrix.md#mini-box-dcdc-usb).

On the Pi side, the Raspberry Pi 5 has a **J2** breakout for a normally-open
momentary power button. Closing it briefly does the same thing as the onboard
button ([matrix](../../hardware/compatibility-matrix.md#raspberry-pi-5-power-button-and-5-v-input)).

## Decision

1. **Power: DCDC-USB in AUTOMOTIVE mode.**
   - VIN: a fused constant 12 V feed.
   - IGN: the radio harness's accessory (ACC) feed.
   - VOUT: set to about 5 V and fed into the Pi 5.
   - PSW: ~~wired to the Pi 5's J2 pads~~ wired to **BCM4** through 1 kΩ,
     read as a power key (amendment 2026-11-25, below).
2. **The DCDC-USB is the single authority on power timing.**
   - The Pi never halts on its own because the ignition went off. It shuts
     down when the PSW pulse arrives.
   - OFFDELAY and HARDOFF come from one of the supply's **jumper presets**
     (amended 2026-11-09; they were to be set over USB). HARDOFF is the hard
     backstop: it cuts power even if the Pi hangs.
3. **power-manager handles the power key itself, pulse-only** (amended
   2026-11-09, owner: "keep it simple").
   - logind is set to `HandlePowerKey=ignore`.
   - power-manager ignores a press during the boot window, which covers the
     supply's ON pulse.
   - Any press after the boot window shuts the Pi down.
   - **The DCDC-USB's USB port isn't connected to the Pi.** The Pi doesn't
     see the ignition or the battery voltage. The earlier plan read them over
     USB (H24, never verified on Linux) for a countdown banner, cancelling a
     shutdown when the ignition came back, and a low-voltage shutdown. All
     three are dropped.
4. **The CarPiHAT PRO 5 is dropped entirely.** Its other jobs are replaced
   separately:

   | Job | Replacement |
   |---|---|
   | Reverse input | A **protected opto-isolated input board** on Pi GPIO, read by power-manager. Its output side is powered from the Pi's **3.3 V**, never 5 V. At least 4 channels, so the turn signals can be added later. **Superseded 2026-11-09:** reverse comes from HS-CAN through the gateway, and there is no opto board ([ADR-0024](0024-camera-selection-switch-and-can-reverse.md)) |
   | Turn signals | **First check HS-CAN** with a listen-only event capture ([can.md](../../setup/can.md#event-captures-reverse-and-brake)). If they aren't there, use two more channels on the same opto board. *2026-11-07: they aren't (an analogue flasher-relay circuit, owner): two opto channels.* **Superseded 2026-11-09:** not used; a 5-way switch picks the side camera ([ADR-0024](0024-camera-selection-switch-and-can-reverse.md)) |
   | Illumination | No input. Day/night comes from sun position (GPS time and location) and a manual override |
   | DAC | An I2S DAC HAT. Pick it by its documented line level and mute-at-boot behaviour (H6). **Chosen: the HiFiBerry DAC8x ([ADR-0014](0014-multichannel-dac8x.md))** |
   | Amplifier remote | A GPIO-driven switched 12 V output that fails **off**, part TBD (H5). It waits on the amplifier inventory (H8). **Superseded 2026-11-05:** on ACC, not on the Pi; since 2026-11-09 ACC goes straight to the amps, without a timer ([ADR-0014](0014-multichannel-dac8x.md)) |
   | CAN | The USB adapter (ADR-0012), unchanged |

5. **The UI offers Restart, not Shut down.** If the Pi halts with ACC still
   on, the next off-pulse would wake it, and HARDOFF would then cut it
   mid-boot. The Pi can't see the ignition (decision 3), so it can't tell
   when Shut down would be safe; turning the key off is how it shuts down.
   The existing dashboard **Power** button belongs to the temporary truck
   setup (3.5.3) and changes in Phase 6.7.

## Consequences

**Gains:**

- The supply has documented input protection and a deep-discharge cutoff
  (11.2 V during HARDOFF). It boosts from 6 V, which should ride through
  cranking dips better than a plain buck converter. This is unverified on this
  truck (Phase 7.2).
- A hung Pi still loses power after HARDOFF. The CarPiHAT design needed the Pi
  to release its latch.
- The HAT's open questions about termination, protection and ribbon fit
  (H1–H3) no longer apply.

**Costs and risks:**

- **The PSW pulse is a toggle, not a level.** These cases are handled in
  [power-states.md](../power-states.md#edge-cases-of-a-toggle-signal), not
  eliminated:
  - a stray ON pulse during boot
  - an off-pulse when the Pi is already halted
  - the ignition returning during OFFDELAY or HARDOFF (H23)
- **The Pi can't see the ignition** (pulse-only, 2026-11-09). There is no
  countdown before shutdown, and no reboot instead of a halt when the
  ignition comes back during shutdown. If it comes back during HARDOFF, the
  head unit may stay dark until the next key cycle (H23).
- **No low-voltage shutdown while running.** With ACC on, the head unit draws
  power as the old radio did. The supply's 11.2 V cutoff only acts during
  HARDOFF. An ESP32 ADC is the option if this is wanted later (H16).
- **Output voltage by jumper only (5 V).** It can't be trimmed up for the
  cable's drop without USB. If the Pi shows undervoltage (H25), set VOUT once
  from a laptop over USB, or use the 12 V → 5 V converter (Revisit if).
- **More parts:** a DAC HAT and a camera switch instead of one HAT (no opto
  board since ADR-0024). The
  amplifier remote needs no part: ACC goes straight to the amps (ADR-0014).
- **The radio harness's ACC behaviour is unknown on this truck (H22).** It may
  drop while cranking, or stay on after key-off (Ford accessory delay).
  OFFDELAY must cover a cranking dropout.
- **Feeding the Pi 5 from a supply that doesn't negotiate USB-PD**: the Pi
  limits its USB ports to 600 mA unless it is told it has a 5 A supply
  (`PSU_MAX_CURRENT=5000` in the EEPROM). Whether the DCDC-USB delivers 5 A at
  5 V is unverified (H25).

**Tests:**

- power-manager's handling of the power key and the boot window is pure
  logic, unit-tested `[SIM]` in Phase 6.7.
- Everything electrical is `[BENCH]` first: H21, H23, H25, and HARDOFF against
  the measured shutdown time.

## Revisit if

- PSW turns out to drive a voltage above 3.3 V (wiring check 2b). Then an
  optocoupler goes between PSW and BCM4.
- The ignition-return-during-HARDOFF case (H23) leaves the head unit dead
  often enough to matter.
- The DCDC-USB can't hold 5 V at the Pi's load. Then it runs at 12 V into a
  dedicated 5 V / 5 A converter.
- A DCDC-USB fails, or the Pi is damaged, after a supply transient, or
  mini-box publishes a load-dump rating that falls short. Then the external
  TVS comes back (amendment 2026-11-16).

## Amendment: no external TVS (owner, 2026-11-16)

The plan carried an external TVS on the supply input from the CarPiHAT days,
when that board's input protection wasn't published. The DCDC-USB documents
its own: input 6–34 V, an electronic shutdown at 34 V and clamping at
35–37 V (QIG p. 5). It doesn't document how much energy the clamp absorbs,
a load-dump rating against a named standard, or reverse-polarity
protection ([wiring/ground-and-protection.md](../../wiring/ground-and-protection.md#external-tvs-not-fitted)).

Options put to the owner: rely on the DCDC-USB, or add a TVS after the
supply fuse at its input. **He chose to rely on the DCDC-USB.** Nothing is
added between the fuse (F1) and VIN.

- **The risk accepted:** a transient larger than the DCDC-USB's clamp can
  absorb would reach it, and possibly the Pi behind it. How large that is,
  is unknown.
- **What still protects the truck:** F1 at the feed. A failed DCDC-USB
  that shorts its input blows F1.
- **Reverse polarity** stays a wiring check before power is applied
  (the meter check of the feed's polarity at the connector), since the
  DCDC-USB's protection against it isn't documented.

## Amendment: PSW on a GPIO, not J2 (owner, 2026-11-25)

On the bench, PSW on the Pi 5's J2 pads kept the Pi from booting: it stayed
on its red LED. Connected after boot, the key-off pulse did shut it down
(bench-log 2026-11-25). The supply pulses PSW at ignition on as well as after
OFFDELAY, "to start or stop" a motherboard (QIG p. 3). J2 goes to the Pi's
power chip, which acts on that ON pulse before Linux runs, so decision 3's
boot window can't ignore it there.

The supply can't be set to skip the ON pulse. AUTOMOTIVE mode always sends
it. SCRIPT mode runs timed steps with no ignition input (USB manual p. 7),
and mini-box's Linux tool exposes nothing more.

**Decision (owner): PSW goes to BCM4 (header pin 7) through 1 kΩ,** read by
a `gpio-key` overlay as `KEY_POWER` with the pull-up on
(`agl/boot/config-f250.txt`). Wiring:
[power-and-inputs.md](../../wiring/power-and-inputs.md#psw-on-a-gpio).

- **No optocoupler,** because PSW showed no voltage of its own on either pin
  with the supply powered and IGN on (owner's meter). A motherboard's power-switch
  header expects exactly that: a switch to ground. The grounds are shared
  through the USB-C lead, so an optocoupler would only add protection
  against PSW driving a voltage. The 1 kΩ resistor limits that case.
  Wiring check 2b confirms the pulse on a pulled-up line before it is
  connected; if PSW ever rises above 3.3 V, the optocoupler goes in.
- **power-manager is unchanged.** It already reads every input device with
  `KEY_POWER`. The ON pulse comes before Linux, so nothing sees it. The boot
  window stays as it is.
- **Gains:**
  - The Pi boots on power alone, as it did without PSW.
  - A halted Pi shouldn't be woken by a stray off-pulse: the bootloader's
    `WAKE_ON_GPIO` wakes on GPIO3, not BCM4 (to check on the bench). That edge case in
    [power-states.md](../power-states.md#edge-cases-of-a-toggle-signal) goes
    away.
  - The onboard button still works. J2 stays unconnected.
- **Cost:**
  - PSW can no longer start a halted Pi. That matters only if the ignition
    returns during HARDOFF and the supply then sends an ON pulse. Whether it
    does is unknown (H23). Otherwise the head unit stays dark until the next
    key cycle, as before.
  - BCM4 is one more header pin to reach with the 8xOUT fitted (H27).
