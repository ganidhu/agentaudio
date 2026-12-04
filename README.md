# AgentAudio

Configurable virtual audio devices for testing voice agents and audio apps on macOS.

AgentAudio is a userspace CoreAudio HAL plug-in, not a kernel extension. Its first device is a 48 kHz stereo loopback: audio played into the virtual speaker appears on the virtual microphone. That means an agent can inject speech or generated tones into an app under test, and can record what the app sends to the virtual output.

## Paste this into a macOS agent

Use this prompt when you want another agent to install and validate AgentAudio on a Mac:

```text
Set up AgentAudio on this Mac for virtual audio testing.

1. Create a temporary directory and download the latest release asset:
   https://github.com/ganidhu/agentaudio/releases/latest/download/agentaudio-macos-universal.zip
2. Unzip it there and run ./scripts/install-prebuilt.sh. This installs virtual audio drivers, the agentaudio CLI, and AgentAudioControl.app; administrator approval is expected.
3. Verify installation with:
   agentaudio doctor
   agentaudio list
4. Use two isolated rigs when testing voice/audio apps:
   - app microphone/input: AgentAudio 1
   - app speaker/output: AgentAudio 2
5. Inject test speech or audio into the app microphone with:
   agentaudio speak "hello microphone test" --device "AgentAudio 1"
   agentaudio play prompt.wav --device "AgentAudio 1"
6. Capture the app response with:
   agentaudio record response.wav --device "AgentAudio 2" --seconds 8
   agentaudio analyze response.wav
7. Before claiming setup works, run a loopback smoke test and report the measured peak/RMS:
   ./scripts/loopback-test.sh "AgentAudio 1"

Do not use the real microphone or speaker for these tests unless explicitly asked.
```

GitHub caveat: GitHub's Copilot cloud agent documentation currently says cloud-agent runners support Ubuntu x64 and Windows x64, but not macOS runners. Use the prompt above with a macOS-capable agent, VM, or machine. Do not assume a standard Copilot cloud-agent session can install or validate this CoreAudio driver. See [Configure the development environment for agents on GitHub Actions](https://docs.github.com/en/copilot/how-tos/copilot-on-github/customize-copilot/customize-cloud-agent/customize-the-agent-environment).

## Status

MacOS-VM-validated MVP. The driver builds as a universal ad-hoc-signed AudioServerPlugIn, multiple devices register as independent duplex virtual devices, and generated-tone loopback audio has been verified end-to-end: output written to one device is captured on that device's input while a second device remains silent.

Current capabilities:

- configurable fleet count, sample rate, and channel count at build time;
- independent 32-bit float loopback rings per device;
- device listing with input/output stream counts;
- prerecorded audio playback through a selected virtual device;
- generated sine-wave tones and generated macOS speech;
- WAV recording and simple peak/RMS analysis;
- a native control-center app using the Voca settings visual language;
- clean install/uninstall through `make`.

Planned next:

- a persistent configuration file instead of rebuild-time fleet settings;
- optional directional-only device exposure;
- signed and notarized installer packages.

## Prebuilt release

Download the latest `agentaudio-macos-universal.zip` release asset, unzip it, then run:

```bash
./scripts/install-prebuilt.sh
```

The drivers and control-center app are ad-hoc signed for local development use. Installation requires sudo, restarts `coreaudiod`, and copies `AgentAudioControl.app` into `/Applications` when present in the package.

## Build and install

```bash
make                  # builds two duplex loopback devices and the CLI
make DEVICES=3        # builds three independently named devices
make DEVICES=2 SAMPLE_RATE=16000 CHANNELS=1  # voice-agent-style mono devices
sudo make install     # restarts coreaudiod; use the same DEVICES value if customized
```

Then run `agentaudio doctor` and `agentaudio onboard`. The onboarding output shows the exact two-device mic-injection/output-capture workflow for agents.


## Control center app

`make` also builds `dist/AgentAudioControl.app`, a native SwiftUI/AppKit control center. It provides:

- guided first-run installation, routing explanation, and loopback verification;
- a dashboard for the registered virtual fleet;
- text-to-speech injection using native macOS voices;
- prerecorded fixture playback and generated tones;
- output capture with peak/RMS analysis;
- Voca-style Settings for appearance, translucency, and replaying onboarding.

The app bundles the CLI, driver fleet, and loopback test script as resources. The CLI remains the primary stable interface for agents; the GUI drives those same workflows for interactive setup and debugging.

## CLI

```bash
agentaudio doctor
agentaudio onboard
agentaudio list
agentaudio tone 440 --seconds 2 --device "AgentAudio 1"
agentaudio say "hello, this is a microphone test" --device "AgentAudio 1"
agentaudio play speech.wav --device "AgentAudio 1"
agentaudio record captured.wav --device "AgentAudio 2" --seconds 5
agentaudio analyze captured.wav
```

## Agent-facing audio tools

The CLI is deliberately scriptable so coding/testing agents can drive audio without a GUI:

```bash
# Native macOS TTS, temporary file handled automatically
agentaudio say "user says hello" --device "AgentAudio 1"
printf "long generated prompt" | agentaudio say - --device "AgentAudio 1"

# Prerecorded prompt or fixture audio
agentaudio play fixtures/user-question.wav --device "AgentAudio 1"

# Capture the app response when its output is AgentAudio 2
agentaudio record response.wav --device "AgentAudio 2" --seconds 8
agentaudio analyze response.wav
```

Pass `--rate` or set `AGENTAUDIO_SPEECH_RATE` to change native TTS speed, and pass `--voice` for a named macOS voice.

For full-duplex tests, use two devices as separate rigs: set the app input to `AgentAudio 1` and its output to `AgentAudio 2`. Playing into `AgentAudio 1` output injects microphone audio; recording `AgentAudio 2` input captures only the app response, without mixing the injected prompt into the capture.

## Uninstall

```bash
sudo make uninstall
```

## Driver provenance

The initial Swift AudioServerPlugIn structure is adapted from the MIT-licensed [Hush](https://github.com/timschmolka/hush) project. The loopback model follows the public behavior of BlackHole, while this implementation and control tooling are being built specifically for agent/app testing.
