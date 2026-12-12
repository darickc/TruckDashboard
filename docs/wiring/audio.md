# Audio: the Pi to the amplifiers, speakers and subwoofers

**Status: DESIGN, NOT VERIFIED.** The DAC (a RaspiAudio 8xOUT) is on the bench and its jacks are identified (check 1). The 4-channel amp is the one already in the truck (owner, 2026-12-12; [ADR-0014 amendment](../architecture/adr/0014-multichannel-dac8x.md#amendment-2026-12-12-the-truck-already-has-a-4-channel-amp-owner)); nothing else here has been bought or connected. A
person must check every line against the truck, the DAC and both amplifiers,
and sign it off in [bench-log.md](../hardware/bench-log.md), before it is
installed ([safety gates](../safety/assumptions.md#human-verification-gates)).

Decision: [ADR-0014](../architecture/adr/0014-multichannel-dac8x.md). Behaviour
and software: [audio-routing.md](../architecture/audio-routing.md). Part facts:
[compatibility matrix](../hardware/compatibility-matrix.md#hifiberry-dac8x).

## What changes when the Pioneer comes out

The Pioneer DEH-P770MP does three audio jobs today (owner, 2026-11-04;
corrected 2026-12-12, when the owner found a 4-channel amp already installed):

| Job today | Done by | After the swap |
|---|---|---|
| Drives the 4 factory speakers (SuperCab: front doors and rear) | An **existing 4-channel amplifier**, fed from 4 RCA cables (presumably the Pioneer's front and rear pre-outs; TODO, follow them) | The same amplifier, its RCA inputs fed by the Pi |
| Feeds the subwoofer amp | The Pioneer's sub pre-out → **Rockford Fosgate Prime R150-2**, bridged mono into two 10" subs | The Pi's own sub output → the same R150-2 |
| Fader, sub level, crossover | The Pioneer's menus | Software on the Pi (PipeWire), set from the touchscreen |

**The Pi never drives a speaker.** It has line-level outputs only. Every
speaker is driven by an amplifier.

**No RCA Y-splitters.** The DAC has separate outputs for front, rear and sub,
so each amplifier input gets its own signal.

## Overview

```mermaid
flowchart LR
  subgraph PI[Pi 5 + RaspiAudio 8xOUT, DAC8x driver]
    P1[Jack 1<br/>front L/R]
    P2[Jack 2<br/>rear L/R]
    P3[Jack 3<br/>sub, mono on both legs]
    P4[Jack 4<br/>spare]
  end
  P1 -- 3.5 mm TRS → 2×RCA --> A4F[Existing 4-ch amp<br/>front inputs]
  P2 -- 3.5 mm TRS → 2×RCA --> A4R[Existing 4-ch amp<br/>rear inputs]
  P3 -- 3.5 mm TRS → 2×RCA<br/>existing sub RCA run if it reaches --> R150[R150-2<br/>bridged mono]
  A4F -- existing speaker wiring --> SPKF[Front door speakers]
  A4R -- existing speaker wiring --> SPKR[Rear speakers]
  R150 --> SUBS[2 × 10-inch subs]
  ACC[Radio harness ACC<br/>wire TODO, H22] -- small fuse, REM --> A4F
  ACC -- REM --> R150
  BATT[Battery +12 V] -- existing feed, TODO --> A4F
  BATT -- existing feed --> R150
```

## Channel map

This is configuration in audio-manager, not hardware. The board is a
RaspiAudio 8xOUT on the DAC8x driver ([ADR-0014 amendment](../architecture/adr/0014-multichannel-dac8x.md#amendment-2026-11-15-the-board-is-a-raspiaudio-8xout-bench)).
**Jacks are numbered from the end furthest from the Pi's USB ports.** Which
jack carries which channel pair was found on the bench (2026-11-15, check 1):
jack *n* is PipeWire's `AUX(2n−2)` left and `AUX(2n−1)` right on the DAC's
`pro-audio` node, and audio-manager's default pairs (`AUDIO_FRONT=0,1`,
`AUDIO_REAR=2,3`, `AUDIO_SUB=4,5`) match the table below.

| DAC jack (from the end furthest from the USB ports) | Channels | Feeds | Content |
|---|---|---|---|
| 1 | AUX0 L, AUX1 R | 4-ch amp, front inputs | Front left/right, high-passed |
| 2 | AUX2 L, AUX3 R | 4-ch amp, rear inputs | Rear left/right, high-passed. The fader moves level between jacks 1 and 2 |
| 3 | AUX4 L, AUX5 R | R150-2 RCA inputs | Left+right summed to mono, sent on **both** legs, low-passed. Sub level is set here |
| 4, nearest the USB ports | AUX6 L, AUX7 R | Nothing | Spare |

The crossover frequency is example configuration (for example 80 Hz), not a
recommended value ([CLAUDE.md rule 10](../../CLAUDE.md#thresholds)). Tune it in
the truck by ear and with a meter.

## Connections

| From | To | Notes |
|---|---|---|
| DAC8x jack 1 | Existing 4-ch amp **front** RCA inputs (CH A or CH B: TODO, from where its cables go today) | 3.5 mm TRS → 2×RCA lead, **female** RCA if it meets the existing RCA run from the amp. Set the amp's INPUT SELECT to **4CH** |
| DAC8x jack 2 | Existing 4-ch amp **rear** RCA inputs | Same kind of lead |
| DAC8x jack 3 | R150-2 RCA inputs | Reuse the existing sub RCA run from the dash if it reaches; a 3.5 mm → RCA female adapter joins them. Whether the R150-2 in bridged mode reads both inputs or only one: **TODO from its manual** ([H28](../hardware/open-questions.md)). The same mono signal on both legs covers either case |
| Existing 4-ch amp speaker outputs | The 4 factory speakers, as installed | **Unchanged.** TODO: confirm they reach all four speakers, and that the Pioneer's own speaker outputs aren't also connected to them. Keep + and − as they are; the polarity check below still applies |
| Battery +12 V | Existing 4-ch amp B+, **as installed** | Unchanged. Record its gauge and fuse ([fuses](ground-and-protection.md#fuses), F4), and check the fuse is within about 18 in (45 cm) of the battery |
| Existing 4-ch amp GND | As installed | Record where it is. Ideally the same ground point as the R150-2, to avoid alternator whine (below) |
| Radio harness **ACC** | Small inline fuse → 4-ch amp **REM** and R150-2 **REM** | The same ACC wire that feeds the DCDC-USB's IGN ([power-and-inputs.md](power-and-inputs.md)); which wire: **TODO** ([H22](../hardware/open-questions.md)). Replaces the Pioneer's remote lead (usually blue/white on aftermarket harnesses; **TODO**, check the Pioneer's harness). Fuse rating: **TODO**, from both amps' REM draw (from their manuals). **The Pi isn't connected to this at all** ([ADR-0014](../architecture/adr/0014-multichannel-dac8x.md)) |

## Remote turn-on: ACC straight to REM

The amplifiers' remote leads are switched by the key, not the Pi. ACC goes
straight to both REM terminals, with no timer (owner, 2026-11-09):

| Moment | What happens |
|---|---|
| Key to ACC/RUN | The amps turn on at once. The Pi starts booting, so the DAC8x initialises with the amps on: any pop or DC step it makes reaches the speakers ([H6](../hardware/open-questions.md), check 3) |
| Cranking | If ACC drops while cranking ([H22](../hardware/open-questions.md)), the amps drop out with it and come back when it returns |
| Key off (ACC drops) | The amps turn off **at once**. The Pi keeps running and shuts down later on the DCDC-USB's timers, so the amps are always off before the DAC stops: no key-off pop |
| Ford accessory delay keeps ACC on after key-off | The amps stay on with the Pi still running, until ACC drops |
| Pi crash with the key on | **The amps stay on.** Usually that's silence. The worst case is the DAC repeating its last buffer as a buzz until key-off ([H5](../hardware/open-questions.md)). Key-off always ends it |

If check 3 finds an audible pop at power-up, put a 12 V delay-on timer relay
(normally-open contact rated for both REM inputs) between ACC and the REM
leads, with its delay above the measured boot-to-audio time. Nothing changes
on the Pi ([ADR-0014](../architecture/adr/0014-multichannel-dac8x.md)).

Don't use the DCDC-USB's **Vaux** for this. Its manual calls it an
"unregulated switched input" without saying when it switches. If it follows the
supply's off-delay, the amps would stay on through the Pi's shutdown.

## GPIO budget with the DAC8x

The DAC8x overlay in the Raspberry Pi kernel
(`hifiberry-dac8x-overlay.dts`, `rpi-6.12.y`) claims:

- **BCM18–27** for the multichannel I2S
- **BCM5**, read by the driver to detect the optional ADC8x add-on (`hasadc-gpio`, active-low)

The GPIO inputs are the 5-way switch's five contacts, proposed on BCM6, 12,
13, 16 and 17 ([power-and-inputs.md](power-and-inputs.md#5-way-switch),
[ADR-0024](../architecture/adr/0024-camera-selection-switch-and-can-reverse.md)),
clear of the DAC8x. **Leave BCM5 unconnected**, so the driver never sees a
false "ADC present".

Whether the DAC8x passes the 40-pin header through, so the 5-way switch can
reach its pins with the HAT fitted: **TODO**
([H27](../hardware/open-questions.md)). If it doesn't, use a stacking header or
a GPIO breakout.

## Alternator whine and ground loops

- **Cause:** the Pi's ground comes through the DCDC-USB near the radio, and
  each amplifier is grounded somewhere else. The RCA shields join the two, so
  current flows through them.
- **Avoid it first:**
  - ground both amps at one point
  - keep the RCA runs away from the amp power wire (opposite sides of the cab)
  - keep the Pi's DCDC-USB ground short
- **If it whines anyway:** a ground-loop isolator on the RCA lines. Test it in
  the truck with the engine running before buying more than one.

## Gain staging

1. Amp gains fully down. Amp crossovers **off or flat** (the 4-ch amp's
   LPF / OFF / HPF switches on OFF), because the Pi does
   the crossover. One alternative: as a backstop, set the R150-2's low-pass a
   little above the software crossover. Its bass EQ (0–12 dB at 45 Hz, per a
   retailer listing) stays at 0 unless it's wanted.
2. On the Pi, set volume to the configured **maximum** and play a 0 dBFS test
   tone.
3. Raise each amp's gain until just before audible distortion or the clipping
   indicator, with the speakers connected. The factory speakers' power
   handling is unknown ([H29](../hardware/open-questions.md)); stop well below
   the new amp's rating.
4. Then the Pi's volume cap, not the amp gain, limits loudness.

## Checks before sign-off

| # | Check | Expected | Result |
|---|---|---|---|
| 1 | DAC8x: test tone on each ALSA channel pair, identify jacks 1–4 | Channel map filled in above | **Done [BENCH] 2026-11-15** (spoken "channel N" per channel into a powered speaker): map above, left and right correct on all four. Only with the DAC directly on the header: on top of a PoE HAT it was silent |
| 2 | DAC8x line level: 0 dBFS 1 kHz into a meter on each jack | About 2.1 Vrms or less (documented maximum) | |
| 3 | DAC8x at power-up and shutdown, on a scope, amps disconnected | Record any pop or DC step (H6) | |
| 4 | Amps connected: key on, crank, key off, listening at each step | No pop at key-on while the Pi boots (H6); amps off the moment ACC drops (H22) | |
| 4a | With the amps on: force a kernel panic and a watchdog reset | Record what the speakers do: silence, a pop or a buzz (H5) | |
| 5 | Factory speaker DC resistance at the harness, one per channel, amp disconnected | Record it; about 3.2 Ω usually means a 4 Ω speaker (H29) | |
| 6 | Each speaker's channel and polarity (test tone, fader, battery pop test) | All four in phase; fader moves front ↔ rear | |
| 7 | R150-2 bridged input wiring, from its manual | Recorded (H28) | |
| 7a | Existing 4-ch amp: make and model, power wire, fuse, ground, REM source, where its speaker outputs go | Recorded (H8); all four speakers on its outputs, none on the Pioneer's | |
| 8 | Engine running, volume at zero, then music | No alternator whine | |
| 9 | Sub level and crossover from the touchscreen | Audible change, no clipping at the volume cap | |

Signed off by: _____ Date: _____
