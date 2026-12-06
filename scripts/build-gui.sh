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
RW_DMG="dist/AgentAudio-macOS-rw.dmg"
BUILD_VOLNAME="AgentAudioBuild$$"
MOUNT_DIR="/Volumes/$BUILD_VOLNAME"
ATTACH_DEVICE=""
DMG_MOUNTED=0

cleanup_dmg_mount() {
  if [ "$DMG_MOUNTED" = "1" ]; then
    detach_target="$MOUNT_DIR"
    [ -n "$ATTACH_DEVICE" ] && detach_target="$ATTACH_DEVICE"
    if hdiutil detach "$detach_target" -quiet >/dev/null 2>&1 || hdiutil detach "$detach_target" -force -quiet >/dev/null 2>&1; then
      DMG_MOUNTED=0
    fi
  fi
}
trap cleanup_dmg_mount EXIT

hdiutil detach "$MOUNT_DIR" -force -quiet >/dev/null 2>&1 || true
rm -f "$RW_DMG"
hdiutil create -volname "$BUILD_VOLNAME" -srcfolder "$STAGE" -ov -format UDRW "$RW_DMG" >/dev/null
ATTACH_OUTPUT="$(hdiutil attach "$RW_DMG")"
ATTACH_DEVICE="$(printf '%s\n' "$ATTACH_OUTPUT" | awk 'END {print $1}')"
if [ -z "$ATTACH_DEVICE" ]; then
  echo "error: unable to determine mounted DMG device" >&2
  exit 1
fi
DMG_MOUNTED=1
mkdir -p "$MOUNT_DIR/.background"
cp assets/dmg-background.png "$MOUNT_DIR/.background/background.png"
if AGENTAUDIO_BUILD_VOLUME="$BUILD_VOLNAME" osascript <<'APPLESCRIPT'
set buildVolumeName to system attribute "AGENTAUDIO_BUILD_VOLUME"
tell application "Finder"
  repeat 40 times
    if exists disk buildVolumeName then exit repeat
    delay 0.25
  end repeat
  if not (exists disk buildVolumeName) then error "Finder did not expose the mounted build volume"
  tell disk buildVolumeName
    open
    delay 1
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {320, 120, 980, 540}
    set viewOptions to icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 96
    set text size of viewOptions to 12
    set label position of viewOptions to bottom
    set background picture of viewOptions to file ".background:background.png"
    set position of item "AgentAudio.app" of container window to {170, 205}
    set position of item "Applications" of container window to {490, 205}
    set position of item "AgentAudio Tools" of container window to {330, 470}
    close
    open
    delay 1
    update without registering applications
  end tell
end tell
APPLESCRIPT
then
  diskutil rename "$ATTACH_DEVICE" AgentAudio >/dev/null
  hdiutil detach "$ATTACH_DEVICE" -quiet
  DMG_MOUNTED=0
  hdiutil convert "$RW_DMG" -format UDZO -o "$DMG" -ov >/dev/null
else
  echo "warning: Finder automation unavailable; packaging DMG without a custom installer canvas" >&2
  cleanup_dmg_mount
  rm -f "$RW_DMG"
  hdiutil create -volname AgentAudio -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
fi
rm -rf "$STAGE" "$RW_DMG"
trap - EXIT
echo "Built $APP and $DMG"
