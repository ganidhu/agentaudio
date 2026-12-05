#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
HAL_DIR=/Library/Audio/Plug-Ins/HAL
for bundle in dist/*.driver; do
    name="$(basename "$bundle")"
    sudo rm -rf "$HAL_DIR/$name"
    sudo cp -R "$bundle" "$HAL_DIR/"
    sudo chown -R root:wheel "$HAL_DIR/$name"
done
sudo mkdir -p /usr/local/bin
sudo cp agentaudio /usr/local/bin/agentaudio
if [ -d dist/AgentAudio.app ]; then
    sudo rm -rf /Applications/AgentAudio.app /Applications/AgentAudioControl.app
    sudo cp -R dist/AgentAudio.app /Applications/
fi
sudo killall coreaudiod || true
echo 'Installed AgentAudio. Run: agentaudio list or open AgentAudio.app'
