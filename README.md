# AgentAudio

Configurable virtual audio devices for testing voice agents and audio apps on macOS.

AgentAudio is a userspace CoreAudio HAL plug-in. Audio played into a virtual speaker appears on that device's virtual microphone, so agents can inject speech into an app under test and record the app's audio response.

## Quick start

Prebuilt release:

```bash
./scripts/install-prebuilt.sh
```

From source:

```bash
make
sudo make install
```

Installation requires sudo and restarts `coreaudiod`. Then verify the installation:

```bash
agentaudio doctor
agentaudio onboard
```

## Essential commands

```bash
agentaudio list
agentaudio say "hello, this is a microphone test" --device "AgentAudio 1"
agentaudio play speech.wav --device "AgentAudio 1"
agentaudio record captured.wav --device "AgentAudio 2" --seconds 5
agentaudio analyze captured.wav
```

## Documentation

Detailed documentation lives in the [GitHub Wiki](https://github.com/ganidhu/agentaudio/wiki):

- [Overview, status, and roadmap](https://github.com/ganidhu/agentaudio/wiki)
- [Installation and uninstallation](https://github.com/ganidhu/agentaudio/wiki/Installation)
- [CLI and agent workflows](https://github.com/ganidhu/agentaudio/wiki/CLI-and-Agent-Workflows)

## Uninstall

```bash
sudo make uninstall
```

## Provenance

The initial Swift AudioServerPlugIn structure is adapted from the MIT-licensed [Hush](https://github.com/timschmolka/hush) project.
