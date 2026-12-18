#!/usr/bin/env bash
# `make sim`: start the vehicle gateway with the simulated transport,
# navigation with a simulated receiver, audio-manager with a simulated
# phone, the network service with a simulated radio and services/tpms with
# simulated tyre sensors (TPMS_SCENARIO, ADR-0057), then run the macOS app
# against them over gRPC. Stopping the app stops them all. With
# MAPBOX_ACCESS_TOKEN in the environment, navigation goes online (ADR-0052).
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
GATEWAY="${1:-tcp:127.0.0.1:50251}" SCENARIO="${2:-drive_cycle}" START="${3:-0}"
NAV="${4:-tcp:127.0.0.1:50253}" AUDIO="${5:-tcp:127.0.0.1:50254}"
NETWORK="${6:-tcp:127.0.0.1:50255}" TPMS="${7:-tcp:127.0.0.1:50256}"

cargo build -q -p vehicle-gateway -p navigation -p audio-manager -p network -p tpms
./target/debug/vehicle-gateway --listen "$GATEWAY" --scenario "$SCENARIO" --sim-start-s "$START" &
GW=$!
# shellcheck disable=SC2086  # NAV_ROUTING is a list of arguments from the Makefile
# Prompts go to audio-manager, which pauses the simulated music (ADR-0040).
./target/debug/navigation --listen "$NAV" --simulate ${NAV_ROUTING:-} --audio-manager "$AUDIO" &
NV=$!
mkdir -p /tmp/f250/audio
# Its voice is silent unless VOICE names a program (VOICE=say); a made-up
# call rings every SIM_CALL seconds if set, heard with RING=afplay (ADR-0045).
./target/debug/audio-manager --listen "$AUDIO" --simulate --settings-file /tmp/f250/audio/speakers.json \
  ${VOICE:+--voice-command "$VOICE"} ${SIM_CALL:+--sim-call-every-s "$SIM_CALL"} \
  ${RING:+--ring-command "$RING"} &
AU=$!
./target/debug/network --listen "$NETWORK" --simulate &
NW=$!
# TPMS_LIMITS: a limits file (ADR-0057), e.g. a short stale_after_min to see a
# quiet sensor go stale sooner.
./target/debug/tpms --listen "$TPMS" --simulate "${TPMS_SCENARIO:-normal}" --state /tmp/f250/tpms/state.json \
  ${TPMS_LIMITS:+--limits "$TPMS_LIMITS"} &
TP=$!
trap 'kill $GW $NV $AU $NW $TP 2>/dev/null || true' EXIT
sleep 1
kill -0 "$GW" 2>/dev/null || { echo "gateway failed to start"; exit 1; }
kill -0 "$NV" 2>/dev/null || { echo "navigation failed to start"; exit 1; }
kill -0 "$AU" 2>/dev/null || { echo "audio-manager failed to start"; exit 1; }
kill -0 "$NW" 2>/dev/null || { echo "network failed to start"; exit 1; }
kill -0 "$TP" 2>/dev/null || { echo "tpms failed to start"; exit 1; }
make --no-print-directory ui SOURCE=gateway GATEWAY="$GATEWAY" NAV="$NAV" AUDIO="$AUDIO" NETWORK="$NETWORK" TPMS="$TPMS"
