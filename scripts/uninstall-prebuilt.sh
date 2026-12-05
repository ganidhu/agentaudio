#!/bin/bash
set -euo pipefail
for bundle in /Library/Audio/Plug-Ins/HAL/AgentAudio*.driver; do
    [ -e "$bundle" ] && sudo rm -rf "$bundle" || true
done
sudo rm -f /usr/local/bin/agentaudio
sudo rm -rf /Applications/AgentAudio.app /Applications/AgentAudioControl.app
sudo killall coreaudiod || true
echo 'Uninstalled AgentAudio.'
