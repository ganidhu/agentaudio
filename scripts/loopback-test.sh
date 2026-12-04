#!/bin/bash
set -euo pipefail
DEVICE="${1:-AgentAudio}"
OUT="${2:-/tmp/agentaudio-loopback.wav}"
rm -f "$OUT"
agentaudio record "$OUT" --device "$DEVICE" --seconds 3 &
recorder=$!
sleep 0.4
agentaudio tone 660 --seconds 1.5 --device "$DEVICE"
wait "$recorder"
afinfo "$OUT" || true
agentaudio analyze "$OUT"
