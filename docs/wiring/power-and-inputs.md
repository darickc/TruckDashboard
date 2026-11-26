# Power (DCDC-USB) and the 5-way switch

**Status: DESIGN, NOT VERIFIED. Nothing here has been connected yet.** A person
must check every line against the truck, the DCDC-USB and the 5-way switch, and
sign it off in [bench-log.md](../hardware/bench-log.md), before it is installed
([safety gates](../safety/assumptions.md#human-verification-gates)).

This is the permanent power and input design from
[ADR-0013](../architecture/adr/0013-dcdc-usb-power-supply.md) and
[ADR-0024](../architecture/adr/0024-camera-selection-switch-and-can-reverse.md).
**No vehicle signal goes to the Pi's GPIO:** reverse comes from HS-CAN through
the gateway, and the turn signals aren't used. The DCDC-USB's PSW does, through
a resistor: it is the supply's switch to ground, not a vehicle signal
([PSW on a GPIO](#psw-on-a-gpio)). Behaviour:
[power-states.md](../architecture/power-states.md). Documented facts about the
parts: [compatibility matrix](../hardware/compatibility-matrix.md#mini-box-dcdc-usb).

> **The DCDC-USB's default output is 12 V.** Set VOUT to about 5 V, and
> **measure it with a meter, before the Pi is connected**. 12 V into the Pi
> destroys it.

## Overview

```mermaid
flowchart LR
  BATT[Battery +12 V constant] -- fuse TODO --> VIN
  ACC[Radio harness ACC<br/>wire TODO, H22] --> IGN
  GNDC[Chassis ground] --> GND
  subgraph DCDC[mini-box DCDC-USB · AUTOMOTIVE mode]
    VIN[VIN red]
    IGN[IGN white]
    GND[GND black]
    VOUT[VOUT yellow ≈5 V]
    PSW[PSW 2-pin]
  end
  VOUT -- USB-C lead --> PI[Pi 5 USB-C]
  PSW -- 1 kΩ --> P4[Pi BCM4, pin 7]
  SW[5-way switch<br/>part TBD, H32] -- 5 contacts to GND --> GPIO[Pi BCM6, 12, 13, 16, 17]
```

## Connections

| From | To | Notes |
|---|---|---|
| Battery +12 V, constant | Inline fuse → DCDC-USB **VIN** (red) | Fuse rating and wire gauge: **TODO**, from the measured load ([H25](../hardware/open-questions.md)). The DCDC-USB also has its own 10 A blade fuse. If this comes from the radio harness's constant feed, first check that feed's fuse rating against the load |
| Chassis ground, near the radio | DCDC-USB **GND** (black) | A clean ground point, short run |
| Radio harness **ACC** | DCDC-USB **IGN** (white) | Which wire: **TODO** from the wiring diagram, then confirmed with a meter ([H22](../hardware/open-questions.md)). Fuse: **TODO** |
| DCDC-USB **VOUT** (yellow) and GND (black) | USB-C lead → Pi 5 USB-C | Not into the GPIO header. Short and heavy enough for 5 A. VOUT is set by the 5 V jumper; measure it **at the Pi** under load |
| DCDC-USB **PSW**, signal pin | **1 kΩ** in series → Pi **BCM4** (header pin 7) | **Not J2** ([ADR-0013 amendment 2026-11-25](../architecture/adr/0013-dcdc-usb-power-supply.md#amendment-psw-on-a-gpio-not-j2-owner-2026-11-25)). The Pi's pull-up holds the line at 3.3 V; PSW pulls it to ground for the pulse. Only because PSW showed no voltage of its own on either pin (bench-log 2026-11-25); the pulse itself is check 2b. The resistor limits the current if PSW ever drives a voltage. See [PSW on a GPIO](#psw-on-a-gpio) |
| DCDC-USB **PSW**, ground pin | Pi GND (header pin 9), or nothing | The ground is already shared through the USB-C lead. Which PSW pin is ground: the one with continuity to the DCDC-USB's GND, supply unplugged |
| DCDC-USB mini-USB | Nothing | Not connected: the system is pulse-only ([ADR-0013](../architecture/adr/0013-dcdc-usb-power-supply.md), 2026-11-09) |
| 5-way switch | Pi GPIO, see [below](#5-way-switch) | 3.3 V logic only |

## 5-way switch

A 5-way switch in the cab: a short press is media and calls, a long press
picks the camera
([ADR-0024](../architecture/adr/0024-camera-selection-switch-and-can-reverse.md),
[ADR-0051](../architecture/adr/0051-five-way-switch-media-and-cameras.md)).
**Which wire is which direction is set on the dashboard** (Settings › System
› 5-way switch: push each direction when asked), so the switch can be
mounted any way round and wired to any of the five pins.
It must be a **digital** switch, one contact per direction and one for the
press, each closing to ground: a navigation switch, a microswitch joystick or
five buttons. An analog joystick module (two potentiometers) needs an ADC,
which the Pi 5 doesn't have. Part, mounting place and cable length: **TODO**
([H32](../hardware/open-questions.md)).

| Pi GPIO (proposed) | Header pin | Key | Default direction | Short press | Long press |
|---|---|---|---|---|---|
| BCM6 | 31 | F16 | Up | Volume up | Front camera |
| BCM16 | 36 | F15 | Down | Volume down | Rear camera |
| BCM12 | 32 | F13 | Left | Previous track | Left camera |
| BCM13 | 33 | F14 | Right | Next track | Right camera |
| BCM17 | 11 | F17 | Press | Play/pause; answer a ringing call; hang up | Close the camera |
| GND | 34 or 39 | — | Common | — | — |

- The pins are proposed, and set in `agl/boot/config-f250.txt`: one
  `gpio-key` overlay per contact, with the internal pull-up, keys F13–F17
  ([ADR-0025](../architecture/adr/0025-camera-switch-through-gpio-key.md)).
  They avoid the
  DAC8x's **BCM18–27** and **BCM5**
  ([ADR-0014](../architecture/adr/0014-multichannel-dac8x.md); leave BCM5
  unconnected), the I2C pins and the UART. Header access with the DAC8x
  fitted: [H27](../hardware/open-questions.md).
- Each line idles high and reads low when its contact closes. Pull-ups: a
  10 kΩ resistor from each line to the Pi's **3.3 V** (pin 1 or 17), near the
  Pi, plus the internal pull-up. Example values; a person checks them.
- A 1 kΩ series resistor in each line at the Pi end limits the current from a
  static discharge on the cable run. Example value.
- **Never 5 V or 12 V on these wires.** The switch carries only the Pi's own
  3.3 V. It isn't connected to anything in the truck.

**Bench candidate:** a 5-way navigation button module
([matrix](../hardware/compatibility-matrix.md#5-way-navigation-button-module-camera-switch-candidate)).
Wired by the default directions: UP → BCM6, DWN → BCM16, LFT → BCM12,
RHT → BCM13, MID → BCM17, COM → GND. Any order works once the directions are
learned on the dashboard. Any SET and RST buttons stay unconnected. If the board has a
VCC pin (its own pull-ups), VCC goes to the Pi's **3.3 V**, never 5 V. Check
the labels on the board before wiring; listings differ. The amplifier remote
is not on the Pi; ACC goes straight to it
([wiring/audio.md](audio.md#remote-turn-on-acc-straight-to-rem)). Header access with
the DAC8x fitted: [H27](../hardware/open-questions.md).

## PSW on a GPIO

The supply pulses PSW twice per drive: at ignition on, to start a
motherboard, and OFFDELAY after ignition off, to stop it (QIG p. 3). The Pi 5
boots when power arrives, so it needs only the second.

On the Pi's J2 pads, the first pulse kept the Pi from booting: it stayed
on the red LED (bench-log 2026-11-25). J2 goes to the Pi's power chip, which
acts on it before Linux runs, so software can't ignore it there. The supply
can't be set to skip that pulse: AUTOMOTIVE mode always sends it, and SCRIPT
mode runs timed steps with no ignition input (USB manual p. 7).

On BCM4 nothing reads PSW until Linux is up. The `gpio-key` overlay in
`config.txt` makes it a `KEY_POWER` key labelled `PSW`, which power-manager
finds the way it finds the onboard button. The onboard button still works,
and J2 stays unconnected.

- **Why a direct wire is acceptable:** a motherboard's power-switch header
  expects a switch to ground that brings no voltage of its own. PSW measured
  that way: no voltage on either pin (check 2). It isn't a vehicle signal.
  The 1 kΩ resistor is the protection rule 6 asks for; an optocoupler would add
  nothing while the grounds are shared.
- **If check 2b shows PSW above 3.3 V at any point:** don't connect it.
  Instead, PSW drives an optocoupler's LED from the 5 V through a resistor,
  and the optocoupler's output pulls BCM4 to ground. Part and values: TODO,
  from its datasheet.
- **Header access:** pin 7 with the 8xOUT fitted is the same question as the
  5-way switch's pins ([H27](../hardware/open-questions.md)). RaspiAudio's
  pinout doesn't list GPIO4.

## DCDC-USB settings

Set these with the jumpers on the bench before installation. No USB is
needed. A jumper change takes effect at the next power cycle.

| Setting | Value | Source |
|---|---|---|
| Main mode jumper | AUTOMOTIVE | QIG p. 4 |
| Output voltage | The 5 V jumper. If the Pi shows undervoltage at full load (H25), the fallbacks are a one-time trim over USB from a laptop, or the 12 V → 5 V converter ([matrix](../hardware/compatibility-matrix.md)) | QIG p. 3 |
| OFFDELAY / HARDOFF | A jumper preset. **Set: 5 s / 60 s** (owner, 2026-11-25; bench-log). OFFDELAY 5 s is unchecked against cranking (H22). OFFDELAY must cover any ACC dropout while cranking (H22) and be longer than power-manager's boot window. HARDOFF must exceed the worst measured shutdown time | QIG p. 4, [power-states.md](../architecture/power-states.md#how-the-dcdc-usb-sequences-power) |

On the Pi: `PSU_MAX_CURRENT=5000` in the EEPROM (`sudo rpi-eeprom-config -e`),
so it doesn't treat the supply as a 3 A one. Whether this lifts the 600 mA USB
limit is to be checked (H25).

## Checks before sign-off

| # | Check | Expected | Result |
|---|---|---|---|
| 1a | The VIN feed at the DCDC-USB's input harness, with a meter, **before it is plugged in** | +12 V on red (VIN), 0 V on black (GND), the right way round: the DCDC-USB's reverse-polarity protection isn't documented, and no external TVS is fitted ([ADR-0013](../architecture/adr/0013-dcdc-usb-power-supply.md#amendment-no-external-tvs-owner-2026-11-16)) | |
| 1 | VOUT with a meter, **Pi not connected** | About 5 V, not 12 V | |
| 2 | PSW disconnected from the Pi, unit powered, IGN on: DC voltage from each PSW pin to the DCDC-USB's GND | About 0 V on both: no driven voltage (H21) | 2026-11-25: no voltage on either pin (owner) |
| 2a | Supply unplugged: continuity from each PSW pin to the DCDC-USB's GND | One pin is ground | |
| 2b | Before connecting to BCM4: 10 kΩ from the Pi's 3.3 V (pin 1) to PSW's signal pin, meter on that pin, then IGN off | 3.3 V at rest; near 0 V for the pulse after OFFDELAY; never above 3.3 V | |
| 3 | J2 unconnected. The Pi's onboard button, more than 30 s after boot | A clean power-off; the journal names the `pwr_button` device | 2026-11-25: works (owner's presses at 34 s and 115 s, bench-log) |
| 4 | Bench: IGN on → Pi boots; IGN off → pulse after OFFDELAY → clean shutdown → VOUT off after HARDOFF | Boots with PSW connected. At the pulse, `journalctl -u f250-power-manager` logs `power key on /dev/input/eventN` for BCM4's device (`button@4` in `/proc/bus/input/devices`), then a clean power-off | 2026-11-25: boots with PSW on BCM4; two event4 presses, each a clean power-off (bench-log). HARDOFF and the IGN timing not yet recorded |
| 5 | Bench: IGN back on during HARDOFF | Record what happens (H23) | |
| 6 | Pi at full load: `vcgencmd get_throttled` | `0x0` | |
| 7 | ACC wire on the truck: key on, crank, run, key off, door open | Record the voltage at each step (H22) | |
| 8 | Each switch line with a meter, Pi powered, switch at rest | 3.3 V on each GPIO, nothing above 3.3 V | |
| 9 | Each switch direction in turn | Only its own line reads 0 V, and `journalctl -u f250-power-manager` logs one `5-way switch: left` line (`right`, `back`, `forward`, `press`) per press, followed by the view camera-manager answered with, or why it didn't take the move (camera-manager not running is fine for this check). At start-up it logs `5-way switch contacts readable: left, right, back, forward, press` | |
| 10 | Parked draw after HARDOFF | Well under 1 mA (documented claim) | |

Signed off by: _____ Date: _____
