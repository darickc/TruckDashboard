# ADR 0057 — Tyre pressure from Bluetooth sensors: services/tpms

- **Status:** Accepted for the software (owner, 2026-12-18: "Start
  building"). The sensors have not arrived: everything here is `[SIM]`. Which
  sensor chip the B-Qtech kit has, the formulas, address stability, the
  repeater and the range are open until bench step 1
  ([tpms-ble.md](../../hardware/tpms-ble.md#steps-in-order)).
- **Date:** 2026-12-18
- **Research:** [docs/hardware/tpms-ble.md](../../hardware/tpms-ble.md)
- **Related:** [ADR-0007](0007-read-only-vehicle-access.md) (read-only
  vehicle access), [ADR-0008](0008-crates-and-services.md),
  [ADR-0023](0023-bluetooth-belongs-to-bluez.md),
  [ADR-0039](0039-audio-manager.md)

## Context

The owner wants tyre pressure for the truck and a 4-tyre trailer. They chose
an 8-sensor B-Qtech kit (cap sensors, 0–200 psi, a repeater, the "ITPMS"
app). Cheap Bluetooth TPMS sensors put their readings in BLE advertisements,
so a listener can read them without pairing or connecting. Three families are
decoded in public projects: ITPMS (K) / "WODHMIEY", DJTPMS, and the 7-byte
"BR" sensors. A second ITPMS chip (company ID 0x0969) carries no readings in
its advertisements and isn't decoded.

| Fact | Source | Status |
|---|---|---|
| ITPMS (K): company ID 0x00AC, 15 bytes of manufacturer data; byte 1 plus 256 × byte 6 (0 or 1) is pressure in units of 3.144 kPa; byte 2 − 55 is °C; bytes 9–14 are the sensor's address reversed | [tpms_ble#27](https://github.com/bkbilly/tpms_ble/issues/27), [tpms_ble parser](https://github.com/bkbilly/tpms_ble) Type D | F (reverse engineered; one frame matched the app's 1.6 bar) |
| ITPMS (K) battery: byte 0 × 0.01 + 1.22 V | tpms_ble parser | F (never checked against a known battery) |
| ITPMS (K) sensors report about every 5.5 minutes unless the pressure changes | tpms_ble#27, comment of 2026-10-17 | F |
| ITPMS second chip: company ID 0x0969, service data UUID 0xFD3D, only a rolling counter changes | tpms_ble#27 | F |
| DJTPMS: 12 bytes; battery V × 10, °C as a signed byte, absolute kPa big-endian; CRC-8 (poly 0x2F, init 0xDF) over the company ID and those four bytes; gauge = absolute − 101 | [Zen3515/djtpms](https://github.com/Zen3515/djtpms) `ble.py`, `const.py`, tests | F |
| "BR": 7 bytes (BlueZ reports the first two as the company ID); battery V × 10, °C, psi × 10 big-endian, 2 unknown checksum bytes; zero disputed (upiir: as is; tpms_ble: − 14.5 psi) | [upiir](https://github.com/upiir/arduino_tpms_tire_pressure), tpms_ble Type B | F / C |
| BlueZ discovery with `DuplicateData` raises PropertiesChanged for ManufacturerData and ServiceData on every advertisement | BlueZ `org.bluez.Adapter.rst`, SetDiscoveryFilter | V (documentation) |

## Decision

1. **`services/tpms`**, a daemon, with the decoding, binding, staleness and
   alert logic in **`crates/tpms`** (pure, no I/O). It serves
   **`f250.tpms.v1`** over gRPC. The dashboard reads it like every other
   service (rule 5).
2. **It only listens.** It turns on LE discovery on its adapter and reads
   the advertisements BlueZ reports. It never pairs, connects to, or writes to
   a sensor. BlueZ's discovery is active scanning (it sends scan requests).
   That is the head unit's own radio talking to aftermarket sensors, not the
   vehicle bus, so ADR-0007 doesn't apply. It's written down here so it isn't
   a surprise.
3. **BlueZ over the system D-Bus with zbus**, as audio-manager does
   (ADR-0039). It's pure Rust, so the service builds, lints and tests on the
   Mac. BlueZ still owns the radio (ADR-0023).
4. **Its own adapter by default (`--adapter hci1`, a USB dongle).** It keeps
   continuous scanning off the radio that carries the phone and Wi-Fi.
   Discovered sensors would also show up in BlueZ's device list on hci0,
   which audio-manager reads. The service takes any adapter name, so the bench
   can try `hci0`. Whether hci0 alone is good enough waits for bench steps 2
   and 3.
5. **A sensor's identity comes from its payload when the family carries one**
   (ITPMS: the address in bytes 9–14), else from the Bluetooth address. A
   repeater relaying frames, or a sensor heard twice, updates the same
   sensor. A sensor is bound to a wheel position by that ID.
6. **Positions:** truck LF, RF, LR and RR, and trailer front-axle and
   rear-axle left and right. The spare isn't monitored (owner, 2026-12-18:
   "Don't include the spare in the display"). The trailer is a profile the driver turns on and
   off ("Trailer hitched"). Off, its tyres aren't shown or alerted on.
   Bindings and the trailer switch are saved by the service, in a JSON state
   file. They're set from the dashboard's Tyres screen.
7. **Families decoded: ITPMS (K), DJTPMS, "BR".** Every formula is
   `IMPORTED_UNVERIFIED`. A position becomes `VERIFIED_ON_TRUCK` only with a
   [VERIFICATION_LOG](../../diagnostics/VERIFICATION_LOG.md) entry comparing
   it with a gauge (a list of verified positions in the limits file).
   - DJTPMS frames are kept only when their CRC passes.
   - ITPMS (K) frames are kept only when byte 6 is 0 or 1. tpms_ble's older
     fallback (byte 7) is not used: the issue's two posts disagree on what
     byte 7 is.
   - "BR" has no known checksum. Its pressure is read as absolute (gauge =
     raw/10 − 14.5 psi), with tpms_ble against upiir, because an unmounted
     sensor reading one atmosphere fits that.
   - Every family is checked for plausible values (pressure 0–1,700 kPa,
     −40 to 125 °C).
   - The undecoded ITPMS chip (company ID 0x0969) is reported as heard but
     unsupported, so the bench capture shows at once which chip the kit has.
8. **Stale data is never shown as current (rule 4).** Every reading carries
   its age. A sensor not heard for `stale_after` (example: 15 minutes, since
   ITPMS sensors only report every 5.5 minutes when steady) is stale. Its
   last value is shown with its age and a stale mark, and it raises a "not
   heard" advisory. Low, high, hot and fast-leak alerts come only from fresh
   readings. The service doesn't know whether the truck is moving, so a
   parked truck's sensors go stale too. That's what the age is for.
9. **Limits are configuration, labelled as examples (rule 10).** A cold
   target per axle (truck front, truck rear, trailer), low and high as a
   fraction of the target, a fast-leak rate and a temperature. Until the owner
   writes a limits file, the built-in examples are used and the screen says
   "Example limits". The examples aren't this truck's placard: low is 25 %
   under the target (the FMVSS 138 warning point) and the targets are round
   numbers.
10. **Alerts are computed in the service and sent in the API.** The
    dashboard puts them in the banner on every screen:
    - Critical: low, fast leak, hot.
    - Advisory: high, not heard, low sensor battery.
    The service sends numbers in kPa and °C; the dashboard words them in the
    driver's units.
11. **A simulation** (`--simulate`) feeds encoded ITPMS frames for eight
    sensors, one unbound sensor and one 0x0969 device through the same
    decoder. It has scenarios: normal, slow leak, fast leak, a quiet sensor.
    `make sim` runs it; the dashboard's web build has its own simulated
    source. `make test` needs no sensor (rule 9).

## Not decided yet

- Whether the B-Qtech kit's sensors are the decoded ITPMS chip. If they're
  the 0x0969 chip, readings need a GATT connection. That is a new decision
  (connecting changes decision 2) and a new decoder.
- Whether addresses rotate (DJTPMS may). For ITPMS the payload carries the
  ID, so it doesn't matter there.
- What the repeater does, and whether it's needed (range test).
- Whether the onboard radio (hci0) is enough, and whether scanning on it hurts
  audio.
- Packaging in the AGL image (recipe, systemd unit, the adapter's udev
  name). This waits until the adapter is chosen.

## Consequences

- One more daemon and one more gRPC socket.
- The bench capture (step 1) turns into test vectors in `crates/tpms`, and
  may change a formula.
- A wrong formula would show a wrong pressure. The "Imported, unverified"
  mark stays on screen until a gauge check, as for the engine's
  `IMPORTED_UNVERIFIED` signals.
