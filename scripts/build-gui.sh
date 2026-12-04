#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
APP="dist/AgentAudioControl.app"
VERSION="${VERSION:-1.0.0-dev}"

swift build -c release --package-path app --arch arm64 --arch x86_64

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Drivers" "$APP/Contents/Resources/scripts"
cp app/.build/apple/Products/Release/AgentAudioControl "$APP/Contents/MacOS/AgentAudioControl"
cp agentaudio "$APP/Contents/Resources/agentaudio"
for bundle in dist/*.driver; do [ -d "$bundle" ] && cp -R "$bundle" "$APP/Contents/Resources/Drivers/"; done
cp scripts/loopback-test.sh "$APP/Contents/Resources/scripts/loopback-test.sh"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>AgentAudio</string>
  <key>CFBundleDisplayName</key><string>AgentAudio</string>
  <key>CFBundleIdentifier</key><string>com.ganidhu.agentaudio.control</string>
  <key>CFBundleExecutable</key><string>AgentAudioControl</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSMicrophoneUsageDescription</key><string>AgentAudio records only the virtual input devices you select for audio tests.</string>
  <key>NSSpeechRecognitionUsageDescription</key><string>AgentAudio uses speech recognition only when you ask it to transcribe captured test audio.</string>
</dict></plist>
PLIST
codesign --force --sign "${CODESIGN_IDENTITY:--}" "$APP"
echo "Built $APP"
