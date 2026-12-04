# AgentAudio

Configurable virtual audio devices for testing voice agents and audio apps on macOS.

AgentAudio is a userspace CoreAudio HAL plug-in, not a kernel extension. Its first device is a 48 kHz stereo loopback: audio played into the virtual speaker appears on the virtual microphone. That means an agent can inject speech or generated tones into an app under test, and can record what the app sends to the virtual output.

## Status

Early MVP. The immediate milestones are:

1. one stable duplex loopback device;
2. a native `agentaudio` CLI for listing devices, playing audio into a device, recording a device input to WAV, and generating test tones;
3. installer/uninstaller flows validated on a macOS VM;
4. multiple independently named devices;
5. directional devices and direct non-loopback injection/capture rings.

## Build and install

```bash
make            # builds AgentAudio.driver and the CLI
make install    # requires sudo; restarts coreaudiod
```

Then select **AgentAudio** in System Settings → Sound, or address it directly through the CLI.

## CLI

```bash
agentaudio list
agentaudio tone 440 --seconds 2
agentaudio play speech.wav --device AgentAudio
agentaudio record captured.wav --device AgentAudio --seconds 5
```

## Uninstall

```bash
make uninstall
```

## Driver provenance

The initial Swift AudioServerPlugIn structure is adapted from the MIT-licensed [Hush](https://github.com/timschmolka/hush) project. The loopback model follows the public behavior of BlackHole, while this implementation and control tooling are being built specifically for agent/app testing.
