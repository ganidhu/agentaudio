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
analysis="$(agentaudio analyze "$OUT")"
echo "$analysis"
peak="$(printf '%s' "$analysis" | sed -n 's/.*peak=\([0-9.]*\).*/\1/p')"
awk -v peak="$peak" 'BEGIN { if (peak + 0 <= 0.000001) exit 1 }' || {
  echo "loopback-test: silent capture (peak=$peak)" >&2
  exit 1
}
