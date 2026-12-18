# CLAUDE.md

Guidance for Claude Code sessions in this repository. Read this first, then
[docs/PROJECT_PLAN.md](docs/PROJECT_PLAN.md) for the phase you are in and
[docs/ROADMAP.md](docs/ROADMAP.md) for what is done.

## What this project is

A Raspberry Pi 5 head unit running Automotive Grade Linux (AGL), built for one
truck: a **2007 Ford F-250 with the 6.0L Power Stroke**. It replaces the
aftermarket radio. It provides telemetry, media, navigation, cameras and logging.
The factory cluster and every safety system stay independent of it.

The ESP32 firmware in `firmware/esp32/` came first. It is now the auxiliary I/O
controller. Its on-truck findings are the most trustworthy vehicle data the
project has.

## Non-negotiable rules

### Vehicle data

1. **Never invent Ford CAN IDs, DIDs, formulas, response formats, device-tree
   settings or hardware compatibility claims.** If something is unknown, write
   **TODO** or **UNVERIFIED** and say how to verify it.
2. **Keep three claims apart:**

   | Claim | Meaning |
   |---|---|
   | `SAE` | Published J1979 formula |
   | `IMPORTED_UNVERIFIED` | From the Torque export, so the formula is untrusted |
   | `VERIFIED_ON_TRUCK` | Has an entry in [docs/diagnostics/VERIFICATION_LOG.md](docs/diagnostics/VERIFICATION_LOG.md) |

   Agreement with Torque proves the transport works, not the scaling.
3. **Read-only vehicle access (ADR-007).**
   - Nothing transmits on the vehicle bus at boot. The one exception is the
     owner's `CAN_AUTO_ACTIVE=1`, and then only after a clean listen-only
     check (ADR-0007 amendment, 2026-11-10).
   - Passive or listen-only is the default.
   - Diagnostic transmit needs an explicit config opt-in.
   - Write, control, flash, routine and DTC-clear services are refused in code.
   - Never implement ECU programming, immobilizer bypass or actuator control.
4. **Stale data is never shown as current.** Show the last good value, its age,
   and a visible stale warning. Computed signals (EOT−ECT delta, boost) are only
   valid while every input is valid.
5. **The UI never talks to CAN or adapters.** All vehicle I/O goes through
   `services/vehicle-gateway` and its versioned API.
6. **Never connect 12 V vehicle signals to Pi GPIO.** Use protected or
   opto-isolated inputs. Any wiring change is documented in `docs/wiring/` and
   needs a person to verify it before installation.

### Honesty about testing

7. **Never claim hardware testing that didn't happen.**
   - Mark results `[SIM]` (simulated), `[BENCH]` or `[TRUCK]`.
   - A feature is "hardware-tested" only with a log entry in `docs/hardware/` or
     `docs/diagnostics/`.
8. **No placeholders that look like working code.** Unimplemented screens and
   services say so on screen or in the log.
9. **Keep the simulator working.** The default test suite never needs the truck
   or any hardware.

### Thresholds

10. **Warning thresholds are configuration, labelled as examples.** Never encode
    a threshold as universally correct.

## Layout

```
firmware/esp32/      PlatformIO firmware (C++17); auxiliary controller, ELM reference implementation
firmware/knob-display/ ESP32-S3 round gauge and volume knob (ADR-0044)
shared/signals/      signal registry (YAML); imports/torque/exportedPIDs.csv
shared/proto/        versioned gRPC/protobuf API (f250.<domain>.v1); `make proto` regenerates Dart
crates/              Rust libraries: elm (MX+ client), telemetry, powerstroke-sim, proto, sd-notify, camera-policy, recording, daylight, clock-sync, gpsd, geocode, evdev, tpms
services/            Rust daemons: vehicle-gateway, recorder, power-manager, camera-manager, navigation, usb-export, audio-manager, knob-link, tts, gps-clock, network, tpms
apps/infotainment/   Flutter UI, 800×480 (simulated data source today)
simulator/           Power Stroke scenarios (f250.scenario.v1) + Dart engine; Rust transport in Phase 3
agl/                 AGL Stage 1: release pin, boot config, rootfs files, target scripts; meta-f250 in 5.4
tools/               pid-importer, can-monitor, search-index, diagnostics, mechanical/, maps/ and dev/ helpers
mechanical/          printable parts, built in Autodesk Fusion from parameters: head-unit/, the display's dash mount (ADR-0047)
docs/                architecture/ (ADRs), hardware/, wiring/, setup/, safety/, diagnostics/, esp32/
```

Libraries go in `crates/` and daemons in `services/` (ADR-008).

## Commands

| Command | What it does |
|---|---|
| `make help` | List targets |
| `make setup` | Install and check development tools on macOS (Homebrew) |
| `make test` | Every test available in this environment |
| `make lint` | Link check, plus Rust/Flutter/proto lint once those exist |
| `make fw-test` | ESP32 host tests (`pio test -e native`) |
| `make fw-build` | ESP32 firmware build |
| `make knob-test` / `make knob-build` / `make knob-fonts` | Knob display host tests / its ESP32-S3 firmware build / regenerate the dial's fonts (ADR-0044; needs Node) |
| `make sim-test` | Scenario simulator tests (Dart) |
| `make ui-test` / `make ui-lint` | Flutter tests / analyzer |
| `make ui-web` | Dashboard in a browser at http://127.0.0.1:8250. Add `SCENARIO=<id> START=<s>` to jump into a scenario |
| `make sim` | Rust gateway, navigation (simulated; routes once `make route-region` has run; online with `MAPBOX_ACCESS_TOKEN`, ADR-0052), audio-manager (a simulated phone), network (made-up Wi-Fi) and tpms (made-up tyre sensors, `TPMS_SCENARIO=`; ADR-0057) + macOS app over gRPC. `make gateway` / `make navigation` / `make audio` / `make network` / `make tpms` / `make console` run one alone |
| `make map-test-pattern` | A test-pattern map (not map data) at `/tmp/f250/maps/map.pmtiles` for `make ui`/`make sim`; needs Pillow and `pmtiles`. See [docs/setup/maps.md](docs/setup/maps.md) |
| `make map-region BBOX=w,s,e,n MAXZOOM=n` / `map-check` | A real map of a region from OpenStreetMap data into `build/maps/region.pmtiles` and `/tmp/f250/maps/map.pmtiles`: vector by default (a Protomaps extract the dashboard draws; ADR-0032), or raster with `MAP_ARGS=--format=webp` (rendered by tileserver-gl in Docker; ADR-0031). `ESTIMATE=1` prints size per zoom only, `YES=1` allows >100k tiles. `map-check MAP=...` checks a file with the dashboard's reader |
| `make map-stick STICK=/Volumes/<name>` / `map-import-dev` | Write the map (`MAP=`, default `build/maps/region.pmtiles`; `ROUTING=` and `SEARCH=` add routing and search data) and its checksum onto an exFAT USB stick, which the Pi imports onto its data drive when plugged in (ADR-0033). `map-import-dev` runs that import into `/tmp/f250/maps/` for `make ui` |
| `make route-region REGION=<geofabrik path>` | Valhalla routing data for a region (e.g. `north-america/us/kansas`; several separated by spaces) from Geofabrik's OpenStreetMap extract, built in Valhalla's pinned Docker image into `build/routing/valhalla_tiles.tar` and `/tmp/f250/routing/`, where `make navigation`/`make sim` route with Valhalla in Docker (ADR-0035). See [docs/setup/maps.md](docs/setup/maps.md#routing) |
| `make search-region REGION=<geofabrik path>` | The offline address search index for a region from the same Geofabrik extract (`tools/search-index`; with osmium, each result's state), into `build/search/search.sqlite` and `/tmp/f250/search/` for `make navigation`/`make sim` (ADR-0038). `SEARCH_ARGS="--bbox=W,S,E,N --name=..."` clips it. See [docs/setup/maps.md](docs/setup/maps.md#search) |
| `make map-assets` | Regenerate the vector map's styles, icons and fonts in `apps/infotainment/assets/map/` from pinned inputs (ADR-0032); needs Node and curl |
| `make rust-test` / `make rust-lint` | Cargo workspace tests / fmt + clippy (needs `protoc`) |
| `make pi-setup` / `pi-build` / `pi-run` | On the Pi (Raspberry Pi OS, Phase 3.5): install the tools, release-build, run gateway + recorder + app. `pi-run` uses the simulator unless `TRANSPORT=obdlink` or `TRANSPORT=can`, and polls only with `TRANSMIT=1`. `CAPTURE=1` also candumps `can0` into the session. See [docs/setup/raspberry-pi.md](docs/setup/raspberry-pi.md) |
| `make pi-start` / `pi-stop` / `pi-status` | On the Pi, over SSH: `pi-run` as a transient systemd service on tty7 (an SSH login has no seat, so `cage` can't take the screen from it) |
| `make pi-can CMD=status\|listen\|active\|down\|capture\|flash` | On the Pi: the USB CAN adapter (`tools/pi/can.sh`; listen-only unless `active`). Then `TRANSPORT=can` for `pi-run`/`pi-start`. See [docs/setup/can.md](docs/setup/can.md) |
| `cargo run -p pid-importer -- import [--out FILE]` / `check` | The Torque export against the registry: every row in the registry, new (as `IMPORTED_UNVERIFIED`, disabled YAML) or rejected and why; `check` fails on drift. See [shared/signals/README.md](shared/signals/README.md#importing-the-torque-export) |
| `cargo run --release -p can-monitor -- census\|pids\|correlate\|csv LOG` / `diff A B` | Analyse a `candump` capture offline (a file, or a capture folder's parts): census, PID answers decoded with the registry, broadcast-vs-PID fits, CSV, and the bits and bytes that differ between two captures. See [docs/setup/can.md](docs/setup/can.md#analysing-a-capture) |
| `make mech-test` / `mech-fusion` / `mech-stl` | The head unit's parameters against the display's drawing (no Fusion) / build the parts in the open, empty Fusion design through its MCP server and check them / export the STLs into `build/mechanical/` and check them. See [mechanical/head-unit](mechanical/head-unit/README.md) |
| `make ui` / `make ui-macos-build` | Dashboard as a macOS window / just build it (needs Xcode; the Makefile sets `DEVELOPER_DIR` if `xcode-select` points at the Command Line Tools) |

Also: `make proto` (regenerate the Dart gRPC client) and `make linux-test` (Rust
in Docker, including the RFCOMM build and camera-manager's GStreamer tests). AGL: `make agl-image`, `make deploy PI=<host>`
(`deploy-build` to build only), `make update PI=<host>` (our image's packages from
the last `agl-build`, no reflash; ADR-0056), `make logs PI=<host>`, `make agl-test`; see
[docs/setup/agl.md](docs/setup/agl.md). Yocto builds: `make build-vm` (a Lima VM
kept entirely in `~/agl-build-vm`) and `make agl-build`;
see [docs/setup/linux-build-host.md](docs/setup/linux-build-host.md).
How to run the gateway, the MX+ flags and the recorder: [docs/setup/gateway.md](docs/setup/gateway.md).

Test and lint targets for components that don't exist yet print `skip:` and exit 0.
Run targets exit non-zero until their phase lands, or when their inputs are
missing (`deploy` and `logs` without `PI=`). No target pretends to have run.

## Toolchain pins

| Tool | Pin | Why |
|---|---|---|
| Flutter | **3.38.3** (`.fvmrc`) | Matches the engine in the AGL Vimba 22.0.0 Pi 5 image |
| Rust | `rust-toolchain.toml` | |
| AGL | Vibrant Vimba 22.0.x, Yocto 6.0 "Wrynose" | ADR-001 |

Yocto builds need a Linux x86_64 host (ADR-004), not the Mac.

## Testing expectations

- Run the relevant tests after every meaningful change. Run `make test` before
  committing.
- New logic ships with tests:
  - parsers and decoders: test vectors, using verified captures where they exist
  - state machines: every transition
  - UI: 800×480 layout, touch targets ≥ 60 px, alerts visible on every screen
- Simulate faults rather than skipping them: stale PIDs, link loss, invalid
  frames.

## Working conventions

- Inspect before changing. Verify external facts against current official
  documentation, and record the source and status (verified, forum, unverified,
  conflicting) in `docs/hardware/compatibility-matrix.md` or an ADR.
- Record significant decisions as ADRs in `docs/architecture/adr/`.
- Update `README.md`, `docs/ROADMAP.md` and the relevant docs when the
  architecture or status changes.
- Use conventional commits (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`,
  `build:`, `ci:`).
- Commit when a step is complete and tested. Never push unless asked.
- Ask the owner only about real hardware details or irreversible decisions.
  Decide routine software choices and document them.
