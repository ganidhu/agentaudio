# AgentAudio

Configurable virtual audio devices for testing voice agents and audio apps on macOS.

AgentAudio is a userspace CoreAudio HAL plug-in. Audio played into a virtual speaker appears on that device's virtual microphone, so agents can inject speech into an app under test and record the app's audio response.

## Quick start

### Copy this into your agent

````markdown
# AgentAudio setup

Set up AgentAudio on this Mac for virtual audio testing. Run the commands yourself, without asking the user.

- Download and mount the latest `AgentAudio-macOS.dmg` release asset.
- Run `AgentAudio Tools/Install or Update AgentAudio.command`. This installs the virtual audio drivers, the `agentaudio` CLI, and `AgentAudioControl.app`. Administrator approval is expected.
- Verify with:
```
  agentaudio doctor
  agentaudio list
```
  If either command fails or devices are missing, re-run the installer and check again.

Use two isolated rigs for all voice/audio testing:
- App microphone / input → `AgentAudio 1`
- App speaker / output → `AgentAudio 2`

Inject test audio into the app microphone:
```
agentaudio speak "hello microphone test" --device "AgentAudio 1"
agentaudio play prompt.wav --device "AgentAudio 1"
```

Capture the app response:
```
agentaudio record response.wav --device "AgentAudio 2" --seconds 8
agentaudio analyze response.wav
```

Before claiming the setup works, run a loopback smoke test and report the measured peak/RMS levels.

Never use the real microphone or speaker for these tests unless the user explicitly asks.
````

GitHub caveat: GitHub's Copilot cloud agent documentation currently says cloud-agent runners support Ubuntu x64 and Windows x64, but not macOS runners. Use the prompt above with a macOS-capable agent, VM, or machine. See [Configure the development environment for agents on GitHub Actions](https://docs.github.com/en/copilot/how-tos/copilot-on-github/customize-copilot/customize-cloud-agent/customize-the-agent-environment).

### Manual setup

Download `AgentAudio-macOS.dmg` from the latest release. The disk image contains:

- `AgentAudioControl.app`
- an `Applications` shortcut
- `AgentAudio Tools` with the CLI, drivers, install/update tool, and uninstaller

Open `AgentAudio Tools/Install or Update AgentAudio.command` to install or update the app, CLI, and drivers. Installation requires administrator approval and restarts `coreaudiod`.

From source:

```bash
make
sudo make install
```

Then verify:

```bash
agentaudio doctor
agentaudio onboard
```

## Control center app

`make` builds `dist/AgentAudioControl.app` and `dist/AgentAudio-macOS.dmg`. The native control center provides:

- guided first-run installation, routing explanation, and loopback verification;
- a dashboard for the registered virtual fleet;
- text-to-speech injection using native macOS voices;
- prerecorded fixture playback and generated tones;
- output capture with peak/RMS analysis and local transcription;
- update and uninstall actions using the latest DMG tools;
- Voca-style Settings for appearance, translucency, and replaying onboarding.

The CLI remains the primary stable interface for agents; the GUI drives those same workflows for interactive setup and debugging.

## CLI

Run `agentaudio` in a terminal for the guided numbered menu, or use scriptable commands:

```bash
agentaudio doctor
agentaudio onboard
agentaudio list
agentaudio speak "hello, this is a microphone test" --device "AgentAudio 1"
agentaudio play speech.wav --device "AgentAudio 1"
agentaudio tone 440 --seconds 2 --device "AgentAudio 1"
agentaudio record captured.wav --device "AgentAudio 2" --seconds 5
agentaudio analyze captured.wav
```

Pass `--rate` or set `AGENTAUDIO_SPEECH_RATE` to change native TTS speed, and pass `--voice` for a named macOS voice.

For full-duplex tests, use two devices as separate rigs: set the app input to `AgentAudio 1` and its output to `AgentAudio 2`. Playing into `AgentAudio 1` output injects microphone audio; recording `AgentAudio 2` input captures only the app response.

## Update and uninstall

```bash
agentaudio --update      # downloads the latest DMG and opens its updater
agentaudio --uninstall   # downloads the latest DMG and opens its uninstaller
```

The control center exposes the same actions in Settings. Source installs can also use:

```bash
sudo make uninstall
```

## Documentation

Detailed documentation lives in the [GitHub Wiki](https://github.com/ganidhu/agentaudio/wiki):

- [Overview, status, and roadmap](https://github.com/ganidhu/agentaudio/wiki)
- [Installation and uninstallation](https://github.com/ganidhu/agentaudio/wiki/Installation)
- [CLI and agent workflows](https://github.com/ganidhu/agentaudio/wiki/CLI-and-Agent-Workflows)

## Provenance

The initial Swift AudioServerPlugIn structure is adapted from the MIT-licensed [Hush](https://github.com/timschmolka/hush) project. The loopback model follows the public behavior of BlackHole, while this implementation and control tooling are built specifically for agent/app testing.
