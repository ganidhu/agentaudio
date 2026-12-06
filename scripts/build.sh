#!/bin/bash
set -euo pipefail

COUNT="${DEVICES:-1}"
PREFIX="${DEVICE_PREFIX:-AgentAudio}"
DEPLOY="${MACOSX_DEPLOYMENT_TARGET:-11.0}"
IDENTITY="${CODESIGN_IDENTITY:--}"
SAMPLE_RATE="${SAMPLE_RATE:-48000}"
CHANNELS="${CHANNELS:-2}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
BUILD="$ROOT/build-driver"

hdiutil detach "$DIST/dmg-mount" -force -quiet >/dev/null 2>&1 || true
for stale_mount in /Volumes/AgentAudioBuild*; do
    [ -e "$stale_mount" ] && hdiutil detach "$stale_mount" -force -quiet >/dev/null 2>&1 || true
done
rm -rf "$DIST" "$BUILD"
mkdir -p "$DIST" "$BUILD"

for index in $(seq 1 "$COUNT"); do
    if [ "$COUNT" = "1" ]; then
        name="$PREFIX"
    else
        name="$PREFIX $index"
    fi
    executable="AgentAudio${index}"
    bundle="AgentAudio${index}.driver"
    bundle_id="com.ganidhu.agentaudio.device${index}"
    uid="agentaudio.device${index}"
    factory_uuid="$(python3 - "$index" <<'PY'
import sys, uuid
print(str(uuid.uuid5(uuid.NAMESPACE_URL, 'https://github.com/ganidhu/agentaudio/device/' + sys.argv[1])).upper())
PY
)"

    generated="$BUILD/device${index}"
    mkdir -p "$generated"
    sed \
        -e "s/__AA_DEVICE_NAME__/${name}/g" \
        -e "s/__AA_DEVICE_UID__/${uid}/g" \
        -e "s/__AA_MODEL_UID__/${uid}.model/g" \
        -e "s/__AA_BUNDLE_ID__/${bundle_id}/g" \
        -e "s/__AA_SAMPLE_RATE__/${SAMPLE_RATE}/g" \
        -e "s/__AA_CHANNELS__/${CHANNELS}/g" \
        "$ROOT/src/AgentAudio.swift" > "$generated/AgentAudio.swift"
    sed \
        -e "s/__AA_EXECUTABLE__/${executable}/g" \
        -e "s/__AA_BUNDLE_ID__/${bundle_id}/g" \
        -e "s/__AA_DEVICE_NAME__/${name}/g" \
        -e "s/__AA_FACTORY_UUID__/${factory_uuid}/g" \
        "$ROOT/Info.plist" > "$generated/Info.plist"

    mkdir -p "$DIST/$bundle/Contents/MacOS" "$DIST/$bundle/Contents/Resources"
    objects=()
    for arch in arm64 x86_64; do
        out="$generated/$executable-$arch"
        swiftc -O -parse-as-library -emit-library -Xlinker -bundle \
            -framework CoreAudio -framework CoreFoundation \
            -target "$arch-apple-macos$DEPLOY" \
            -module-name "$executable" \
            -o "$out" "$generated/AgentAudio.swift"
        objects+=("$out")
    done
    lipo -create "${objects[@]}" -output "$DIST/$bundle/Contents/MacOS/$executable"
    cp "$generated/Info.plist" "$DIST/$bundle/Contents/Info.plist"
    cp "$ROOT/LICENSE" "$DIST/$bundle/Contents/Resources/LICENSE"
    codesign --force --sign "$IDENTITY" "$DIST/$bundle"
    echo "Built $name ($bundle)"
done
rm -rf "$BUILD"
