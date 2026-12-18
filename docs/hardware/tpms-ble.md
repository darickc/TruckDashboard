# Bluetooth tyre pressure (TPMS) for the truck and the trailer: research

- **Status:** Research (2026-12-17). The software is built on simulated
  sensors (2026-12-18, owner: "Start building"):
  [ADR-0057](../architecture/adr/0057-bluetooth-tyre-pressure.md),
  `crates/tpms`, `services/tpms` (`f250.tpms.v1`) and the dashboard's Tyres
  screen, all `[SIM]`. Nothing bought yet and no sensor heard: steps 1–3
  below still decide the chip, the formulas, the adapter and the repeater.
- **Asked by:** the owner, about the Hyphoon kit with four external sensors
  (Amazon ASIN B0HHFK2BLL), for the truck and the trailer. On 2026-12-18 the
  owner proposed the [B-Qtech kit](#second-candidate-the-b-qtech-8-sensor-kit)
  instead: 8 sensors, 0–200 psi, a repeater. The trailer has **4 tyres**
  (owner, 2026-12-18), so 8 sensors cover the truck and the trailer with no
  spare.

Status letters as in the [compatibility matrix](compatibility-matrix.md):
**V** official or maker source, **F** forum or secondary source,
**U** unverified, **T** tested here with a log entry.

## Summary

1. **This is possible without touching the vehicle bus.** Cheap BLE TPMS
   sensors broadcast their readings in BLE advertisements. A listener decodes
   them without pairing or transmitting anything to the sensor. ADR-0007 is
   about the vehicle bus, and TPMS doesn't use it (F, see the decoders below).
2. **What format the Hyphoon sensors send is unknown.** Its Amazon page
   wouldn't load here, and Hyphoon publishes no protocol. The open-source
   decoders know at least nine sensor families. The best documented is a
   cheap 7-byte sensor that advertises as "BR", decoded by three projects,
   including the owner's link (upiir). The first step is to capture the kit's
   advertisements and match them to a family (U).
3. **The pressure range has to be checked before buying.** The kit is sold
   "for Cars & SUVs". An F-250's LT tyres usually run much higher than a car's
   (load range E sidewalls are commonly rated to 80 psi). A sensor that tops
   out near a car's range would read wrong or alarm on this truck. Read the
   door placard and the sidewalls, and compare them with the kit's rated range
   (U).
4. **Range to the trailer's tyres is the hard part.** Trailer TPMS kits from
   every maker found ship with, or recommend, a repeater for trailers.
   Hyphoon doesn't list one. The Pi sits in the dash behind a steel cab, and
   its one radio also carries Wi-Fi, A2DP and calls. The plan below adds a
   **USB Bluetooth adapter on an extension at the rear of the cab**, used
   only for TPMS (U until measured).
5. **The phone app and the dashboard can both listen at once**, if the
   sensors are advertisers like the known families: an advertisement is a
   broadcast. Nothing needs to pair with the Pi (U for Hyphoon).

## The Hyphoon kit

Amazon's page returned HTTP 503 to a fetch and the browser pane is not allowed
on amazon.com, so everything here is from search-result titles, a review
roundup and the app's store listing. **Read the actual listing before
buying**: the sensor's pressure range, its battery, and whether single sensors
are sold.

| Fact | Status | Source |
|---|---|---|
| Kit: four external (valve-cap) sensors, Bluetooth, "for Cars & SUVs"; Apple CarPlay and iOS app alerts; the AU listing also says Android and Android Auto | F | Search-result titles for [amazon.com](https://www.amazon.com/Hyphoon-Pressure-Monitoring-Bluetooth-Compatible/dp/B0HHFK2BLL) and [amazon.com.au](https://www.amazon.com.au/Hyphoon-Pressure-Monitoring-Bluetooth-Compatible/dp/B0HHFK2BLL) |
| Model name "Hyphoon M11"; a spare tyre needs its own sensor | F | [Pro Auto Talk roundup](https://proautotalk.com/best-bluetooth-tpms-systems/) |
| Android app `tech.hyphoon.tpms`: "compatible BLE TPMS sensors", sold separately; pressure, temperature, battery, last reading time; keeps receiving broadcasts in the background; no account; data stays on the phone | F (a search summary; the Play page returned no content to a fetch) | [Google Play](https://play.google.com/store/apps/details?id=tech.hyphoon.tpms) |
| Pressure range, accuracy, battery type and life, update interval, waterproofing, FCC ID | **U**: not found | Read the listing or the box |
| Which advertisement format (family below) the sensors use | **U** | Capture it (step 1) |
| Whether Hyphoon sells single sensors (the trailer needs 2 or 4 more) | **U** | Listing or seller |
| Hyphoon also sells two-sensor motorcycle kits | F | [Amazon](https://www.amazon.com/Hyphoon-Motorcycle-Bluetooth-Pressure-temperature/dp/B0GYR9XDZS) |

The store listing's phrase "compatible BLE TPMS sensors" suggests the app
reads a common white-label format rather than its own. That is a guess (U).

## Second candidate: the B-Qtech 8-sensor kit

Owner's link (2026-12-18): Amazon ASIN B0HCBTR646. Amazon returned HTTP 503
to fetches here, so the owner pasted the listing's "About this item" text
(2026-12-18). The rows marked V are the seller's claims from that text.

| Fact | Status | Source |
|---|---|---|
| 8 external alloy sensors, IP67, user-replaceable batteries; "0–200 PSI monitoring range and ±1.5 PSI" accuracy | V (seller's claim) | Listing text, pasted by the owner |
| App only: Bluetooth to iOS and Android, "no need for extra displays, wiring harnesses or auxiliary equipment" | V (seller's claim) | same |
| "The dedicated **ITPMS APP**", with "3 flexible pairing methods", units PSI/BAR/Kgf/kPa, alarm settings, tyre-rotation calibration | V (seller's claim) | same |
| A "signal repeater" for long-distance reception; switchable 2/4/6/8-wheel modes, up to 40 tyres | V (seller's claim) | same |
| Six alarms: leak, low, high, temperature, low sensor battery, sensor failure | V (seller's claim) | same |
| The three pairing methods are probably a 6-character code, the QR code and automatic, as another B-Qtech ITPMS listing describes | F | [Walmart](https://www.walmart.com/ip/Motorcycle-Tire-Pressure-Monitoring-System-Temperature-Alarm-Wireless-TPMS-2-Black-External-Sensors-Motorcycle-Ebike-Bicycle/14755023455) |
| Not in the listing: the repeater's power, mounting and range; the battery type and life; the update interval; the Bluetooth version | **U** | The manual in the box |
| That "ITPMS" is the same app as the decoded "ITPMS (K)" (`com.zl.dev.tire.itpms`), and which of its two chips this kit has | **U** | The app's store page; a capture (step 1) |

Other B-Qtech app-only kits name the **DJTPMS** app instead (search summaries,
F), so B-Qtech uses more than one supplier. This kit's listing names ITPMS.

**Both apps belong to sensor families that are already decoded. This kit's
is most likely the second:**

- **DJTPMS** ([Zen3515/djtpms](https://github.com/Zen3515/djtpms), a Home
  Assistant integration): "uses passive Bluetooth scanning only and does not
  connect to the device". Its code (`custom_components/djtpms/ble.py`,
  `const.py`, read 2026-12-18) reads a 12-byte payload: battery V × 10,
  temperature °C as a signed byte, **absolute pressure in kPa** as a
  big-endian 16-bit value (gauge = absolute − 101), and a CRC-8 (polynomial
  0x2F, initial 0xDF) that the code checks over the company ID and the four
  value bytes. Unlike the "BR" sensors, these frames can be checked. The
  company ID changes from frame to frame, so the code accepts any payload whose
  CRC passes. A gauge pressure of 200 psi is about 1,380 kPa; absolute, about
  1,480, which fits easily in 16 bits.
- **ITPMS (K)**, the "WODHMIEY" sensors
  ([tpms_ble#27](https://github.com/bkbilly/tpms_ble/issues/27), decoded as
  bkbilly's Type D): company ID 0x00AC, service UUID 0xFBB0, and the sensor's
  address reversed at the end of the frame. Pressure is a byte plus an
  overflow bit × 3.144 kPa ("confirmed via decompiled app source", by the
  issue's author). That's at most 511 × 3.144 ≈ 1,607 kPa (about 233 psi) in
  steps of about 0.46 psi (my arithmetic, U). **That fits the listing:** 200
  psi is about 1,379 kPa, or a raw value of about 439, inside 9 bits, and a
  0.46 psi step is finer than the claimed ±1.5 psi. The example frame (160 kPa
  matching the app's 1.60 bar) suggests the value is gauge pressure. Both
  points are U until a capture. A second chip sold under the same name
  (company ID 0x0969) carried no readings in its advertisements and may need
  a GATT connection. Nobody has decoded that one. **Which chip this kit has
  is the deciding question.**

**"It pairs with the app"** probably means the app's binding step: scan the
sensor's QR sticker or type its code to put it on a wheel. In both decoded
families that binding is only in the app. tpms_ble's maintainer: "The add
device doesn't do anything. The devices are auto discovered." So pairing in
the app doesn't stop the Pi from listening, **unless** the kit has the
GATT-only chip, or the repeater is a receiver the phone connects to rather
than a relay. That is the first thing to check (step 1).

**The repeater** is the open question for the Pi. Bluetooth TPMS repeaters
from Dill and Dynamic take 12 or 24 V and extend the sensors' range; the
Dynamic one "needs no pairing"
([Dill manual](https://www.dillvalves.com/wp-content/uploads/1604%20&%201606%20BLE%20TPMS%20User's%20Guide.pdf),
[Dynamic manual](https://info.johndow.com/hubfs/Dynamic%20BLE%20TPMS%20App%20Manual%202%2017%2023.pdf)).
Others relay 433.92 MHz radio rather than Bluetooth
([Totem](https://totemtek.com/products/tires-management/tpms/tpms-signal-repeater-strengthen-tpms-to-longer-distance-for-more-tires/)).
How B-Qtech's works is **U**. A capture at the dash with the repeater on and
off settles it. If it re-broadcasts the sensors' frames, the Pi gets them like
the phone does and the extra USB adapter may not be needed. If it's something
else, the plan below (an adapter at the rear of the cab) still holds.

**What the listing photo shows** (owner, 2026-12-18): a small sealed box
with four mounting ears, a wireless symbol and one push button, on a lead
that ends in two bare wires, red and black. So:

- **It has no data wire.** It talks only by radio, and nothing connects it
  to the Pi. Its supply is its only wiring.
- **The button suggests the repeater has its own setup step**, probably
  learning the sensors (U: the manual says). If it learns them and
  re-transmits, the Pi may hear each sensor twice, directly and through the
  repeater, possibly under the repeater's address. The decoder should take a
  sensor's identity from the payload (the decoded ITPMS frame carries the
  sensor's own address at its end) and drop duplicates, not trust the
  sender's address.
- **Its supply voltage, current draw and fuse are not stated** (U). Read the
  manual before wiring it. "Red = +, black = −" is the usual convention, but
  check the manual too.

Wiring it is a change to the truck's wiring, so it follows rule 6: write it
up in [docs/wiring/](../wiring/README.md) (source, fuse, route, ground) and
have a person check it before it's installed. Things to decide then, not
now:

- **Switched or constant power.** On a switched circuit it can't drain the
  battery while the truck is parked, and the sensors only matter when
  driving. Constant power would only make sense if its draw is tiny.
- **Where it sits.** Other makers mount theirs outside, between the rear
  axle and the cab or the trailer tongue. Here, somewhere on the truck that
  is about halfway to the trailer's rear tyres and has a fused supply. The
  range test (step 2) decides whether it's needed at all, and where.
- **Not powered from anything of the head unit's.** It's a vehicle accessory
  on its own fused circuit, like the repeaters other kits sell, not a load on
  the Pi's DCDC-USB supply.

**Address rotation:** one integrator says DJTPMS sensors change their
Bluetooth address and identifies a wheel by the payload instead
([Muse Gadget](https://www.skytech.co.th/muse-gadget/how-it-works/), F).
djtpms's README leaves six bytes of the frame unlabelled; one of them may be
the sensor's ID. If addresses rotate, binding by address (design point 3)
won't work.

**Compared with Hyphoon:** B-Qtech gives 8 sensors (the truck plus the
4-tyre trailer), 0–200 psi and a repeater, and its ITPMS app matches a
decoded family whose pressure field covers that range. Hyphoon gives 4
sensors, an unknown range, no repeater and an unknown format. **B-Qtech is the
better fit.** The risk: if its sensors turn out to be the ITPMS chip that
carries no readings in its advertisements, the Pi would have to connect to
each sensor, and nobody has decoded that yet. Keep the return window open
until step 1 is done.

## How BLE TPMS sensors talk

None of this is official: each format below is reverse engineered by the
project that decodes it. Pressure and temperature formulas are often fitted
to a few gauge readings (F).

[bkbilly/tpms_ble](https://github.com/bkbilly/tpms_ble), a Home Assistant
integration, listens passively ("passive connection") and decodes nine
families, told apart by service data, service UUID, local name or Bluetooth
SIG company ID (`custom_components/tpms_ble/tpms_parser/parser.py`, read
2026-12-17):

| Type | App it matches | Identified by |
|---|---|---|
| A | TPMSII | company ID 256, 16-byte manufacturer data |
| B | SYTPMS | service UUID `000027a5-…` |
| C | Michelin TMS | company ID 2088 |
| D | ITPMS (K), LYTPMS ("WODHMIEY") | company ID 172 |
| E | FOBO TPMS | service data UUIDs `…0126`, `…012a`, `…ee00`; company ID 295 |
| F | HRTPMS | service UUID `0000a827-…` |
| G | Ai TPMS (AI-8000) | name starts `AI-`, or address starts `12:30:AF` |
| H | TC.TPMS | service UUID `0000a828-…` |
| I | PressureTech | company ID 4246 or 4263 |

Other decoders: Tesla-protocol sensors (Autel MX-Sensor BLE and clones,
company ID 0x022B) in
[anufryieu/tesla-tpms-ble](https://github.com/anufryieu/tesla-tpms-ble); a
7-byte SYTPMS-style format with an unknown 16-bit checksum in
[matthewgream/BluetoothTPMS](https://github.com/matthewgream/BluetoothTPMS);
SY-4300 and YC-0001 in
[aveshev/persistent-tpms#183](https://github.com/aveshev/persistent-tpms/pull/183);
and a motorcycle sensor whose company ID changes in every advertisement in
the [DJTPMS release](https://community.home-assistant.io/t/release-djtpms-tire-pressure-monitoring-system-using-ble/983523).

### The 7-byte "BR" sensors (SYTPMS-style)

Three independent sources describe the same cheap AliExpress cap sensor, so
this family is the best documented and the most likely to show up in a no-name
kit. It is still U for Hyphoon until a capture shows the same bytes.

[upiir/arduino_tpms_tire_pressure](https://github.com/upiir/arduino_tpms_tire_pressure)
(owner's link, 2026-12-17) reads four of them on a Seeed XIAO ESP32-S3 with
the Arduino-ESP32 `BLEDevice` classes. It only scans, never connects
(`setActiveScan(true)`, interval 100, window 99, back-to-back 5 s scans).
It picks a sensor by advertised name `"BR"`, then by its hard-coded address
(the four are `4a:xx:00:00:xx:xx`), and reads the 7-byte manufacturer data
(`ARDUINO_esp32s3_tpms_tire_pressure.ino`):

| Byte | upiir's reading | Example `80 1f 1a 00 92 14 74` |
|---|---|---|
| 0 | status, ignored | `80` |
| 1 | battery, V × 10 | `1f` = 3.1 V |
| 2 | temperature, °C, no offset | `1a` = 26 °C |
| 3–4 | pressure, psi × 10, big-endian | `0092` = 14.6 psi |
| 5–6 | checksum, ignored | `14 74` |

The same layout fits matthewgream's example (`80 1e 18 00 97 a4 92` → 3.0 V,
24 °C) and bkbilly's Type B, which keys it on service UUID `000027a5-…`
(bkbilly reads bytes 0–1 as the company ID, so its "voltage" is the company
ID's high byte, which is the same byte).

**The sources disagree on the pressure's zero.** upiir shows the raw value as
psi (14.6 psi in the example). bkbilly subtracts 145 (`(raw − 145) / 10`),
and matthewgream's example decodes to 0.6 psi, which is raw 151 − 145. An
unmounted sensor reading about one atmosphere (14.5–14.7 psi) suggests the
field is **absolute pressure** and tyre (gauge) pressure is `raw/10 − 14.5`
(my reading of the three examples: U). Taking upiir's formula as it is would
read about 14.5 psi high on every tyre. Settle it with a gauge (step 1).

The 16-bit field doesn't limit the range; the sensor's own rating does. The
checksum algorithm is unknown (matthewgream), so frames can't be checked yet;
a decoder has to reject implausible values instead.

upiir's sketch also shows that **an ESP32 can be the receiver.** That matters
for the trailer: see design point 2.

Things these sources agree on, and what they mean for this project:

- **Units differ between families.** Some report absolute pressure and
  subtract an atmosphere; some offset kPa or psi. One formula per family,
  tested against a gauge, as for any `IMPORTED_UNVERIFIED` signal.
- **Some sensors go quiet or cache readings while parked.** The WODHMIEY
  report says so ([tpms_ble#27](https://github.com/bkbilly/tpms_ble/issues/27)).
  A quiet sensor is normal when parked and a fault when driving. The
  dashboard has to show the reading's age either way, never an old reading as
  current (rule 4).
- **Battery is sometimes only a voltage.** A percentage is a curve someone
  fitted (bkbilly's runs 2.6 V = 0 % to 3.3 V = 100 %).

## Range to the trailer

| Finding | Status | Source |
|---|---|---|
| ASA (iN-Command) had no range figure without its repeater and says always to use it for trailers | F | [etrailer Q&A](https://www.etrailer.com/question-730597.html) |
| Repeaters are mounted outside, between the rear axle and the cab or king pin (iN-Command, TireMinder), or inside (CURT); iN-Command's needs 12/24 V | F | etrailer listings and Q&A, above |
| Dill sells a repeater for its Bluetooth kit; Schrader's AirCheck BLE kit claims up to 738 ft with its range extender (maker claim) | F | [Dill repeater](https://tirerack.com/tpms/dill-tpms-signal-repeater-for-dill-tpms-kit), [Schrader kit](https://www.tirerack.com/tpms/schrader-aircheck-ble-4-sensor-retrofit-tpms-kit-with-range-extender) |
| How far a Hyphoon sensor reaches from a trailer wheel to the dash, through the cab | **U** | Measure (step 2) |

A repeater for a phone app is no use to the Pi unless it re-broadcasts the
sensors' own advertisements. Most are sold for one maker's display. Moving the
**receiver** back is simpler: a USB Bluetooth adapter on a USB extension,
behind the rear seat or under the rear window.

## The Pi's radio

| Fact | Status | Source |
|---|---|---|
| BlueZ 5.86 on the image; Bluetooth belongs to BlueZ, and audio-manager owns pairing | V | [matrix](compatibility-matrix.md), [ADR-0023](../architecture/adr/0023-bluetooth-belongs-to-bluez.md), [ADR-0039](../architecture/adr/0039-audio-manager.md) |
| `bluer` 0.17 is already a dependency (vehicle-gateway's RFCOMM feature) | V | `services/vehicle-gateway/Cargo.toml` |
| bluer offers a discovery filter (`DiscoveryTransport::Le`, `duplicate_data: true` so that every advertisement updates `ManufacturerData`/`ServiceData`) and an advertisement monitor (`AdvertisementMonitorManager1`) | V | bluer API docs (Context7, `/bluez/bluer`) |
| Whether the AdvertisementMonitor API needs `bluetoothd --experimental` on 5.86 (the image already runs it for cover art) and whether the Pi's controller supports passive monitor offload | **U** | Read BlueZ 5.86's `doc/`; try it on the bench Pi |
| Whether continuous LE scanning on the onboard radio breaks up A2DP, calls or Wi-Fi | **U** | Bench check: scan while streaming and on a call. A second adapter (below) avoids the question |
| BlueZ discovery is active scanning by default (it sends scan requests to advertisers). That isn't the vehicle bus, so ADR-0007 doesn't cover it; it still has to be written down | V (BlueZ behaviour) / decision pending | — |

## Proposed design (to confirm once the sensors are captured)

Follows the existing rules. Built in software on simulated sensors
(ADR-0057, `[SIM]`); points 2 and 8's knob mark aren't.

1. **A daemon, `services/tpms`**, beside `gps-clock` and `knob-link`, with
   the decoders in **`crates/tpms`** (ADR-0008). It listens on a configured
   adapter (`TPMS_ADAPTER=hci1`) and serves `f250.tpms.v1` over gRPC. The
   UI reads it like every other service (rule 5). It never pairs, connects
   to or writes to a sensor.
2. **A USB Bluetooth adapter just for TPMS** (`hci1`), on an extension near
   the rear of the cab. This keeps the onboard radio for the phone and Wi-Fi
   and puts the receiver closer to the trailer. If step 2 shows the onboard
   radio reaches every wheel and step 3 shows no audio dropouts, skip it.
   If even the rear of the cab is too far, the alternative is an ESP32
   receiver (as in upiir's sketch) farther back, sending decoded frames to
   the Pi over USB or Wi-Fi. That's another box to power and protect, so
   only if a measurement calls for it. It must never forward over CAN.
3. **Sensors are bound by ID, in configuration:** truck LF, RF, LR, RR
   (not the spare: owner, 2026-12-18) and trailer positions, with the trailer as its own
   profile that can be off (no trailer hitched). The ID is the Bluetooth
   address, or a sensor ID in the payload if the family rotates addresses
   (DJTPMS may; see the B-Qtech section). A sensor heard but not configured
   is listed in Settings with its ID, for binding. It is never shown on a
   wheel.
4. **Every reading carries its age.** Stale after a configurable time with
   the truck moving (sensors may be quiet when parked, so parked readings
   show their age, not a fault). Stale is drawn as stale (rule 4).
5. **Thresholds are configuration, labelled as examples** (rule 10): a cold
   target per axle from the door placard and the trailer's sidewalls, low
   and high limits, fast-leak rate, temperature. Truck and trailer have
   different targets.
6. **Provenance:** a family's formula starts out `IMPORTED_UNVERIFIED` (it
   comes from a reverse-engineered decoder). Each position becomes
   `VERIFIED_ON_TRUCK` with a [VERIFICATION_LOG](../diagnostics/VERIFICATION_LOG.md)
   entry comparing it with a calibrated gauge, cold.
7. **Simulator:** recorded advertisements as test vectors in `crates/tpms`,
   and a simulated TPMS source in `make sim` (a slow leak, a sensor that goes
   quiet, a trailer unhitched), so `make test` never needs a sensor (rule 9).
8. **Screens:** a truck/trailer tyre layout, and the existing alert banner
   for low, high, fast leak and lost sensor on every screen. The knob
   display could show a single "tyres OK / check" mark. Both are UI details
   for later.

The factory side stays as it is: the Torque export has Ford TPMS DIDs
`22 2813`–`2816` on header `726` (`IMPORTED_UNVERIFIED`,
[FORD_6_0_PIDS.md](../diagnostics/FORD_6_0_PIDS.md)). Whether this 2007
truck has a TPMS module answering there is **unknown**. If it does, it reads
the factory wheel sensors and not the trailer, so it doesn't replace this.

## Steps, in order

1. **[BENCH] Capture the sensors' advertisements** before writing any code:
   with the kit's sensors on a tyre or a pump at known pressures,
   `btmon` on the bench Pi (or a BLE scanner app on the phone) while the
   Hyphoon app shows the readings. Record the address, the manufacturer or
   service data, and the app's pressure, temperature and battery for each
   frame in [bench-log.md](bench-log.md). Match it to a family above, or
   decode a new one. Two or more pressures per sensor are needed to check a
   formula. For the B-Qtech kit, look first for company ID 0x00AC with
   service UUID 0xFBB0 (the decoded ITPMS chip) or company ID 0x0969 (the
   undecoded one). Also check: whether readings keep coming after the app has bound
   the sensors and while the phone's app is closed (they're advertisements,
   not a connection); whether the address stays the same across frames; and,
   with the repeater powered and then unpowered, whether it re-broadcasts the
   sensors' frames or shows up as a device of its own.
2. **[TRUCK] Range:** with the trailer hitched, log RSSI and gaps between
   advertisements for each trailer sensor at the dash (onboard radio) and at
   the rear of the cab (USB adapter), driving, not only parked.
3. **[BENCH] Coexistence:** scan continuously on the onboard radio while
   streaming A2DP and during a call; listen for dropouts and check Wi-Fi.
4. ~~Write the ADR, then `crates/tpms`~~ Done on simulated sensors
   (ADR-0057, 2026-12-18). With the kit: add the captured frames to
   `crates/tpms`'s tests, fix a formula if a gauge disagrees, and log each
   position checked against a gauge in
   [VERIFICATION_LOG](../diagnostics/VERIFICATION_LOG.md) (then list it under
   `verified` in the limits file).

### Running it before the kit arrives

- `make tpms TPMS_SCENARIO=fast_leak` runs the service with simulated
  sensors; `make sim` runs it with the other services and the macOS
  dashboard (Gauges › Tyres). Scenarios: `normal`, `slow_leak`,
  `fast_leak`, `quiet_sensor`.
- On the bench Pi with a USB adapter: `tpms --listen
  unix:/run/f250-tpms/tpms.sock --adapter hci1` (or `hci0` to try the onboard
  radio). Its log names every sensor heard, every frame rejected and why, and
  any 0x0969 device, which answers step 1's first question. It isn't in the
  AGL image yet (ADR-0057, "Not decided yet").
- The owner's limits go in a JSON file passed with `--limits`; any field
  left out keeps the example. Pressures in psi:
  `{"truck_front": {"target_psi": 60}, "truck_rear": {"target_psi": 70},
  "trailer": {"target_psi": 50}}` (example numbers, not the placard).

## Questions for the owner

| Question | Blocks |
|---|---|
| The door placard's cold pressures, and the max pressure on the truck's and trailer's sidewalls | Choosing sensors with enough range; example thresholds |
| ~~How many trailer tyres?~~ **4** (owner, 2026-12-18). Still open: is it always the same trailer? | Trailer profiles |
| ~~Which app does the B-Qtech listing name, and does it confirm 0–200 psi with no separate display?~~ **ITPMS; 0–200 psi ±1.5; app only** (listing text, owner, 2026-12-18) | — |
| Once the kit arrives: the repeater's supply voltage, current and fuse from its manual, and what its button does | The repeater's wiring write-up |
| Metal or rubber valve stems on the truck and the trailer? Cap sensors add weight on the stem, and sellers commonly advise metal stems (U) | Installation |
| ~~Is the spare to be monitored?~~ **No** (owner, 2026-12-18) | — |
| Do you want the phone app as well, or only the dashboard? | Nothing technical; both can listen at once if the sensors only advertise |
