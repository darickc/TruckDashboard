# TruckDashboard — F-250 AGL head unit. `make help` lists targets.
#
# Test and lint targets cover only the components that exist. A component that
# hasn't landed yet prints a "skip" line saying which phase adds it, and exits 0.
# Run targets exit non-zero until their phase lands, so they can never look
# like they ran.

SHELL := /bin/bash
ROOT  := $(shell git rev-parse --show-toplevel)

PIO     ?= $(shell command -v pio 2>/dev/null || echo $(HOME)/.platformio/penv/bin/pio)
FLUTTER ?= fvm flutter
# Homebrew's rustup is keg-only; make cargo reachable without shell changes.
# On the Pi, rustup and fvm install into ~/.cargo/bin and ~/fvm/bin.
export PATH := $(shell brew --prefix rustup 2>/dev/null)/bin:$(HOME)/.cargo/bin:$(HOME)/fvm/bin:$(PATH)

FW_DIR  := firmware/esp32
KNOB_DIR := firmware/knob-display
APP_DIR := apps/infotainment
SIM_DIR := simulator/powerstroke

HAVE_CARGO   := $(wildcard Cargo.toml)
HAVE_APP     := $(wildcard $(APP_DIR)/pubspec.yaml)
HAVE_PROTO   := $(wildcard shared/proto/buf.yaml)

skip = @echo "skip: $(1)"

# If the active developer directory is the Command Line Tools but Xcode is
# installed, point Xcode builds at Xcode for this invocation only. (The
# permanent fix is: sudo xcode-select -s /Applications/Xcode.app/Contents/Developer)
XCODE_DEV := $(shell xcode-select -p 2>/dev/null | grep -q CommandLineTools && [ -d /Applications/Xcode.app ] && echo /Applications/Xcode.app/Contents/Developer)
XCODE_ENV := $(if $(XCODE_DEV),DEVELOPER_DIR=$(XCODE_DEV),)

# Simulator start point for ui / ui-web, e.g. SCENARIO=eot_ect_freeze START=110
SCENARIO ?= drive_cycle
START    ?= 0
WEB_PORT ?= 8250
# App data source: sim (in-app simulator) or gateway (services/vehicle-gateway).
SOURCE   ?= sim
GATEWAY  ?= tcp:127.0.0.1:50251
# Position: sim (the app's simulated receiver) or services/navigation's endpoint.
NAV      ?= sim
NAV_LISTEN ?= tcp:127.0.0.1:50253
# Bluetooth audio and the speakers (ADR-0039): sim (the app's simulated phone)
# or services/audio-manager's endpoint. `make sim` runs audio-manager's own
# simulated phone on AUDIO_LISTEN.
AUDIO    ?= sim
AUDIO_LISTEN ?= tcp:127.0.0.1:50254
# Wi-Fi (ADR-0052): sim (the app's made-up networks) or services/network's
# endpoint. `make sim` runs services/network's own simulated radio on
# NETWORK_LISTEN. Online navigation also needs MAPBOX_ACCESS_TOKEN in the
# environment of `make sim`/`make navigation`.
NETWORK  ?= sim
NETWORK_LISTEN ?= tcp:127.0.0.1:50255
# Tyre pressure (ADR-0057): auto (simulated beside the in-app simulator,
# none beside the gateway), sim, none, or services/tpms's endpoint. `make
# sim` runs services/tpms's simulated sensors on TPMS_LISTEN, in the
# scenario TPMS_SCENARIO: normal, slow_leak, fast_leak or quiet_sensor.
TPMS     ?= auto
TPMS_LISTEN ?= tcp:127.0.0.1:50256
TPMS_SCENARIO ?= normal
# A made-up phone call rings every SIM_CALL seconds on the simulated phone
# (the app's, or audio-manager's with `make sim`/`make audio`); empty: never.
# RING=afplay makes audio-manager's ring tone heard on the Mac.
SIM_CALL ?=
RING ?=
# The offline map (PMTiles, vector or raster; ADR-0030, ADR-0032);
# `make map-test-pattern` writes a raster one there. The macOS app's sandbox
# may read /tmp/f250/maps/ only.
MAP_FILE ?= /tmp/f250/maps/map.pmtiles
# The map import's status (ADR-0033), which the dashboard watches; on the Pi
# /run/f250-maps/status.json. `make map-import-dev` writes this one.
MAP_STATUS ?= /tmp/f250/maps/status.json
# `make map-region` (ADR-0031, ADR-0032): BBOX=west,south,east,north and MAXZOOM
# are required; ESTIMATE=1 prints tile counts and sizes only; YES=1 allows big
# builds; MAP_ARGS=--format=webp renders a raster map instead (Docker, Node).
MAP_OUT ?= build/maps/region.pmtiles
MAP     ?= $(MAP_FILE)
# Routing (ADR-0035): `make route-region REGION=north-america/us/kansas` builds
# Valhalla's tiles into ROUTING_TILES; navigation runs Valhalla in Docker on the
# Mac through tools/dev/valhalla-docker.sh.
ROUTING_TILES ?= /tmp/f250/routing/valhalla_tiles.tar
# Search (ADR-0038): `make search-region REGION=north-america/us/kansas` builds
# the index into SEARCH_INDEX for make navigation and make sim.
SEARCH_INDEX ?= /tmp/f250/search/search.sqlite
# Saved places and spoken directions (ADR-0040): places in NAV_STATE. Under
# `make sim` navigation sends prompts to audio-manager, which pauses the
# simulated music for them; its voice is silent unless VOICE names a program
# that speaks its last argument (VOICE=say for macOS's voice). `make
# navigation` alone speaks with VOICE itself (no music to pause).
NAV_STATE ?= /tmp/f250/navigation
VOICE   ?=
NAV_ROUTING = --valhalla tools/dev/valhalla-docker.sh \
              --valhalla-config services/navigation/valhalla/valhalla-3.9.1.json \
              --routing-tiles $(ROUTING_TILES) --run-dir /tmp/f250/nav \
              --search-index $(SEARCH_INDEX) --places-dir $(NAV_STATE)
SIM_DEFINES = --dart-define=SCENARIO=$(SCENARIO) --dart-define=SIM_START_S=$(START) \
              --dart-define=VEHICLE_SOURCE=$(SOURCE) --dart-define=GATEWAY=$(GATEWAY) \
              --dart-define=NAV=$(NAV) --dart-define=MAP_FILE=$(MAP_FILE) \
              --dart-define=MAP_STATUS=$(MAP_STATUS) --dart-define=AUDIO=$(AUDIO) \
              --dart-define=NETWORK=$(NETWORK) --dart-define=TPMS=$(TPMS) \
              --dart-define=SIM_CALL_S=$(SIM_CALL)

.PHONY: help setup doctor test lint \
        fw-test fw-build knob-test knob-build knob-fonts knob-esp32-off \
        rust-test rust-lint linux-test \
        proto proto-lint \
        ui ui-web ui-macos-build ui-test ui-lint sim-test \
        sim gateway navigation audio network tpms route-region search-region map-test-pattern map-region map-assets map-stick map-import-dev map-check console docs-lint \
        pi-setup pi-build pi-run pi-start pi-stop pi-status pi-can \
        agl-test agl-image deploy deploy-build update logs build-vm agl-build \
        mech-test mech-fusion mech-stl

help: ## List targets
	@grep -hE '^[a-z][a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | \
	  awk 'BEGIN {FS = ":.*## "}; {printf "  \033[1m%-12s\033[0m %s\n", $$1, $$2}'

# ---- environment ------------------------------------------------------------

setup: ## Install/check the macOS dev toolchain (Homebrew, rustup, fvm, buf)
	tools/dev/setup-macos.sh

doctor: ## Print tool versions without installing anything
	@echo "rustc:   $$(rustc --version 2>/dev/null || echo missing)"
	@echo "cargo:   $$(cargo --version 2>/dev/null || echo missing)"
	@echo "flutter: $$($(FLUTTER) --version 2>/dev/null | head -1 || echo missing)"
	@echo "protoc:  $$(protoc --version 2>/dev/null || echo missing)"
	@echo "buf:     $$(buf --version 2>/dev/null || echo missing)"
	@echo "pio:     $$($(PIO) --version 2>/dev/null || echo missing)"
	@echo "docker:  $$(docker --version 2>/dev/null || echo missing)"

# ---- aggregate --------------------------------------------------------------

test: fw-test knob-test sim-test rust-test ui-test agl-test mech-test ## Run every test available in this environment

lint: docs-lint rust-lint proto-lint ui-lint ## Run every linter available

# ---- ESP32 firmware (existing) ---------------------------------------------

fw-test: ## ESP32 host-side unit tests (no hardware)
	cd $(FW_DIR) && $(PIO) test -e native

fw-build: ## Build the ESP32 firmware
	cd $(FW_DIR) && $(PIO) run -e esp32dev

knob-test: ## Knob display host tests (ADR-0044; no hardware)
	cd $(KNOB_DIR) && $(PIO) test -e native

knob-build: ## Build the knob display's ESP32-S3 firmware (ADR-0044)
	cd $(KNOB_DIR) && $(PIO) run -e knob

knob-esp32-off: ## Flash the knob board's second ESP32 with a firmware that does nothing (no Bluetooth; USB-C turned over; PORT=/dev/cu.usbserial-...)
	@test -n "$(PORT)" || { echo "usage: make knob-esp32-off PORT=/dev/cu.usbserial-XXXX (the knob's CH340: USB-C plug turned over)"; exit 2; }
	cd $(KNOB_DIR) && $(PIO) run -e esp32-off -t upload --upload-port $(PORT)

knob-fonts: ## Regenerate the knob dial's fonts (src/fonts) from LVGL's Montserrat; needs Node
	cd $(KNOB_DIR) && $(PIO) pkg install -e knob && sh tools/make_fonts.sh

# ---- Rust (Phase 3) ---------------------------------------------------------

rust-test: ## Rust workspace tests
ifneq ($(HAVE_CARGO),)
	cargo test --workspace
else
	$(call skip,rust-test — no Cargo workspace yet (Phase 3))
endif

rust-lint: ## rustfmt + clippy
ifneq ($(HAVE_CARGO),)
	cargo fmt --all -- --check
	cargo clippy --workspace --all-targets -- -D warnings
else
	$(call skip,rust-lint — no Cargo workspace yet (Phase 3))
endif

linux-test: ## Rust tests inside Linux (Docker), including Linux-only code and camera-manager's GStreamer
ifneq ($(HAVE_CARGO),)
	docker run --rm -v "$(ROOT)":/src -w /src -e CARGO_TARGET_DIR=/tmp/target rust:1 bash -c \
	  "apt-get update -qq && apt-get install -y -qq protobuf-compiler libdbus-1-dev pkg-config \
	     libgstreamer1.0-dev gstreamer1.0-plugins-base gstreamer1.0-plugins-good >/dev/null && \
	   cargo test --workspace && cargo build -p vehicle-gateway --features rfcomm && \
	   cargo test -p camera-manager --features gstreamer"
else
	$(call skip,linux-test — no Cargo workspace yet (Phase 3))
endif

# ---- protobuf API (Phase 3) -------------------------------------------------

proto: ## Regenerate the Dart gRPC client (Rust is generated by crates/proto/build.rs)
ifneq ($(HAVE_PROTO),)
	cd shared/proto && PATH="$(ROOT)/.fvm/flutter_sdk/bin:$(HOME)/.pub-cache/bin:$$PATH" buf generate
else
	$(call skip,proto — no shared/proto/buf.yaml yet (Phase 3))
endif

proto-lint: ## buf lint
ifneq ($(HAVE_PROTO),)
	cd shared/proto && buf lint
else
	$(call skip,proto-lint — no protos yet (Phase 3))
endif

# ---- Flutter UI (Phase 2) ---------------------------------------------------

ui: ## Run the dashboard on macOS (800x480 window)
ifneq ($(HAVE_APP),)
	cd $(APP_DIR) && $(XCODE_ENV) $(FLUTTER) run -d macos $(SIM_DEFINES)
else
	@echo "ui: the Flutter app does not exist yet (Phase 2)"; exit 1
endif

ui-macos-build: ## Build the macOS app (debug) without running it
ifneq ($(HAVE_APP),)
	cd $(APP_DIR) && $(XCODE_ENV) $(FLUTTER) build macos --debug $(SIM_DEFINES)
else
	@echo "ui-macos-build: the Flutter app does not exist yet (Phase 2)"; exit 1
endif

ui-web: ## Serve the dashboard (release build) at http://127.0.0.1:$(WEB_PORT) — no Xcode needed
ifneq ($(HAVE_APP),)
	cd $(APP_DIR) && $(FLUTTER) run --release -d web-server --web-port $(WEB_PORT) --web-hostname 127.0.0.1 $(SIM_DEFINES)
else
	@echo "ui-web: the Flutter app does not exist yet (Phase 2)"; exit 1
endif

ui-test: ## Flutter widget/unit tests (+ integration tests against the real gateway)
ifneq ($(HAVE_APP),)
ifneq ($(HAVE_CARGO),)
	cargo build -q -p vehicle-gateway -p camera-manager -p audio-manager -p power-manager
endif
	cd $(APP_DIR) && $(FLUTTER) test -r expanded
else
	$(call skip,ui-test — no Flutter app yet (Phase 2))
endif

sim-test: ## Power Stroke scenario simulator tests (Dart)
	cd $(SIM_DIR) && fvm dart test -r expanded

ui-lint: ## flutter analyze (app + simulator package)
ifneq ($(HAVE_APP),)
	cd $(SIM_DIR) && fvm dart analyze
	cd $(APP_DIR) && $(FLUTTER) analyze
else
	$(call skip,ui-lint — no Flutter app yet (Phase 2))
endif

# ---- docs -------------------------------------------------------------------

docs-lint: ## Check relative Markdown links
	python3 tools/dev/check_links.py

# ---- Raspberry Pi OS, MX+ trial (Phase 3.5); run these on the Pi ------------

# Options for pi-run and pi-start: TRANSPORT=sim|obdlink|can TRANSMIT=1 CAPTURE=1 ADAPTER= CAN_IF= ENABLE= BUDGET_RPS= UI=0|headless
pi-setup: ## On the Pi: install apt packages, Rust and Flutter (Phase 3.5.1)
	tools/pi/setup-raspios.sh

pi-build: ## On the Pi: release-build the gateway (RFCOMM), recorder, obd-console, can-monitor and the Linux app
	@[ "$$(uname -s)" = Linux ] || { echo "pi-build runs on the Pi (Linux); see docs/setup/raspberry-pi.md"; exit 1; }
	cargo build --release -p vehicle-gateway --features rfcomm
	cargo build --release -p recorder -p obd-console -p can-monitor
	cd $(APP_DIR) && $(FLUTTER) build linux --release \
	  --dart-define=VEHICLE_SOURCE=gateway --dart-define=GATEWAY=unix:/tmp/f250/vehicle.sock

pi-run: pi-build ## On the Pi: gateway + recorder + fullscreen app (simulator unless TRANSPORT=obdlink|can)
	tools/pi/run.sh

pi-start: pi-build ## On the Pi: pi-run as a systemd service on tty7; works over SSH (same options)
	tools/pi/service.sh start

pi-stop: ## On the Pi: stop the pi-start service cleanly
	tools/pi/service.sh stop

pi-status: ## On the Pi: state and recent log of the pi-start service
	tools/pi/service.sh status

pi-can: ## On the Pi: direct-CAN adapter, CMD=status|listen|active|down|capture|flash (docs/setup/can.md)
	tools/pi/can.sh $(or $(CMD),status) $(SECS)

# ---- not yet available ------------------------------------------------------

gateway: ## Run the vehicle gateway with the simulator (SCENARIO=, START=) on $(GATEWAY)
	cargo run -q -p vehicle-gateway -- --listen $(GATEWAY) --scenario $(SCENARIO) --sim-start-s $(START)

sim: ## Gateway, navigation, audio-manager, network and tpms (simulated) + the macOS app reading from them over gRPC
	NAV_ROUTING="$(NAV_ROUTING)" VOICE="$(VOICE)" SIM_CALL="$(SIM_CALL)" RING="$(RING)" TPMS_SCENARIO="$(TPMS_SCENARIO)" tools/dev/sim.sh "$(GATEWAY)" "$(SCENARIO)" "$(START)" "$(NAV_LISTEN)" "$(AUDIO_LISTEN)" "$(NETWORK_LISTEN)" "$(TPMS_LISTEN)"

navigation: ## Run services/navigation with a simulated receiver on $(NAV_LISTEN), routing with Valhalla in Docker (VOICE=say speaks)
	cargo run -q -p navigation -- --listen $(NAV_LISTEN) --simulate $(NAV_ROUTING) $(if $(VOICE),--voice-command $(VOICE))

network: ## Run services/network with a simulated radio (made-up networks, no connman) on $(NETWORK_LISTEN)
	cargo run -q -p network -- --listen $(NETWORK_LISTEN) --simulate

tpms: ## Run services/tpms with simulated sensors (TPMS_SCENARIO=normal|slow_leak|fast_leak|quiet_sensor) on $(TPMS_LISTEN)
	cargo run -q -p tpms -- --listen $(TPMS_LISTEN) --simulate $(TPMS_SCENARIO) --state /tmp/f250/tpms/state.json

audio: ## Run services/audio-manager with a simulated phone (no Bluetooth, no PipeWire) on $(AUDIO_LISTEN)
	mkdir -p /tmp/f250/audio && cargo run -q -p audio-manager -- --listen $(AUDIO_LISTEN) --simulate --settings-file /tmp/f250/audio/speakers.json $(if $(VOICE),--voice-command $(VOICE)) $(if $(SIM_CALL),--sim-call-every-s $(SIM_CALL)) $(if $(RING),--ring-command $(RING))

route-region: ## Build Valhalla routing data for REGION= (Geofabrik path(s), e.g. north-america/us/kansas) into $(ROUTING_TILES) (ROUTE_ARGS= passes build-routing.py options); needs Docker
	@test -n "$(REGION)" || { echo "usage: make route-region REGION=north-america/us/kansas [REGION='a b']"; exit 2; }
	python3 tools/maps/build-routing.py $(foreach r,$(REGION),--region $(r)) --dev-copy $(ROUTING_TILES) $(ROUTE_ARGS)

search-region: ## Build the offline search index for REGION= (Geofabrik path(s)) into $(SEARCH_INDEX) (SEARCH_ARGS= passes build-search.py options, e.g. --bbox=W,S,E,N --name=NAME)
	@test -n "$(REGION)$(PBF)" || { echo "usage: make search-region REGION=north-america/us/kansas [REGION='a b'] | PBF=file.osm.pbf  [SEARCH_ARGS=...]"; exit 2; }
	python3 tools/maps/build-search.py $(foreach r,$(REGION),--region $(r)) $(addprefix --pbf ,$(PBF)) --dev-copy $(SEARCH_INDEX) $(SEARCH_ARGS)

map-test-pattern: ## Write a test-pattern map (not map data) to $(MAP_FILE); needs Pillow and pmtiles
	python3 tools/dev/test-pattern-map.py --out build/maps/test-pattern.mbtiles
	pmtiles convert build/maps/test-pattern.mbtiles build/maps/test-pattern.pmtiles
	mkdir -p $(dir $(MAP_FILE)) && cp build/maps/test-pattern.pmtiles $(MAP_FILE)

map-region: ## Build a vector map of BBOX=w,s,e,n to MAXZOOM= into $(MAP_OUT) and $(MAP_FILE) (ESTIMATE=1: sizes only; MAP_ARGS=--format=webp: raster); needs pmtiles
	@test -n "$(BBOX)" -a -n "$(MAXZOOM)" || { echo "usage: make map-region BBOX=west,south,east,north MAXZOOM=n [ESTIMATE=1] [YES=1] [MAP_ARGS=...]"; exit 2; }
	python3 tools/maps/build-map.py --bbox=$(BBOX) --maxzoom $(MAXZOOM) --out $(MAP_OUT) \
		$(if $(ESTIMATE),--estimate) $(if $(YES),--yes) $(MAP_ARGS)
ifeq ($(ESTIMATE),)
	mkdir -p $(dir $(MAP_FILE)) && cp $(MAP_OUT) $(MAP_FILE)
endif

map-stick: ## Write MAP= (default $(MAP_OUT)), ROUTING= and SEARCH= (routing and search data, optional) onto the exFAT USB stick at STICK=/Volumes/<name> (ADR-0033)
	@test -n "$(STICK)" || { echo "usage: make map-stick STICK=/Volumes/<name> [MAP=build/maps/region.pmtiles] [ROUTING=build/routing/valhalla_tiles.tar] [SEARCH=build/search/search.sqlite]  (MAP= alone: no map)"; exit 2; }
	python3 tools/maps/map-stick.py $(addprefix --map ,$(if $(filter command line,$(origin MAP)),$(MAP),$(MAP_OUT))) $(addprefix --routing ,$(ROUTING)) $(addprefix --search ,$(SEARCH)) --stick "$(STICK)"

map-import-dev: ## Import a map stick (STICK=/Volumes/<name>) into $(MAP_FILE) as the truck would, for make ui/sim
	@test -n "$(STICK)" || { echo "usage: make map-import-dev STICK=/Volumes/<name>"; exit 2; }
	F250_STORAGE=$(patsubst %/maps/,%,$(dir $(MAP_FILE))) F250_MAP_STATUS_DIR=$(dir $(MAP_STATUS)) F250_MAP_REQUIRE_MOUNT=0 \
		agl/rootfs/opt/f250/libexec/map-import dir "$(STICK)"

map-assets: ## Regenerate the vector map's styles, icons and fonts in apps/infotainment/assets/map (ADR-0032); needs Node, curl
	python3 tools/maps/map-assets.py

map-check: ## Check MAP= (default $(MAP_FILE)) with pmtiles and the dashboard's own reader
	pmtiles verify $(MAP) && pmtiles show $(MAP)
	cd $(APP_DIR) && MAP_CHECK=$(abspath $(MAP)) $(FLUTTER) test test/unit/map_file_check_test.dart

console: ## obd-console against the gateway at $(GATEWAY)
	cargo run -q -p obd-console -- --gateway $(GATEWAY)

# ---- AGL (Phase 5); docs/setup/agl.md ---------------------------------------

agl-test: ## Tests for the AGL Stage 1 scripts (no Pi needed)
	tools/dev/test-agl.sh

agl-image: ## Download, verify and decompress the pinned AGL Pi 5 image into build/agl/
	agl/scripts/fetch-image.sh

build-vm: ## AGL build host: Lima VM in ~/agl-build-vm (CMD=up|shell|stop|status|log|image|rpms|delete)
	tools/dev/build-vm.sh $(or $(CMD),up)

agl-build: ## Build the pinned AGL release from source in the build VM (hours; AGL_BUILD_ARGS=fetch|setup)
	tools/dev/build-vm.sh build

deploy-build: ## Build the services and dashboard for the Pi 5 (aarch64, in Docker) into build/agl-arm64/
	tools/dev/deploy.sh build

deploy: ## Build, copy to the AGL Pi and set up: make deploy PI=<host> (SKIP_BUILD=1 to reuse the build)
	PI="$(PI)" tools/dev/deploy.sh deploy

update: ## Install the last agl-build's packages on a Pi running our image, no reflash: make update PI=<host> (DRY_RUN=1, REBOOT=1; ADR-0056)
	PI="$(PI)" RPMS="$(RPMS)" DRY_RUN="$(DRY_RUN)" REBOOT="$(REBOOT)" OLDER="$(OLDER)" tools/dev/update.sh

logs: ## Collect logs and state from the AGL Pi into build/logs/: make logs PI=<host>
	tools/dev/logs.sh "$(PI)"

# ---- Mechanical (Phase 7); mechanical/head-unit, ADR-0047 -------------------
# The model is built in Autodesk Fusion from mechanical/head-unit/parameters.json.
# mech-fusion and mech-stl need Fusion running with its MCP server on
# (http://127.0.0.1:27182/mcp; FUSION_MCP overrides).

MECH_DIR := mechanical/head-unit
FUSION   := python3 -I tools/mechanical/fusion_mcp.py

mech-test: ## Check the head unit's parameters against the display's drawing (no Fusion needed)
	python3 -I tools/mechanical/check_head_unit.py

mech-fusion: ## Build the head unit parts in the open, empty Fusion design, then check what Fusion built
	$(FUSION) script $(MECH_DIR)/build_head_unit.py --params $(MECH_DIR)/parameters.json
	python3 -I tools/mechanical/check_head_unit.py --fusion

mech-stl: ## Export the printable parts from Fusion into build/mechanical/ and check the STLs
	@mkdir -p build/mechanical
	$(FUSION) script $(MECH_DIR)/export_head_unit.py --ro --set OUT_DIR=$(ROOT)/build/mechanical
	python3 -I tools/mechanical/check_head_unit.py --fusion --stl build/mechanical
