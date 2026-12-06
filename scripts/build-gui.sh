#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
APP="dist/AgentAudio.app"
VERSION="${VERSION:-1.0.0-dev}"

swift build -c release --package-path app --arch arm64 --arch x86_64

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Drivers" "$APP/Contents/Resources/scripts"
cp app/.build/apple/Products/Release/AgentAudioControl "$APP/Contents/MacOS/AgentAudio"
cp agentaudio "$APP/Contents/Resources/agentaudio"
for bundle in dist/*.driver; do [ -d "$bundle" ] && cp -R "$bundle" "$APP/Contents/Resources/Drivers/"; done
cp scripts/loopback-test.sh "$APP/Contents/Resources/scripts/loopback-test.sh"
for resource_bundle in app/.build/apple/Products/Release/*.bundle; do [ -d "$resource_bundle" ] && cp -R "$resource_bundle" "$APP/Contents/Resources/"; done
cp assets/AgentAudioLogo.icns "$APP/Contents/Resources/AgentAudioLogo.icns"

ICON_SOURCE="assets/branding/AgentAudio.icon"
ICON_NAME_PLIST=""
if xcrun actool "$ICON_SOURCE" \
  --compile "$APP/Contents/Resources" \
  --output-format human-readable-text \
  --notices --warnings --errors \
  --output-partial-info-plist "dist/AgentAudioIcon.plist" \
  --app-icon AgentAudio \
  --include-all-app-icons \
  --enable-on-demand-resources NO \
  --development-region en \
  --target-device mac \
  --minimum-deployment-target 26.0 \
  --platform macosx; then
  ICON_NAME_PLIST="  <key>CFBundleIconName</key><string>AgentAudio</string>"
  echo "Compiled Liquid Glass app icon"
else
  echo "warning: Liquid Glass icon compilation unavailable; using legacy icns fallback" >&2
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>AgentAudio</string>
  <key>CFBundleDisplayName</key><string>AgentAudio</string>
  <key>CFBundleIdentifier</key><string>com.ganidhu.agentaudio.control</string>
  <key>CFBundleExecutable</key><string>AgentAudio</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleIconFile</key><string>AgentAudioLogo</string>
${ICON_NAME_PLIST}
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
STAGE="dist/dmg-staging"
DMG="dist/AgentAudio-macOS.dmg"
TOOLS="$STAGE/AgentAudio Tools"
rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE" "$TOOLS/CLI" "$TOOLS/Drivers"
cp -R "$APP" "$STAGE/AgentAudio.app"
ln -s /Applications "$STAGE/Applications"
cp agentaudio "$TOOLS/CLI/agentaudio"
for bundle in dist/*.driver; do [ -d "$bundle" ] && cp -R "$bundle" "$TOOLS/Drivers/"; done
cat > "$TOOLS/Install or Update AgentAudio.command" <<'TOOL'
#!/bin/bash
set -e
cd "$(dirname "$0")"
sudo mkdir -p /usr/local/bin /Library/Audio/Plug-Ins/HAL
sudo cp CLI/agentaudio /usr/local/bin/agentaudio
sudo chmod 755 /usr/local/bin/agentaudio
for driver in Drivers/*.driver; do
  sudo rm -rf "/Library/Audio/Plug-Ins/HAL/$(basename "$driver")"
  sudo cp -R "$driver" /Library/Audio/Plug-Ins/HAL/
done
sudo rm -rf /Applications/AgentAudio.app /Applications/AgentAudioControl.app
sudo cp -R ../AgentAudio.app /Applications/
sudo killall coreaudiod 2>/dev/null || true
echo "AgentAudio installed or updated."
TOOL
cat > "$TOOLS/Uninstall AgentAudio.command" <<'TOOL'
#!/bin/bash
set -e
sudo rm -f /usr/local/bin/agentaudio
sudo rm -rf /Library/Audio/Plug-Ins/HAL/AgentAudio*.driver /Applications/AgentAudio.app /Applications/AgentAudioControl.app
sudo killall coreaudiod 2>/dev/null || true
echo "AgentAudio uninstalled."
TOOL
chmod 755 "$TOOLS"/*.command "$TOOLS/CLI/agentaudio"
hdiutil create -volname AgentAudio -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"
echo "Built $APP and $DMG"
