import AVFoundation
import AudioToolbox
import CoreAudio
import Foundation

struct Device {
    let id: AudioDeviceID
    let name: String
}

enum CLIError: Error, CustomStringConvertible {
    case message(String)
    var description: String {
        switch self { case .message(let text): text }
    }
}

func propertySize(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) throws -> UInt32 {
    var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    let status = AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size)
    guard status == noErr else { throw CLIError.message("CoreAudio size query failed: \(status)") }
    return size
}

func devices() throws -> [Device] {
    let size = try propertySize(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDevices)
    let count = Int(size) / MemoryLayout<AudioDeviceID>.size
    var ids = [AudioDeviceID](repeating: 0, count: count)
    var dataSize = size
    var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    let status = ids.withUnsafeMutableBytes { ptr in
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &dataSize, ptr.baseAddress!)
    }
    guard status == noErr else { throw CLIError.message("CoreAudio device query failed: \(status)") }
    return ids.map { Device(id: $0, name: deviceName($0)) }
}

func deviceName(_ id: AudioDeviceID) -> String {
    var address = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var name: CFString = "" as CFString
    var size = UInt32(MemoryLayout<CFString>.size)
    let status = withUnsafeMutablePointer(to: &name) { ptr in
        AudioObjectGetPropertyData(id, &address, 0, nil, &size, ptr)
    }
    return status == noErr ? name as String : "Device \(id)"
}

func streamCount(_ device: AudioDeviceID, scope: AudioObjectPropertyScope) -> Int {
    var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr else { return 0 }
    return Int(size) / MemoryLayout<AudioStreamID>.size
}

func findDevice(_ name: String) throws -> AudioDeviceID {
    let all = try devices()
    if let exact = all.first(where: { $0.name == name }) { return exact.id }
    if let partial = all.first(where: { $0.name.localizedCaseInsensitiveContains(name) }) { return partial.id }
    throw CLIError.message("No audio device matches '\(name)'. Run `agentaudio list`.")
}

func setDevice(_ deviceID: AudioDeviceID, on unit: AudioUnit) throws {
    var id = deviceID
    let status = AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &id, UInt32(MemoryLayout<AudioDeviceID>.size))
    guard status == noErr else { throw CLIError.message("Could not select the audio device (OSStatus \(status))") }
}

func interleavingCopy(_ source: AVAudioPCMBuffer, interleavedFormat: AVAudioFormat) -> AVAudioPCMBuffer? {
    guard let output = AVAudioPCMBuffer(pcmFormat: interleavedFormat, frameCapacity: source.frameCapacity) else { return nil }
    output.frameLength = source.frameLength
    guard let sourceData = source.floatChannelData, let outputData = output.floatChannelData else { return nil }
    let frames = Int(source.frameLength)
    let channels = Int(source.format.channelCount)
    if source.format.isInterleaved {
        memcpy(outputData[0], sourceData[0], frames * channels * MemoryLayout<Float32>.size)
    } else {
        for channel in 0..<channels {
            for frame in 0..<frames {
                outputData[0][frame * channels + channel] = sourceData[channel][frame]
            }
        }
    }
    return output
}

func playFile(_ path: String, deviceName: String) throws {
    let url = URL(fileURLWithPath: path)
    let file = try AVAudioFile(forReading: url)
    let deviceID = try findDevice(deviceName)
    let engine = AVAudioEngine()
    let player = AVAudioPlayerNode()
    engine.attach(player)
    guard let outputUnit = engine.outputNode.audioUnit else { throw CLIError.message("Could not access the output audio unit") }
    try setDevice(deviceID, on: outputUnit)
    engine.connect(player, to: engine.mainMixerNode, format: file.processingFormat)
    try engine.start()
    player.scheduleFile(file, at: nil)
    player.play()
    let duration = Double(file.length) / file.processingFormat.sampleRate
    Thread.sleep(forTimeInterval: duration + 0.35)
    engine.stop()
}

func recordFile(_ path: String, deviceName: String, seconds: Double) throws {
    let url = URL(fileURLWithPath: path)
    let deviceID = try findDevice(deviceName)
    let engine = AVAudioEngine()
    let input = engine.inputNode
    guard let inputUnit = input.audioUnit else { throw CLIError.message("Could not access the input audio unit") }
    try setDevice(deviceID, on: inputUnit)
    let format = input.outputFormat(forBus: 0)
    guard let fileFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: format.sampleRate, channels: format.channelCount, interleaved: true) else {
        throw CLIError.message("Could not create the recording format")
    }
    let file = try AVAudioFile(forWriting: url, settings: fileFormat.settings)
    final class WriteFailureBox { var failure: Error? }
    let writeFailure = WriteFailureBox()
    input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
        guard let interleaved = interleavingCopy(buffer, interleavedFormat: fileFormat) else { return }
        do { try file.write(from: interleaved) } catch { writeFailure.failure = error }
    }
    try engine.start()
    Thread.sleep(forTimeInterval: seconds)
    engine.stop()
    input.removeTap(onBus: 0)
    if let failure = writeFailure.failure { throw failure }
}

func writeTone(path: String, frequency: Double, seconds: Double, sampleRate: Double = 48_000) throws {
    let frames = AVAudioFrameCount(seconds * sampleRate)
    guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 2, interleaved: true),
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { throw CLIError.message("Could not create tone buffer") }
    buffer.frameLength = frames
    let samples = buffer.floatChannelData!
    for frame in 0..<Int(frames) {
        let envelope = min(1, min(Double(frame) / (sampleRate * 0.02), Double(Int(frames) - frame) / (sampleRate * 0.05)))
        let value = Float(sin(2 * .pi * frequency * Double(frame) / sampleRate) * 0.35 * envelope)
        samples[0][frame] = value
        samples[1][frame] = value
    }
    let file = try AVAudioFile(forWriting: URL(fileURLWithPath: path), settings: format.settings)
    try file.write(from: buffer)
}

func analyzeFile(_ path: String) throws {
    let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
    guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else {
        throw CLIError.message("Could not allocate analysis buffer")
    }
    try file.read(into: buffer)
    let channels = Int(buffer.format.channelCount)
    let frames = Int(buffer.frameLength)
    var peak: Float = 0
    var energy: Float = 0
    var count = 0
    if let data = buffer.floatChannelData {
        for channel in 0..<channels {
            for frame in 0..<frames {
                let value = abs(data[channel][frame])
                peak = max(peak, value)
                energy += value * value
                count += 1
            }
        }
    }
    let rms = count > 0 ? sqrt(energy / Float(count)) : 0
    print(String(format: "duration=%.3fs peak=%.6f rms=%.6f", Double(frames) / file.processingFormat.sampleRate, peak, rms))
}

func sayText(_ text: String, voice: String?, deviceName: String) throws {
    let temp = NSTemporaryDirectory() + "agentaudio-speech.aiff"
    try? FileManager.default.removeItem(atPath: temp)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    var arguments = ["-o", temp]
    if let voice, !voice.isEmpty { arguments += ["-v", voice] }
    arguments.append(text)
    process.arguments = arguments
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw CLIError.message("macOS speech synthesis failed") }
    try playFile(temp, deviceName: deviceName)
    try? FileManager.default.removeItem(atPath: temp)
}

func usage() -> Never {
    print("""
    agentaudio — virtual audio test helper
    Usage:
      agentaudio list
      agentaudio play <audio-file> [--device AgentAudio]
      agentaudio record <output.wav> [--device AgentAudio] [--seconds 5]
      agentaudio tone [frequency] [--seconds 2] [--device AgentAudio]
      agentaudio analyze <audio-file>
      agentaudio say "text to speak" [--voice Samantha] [--device AgentAudio]
    """)
    exit(0)
}

let args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first else { usage() }

func option(_ name: String, default fallback: String) -> String {
    guard let index = args.firstIndex(of: name), args.indices.contains(index + 1) else { return fallback }
    return args[index + 1]
}

do {
    switch command {
    case "list":
        for device in try devices() {
            let inputs = streamCount(device.id, scope: kAudioObjectPropertyScopeInput)
            let outputs = streamCount(device.id, scope: kAudioObjectPropertyScopeOutput)
            print("\(device.id)\t\(device.name)\tinputs=\(inputs) outputs=\(outputs)")
        }
    case "play":
        guard args.count > 1 else { usage() }
        try playFile(args[1], deviceName: option("--device", default: "AgentAudio"))
    case "record":
        guard args.count > 1 else { usage() }
        try recordFile(args[1], deviceName: option("--device", default: "AgentAudio"), seconds: Double(option("--seconds", default: "5")) ?? 5)
    case "analyze":
        guard args.count > 1 else { usage() }
        try analyzeFile(args[1])
    case "say":
        guard args.count > 1, !args[1].hasPrefix("--") else { usage() }
        let voice: String? = args.contains("--voice") ? option("--voice", default: "") : nil
        try sayText(args[1], voice: voice, deviceName: option("--device", default: "AgentAudio"))
    case "tone":
        let frequency = args.count > 1 && !args[1].hasPrefix("--") ? (Double(args[1]) ?? 440) : 440
        let seconds = Double(option("--seconds", default: "2")) ?? 2
        let temp = NSTemporaryDirectory() + "agentaudio-tone.wav"
        try writeTone(path: temp, frequency: frequency, seconds: seconds)
        try playFile(temp, deviceName: option("--device", default: "AgentAudio"))
        try? FileManager.default.removeItem(atPath: temp)
    default:
        usage()
    }
} catch {
    fputs("agentaudio: \(error)\n", stderr)
    exit(1)
}
