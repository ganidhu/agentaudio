import AVFoundation
import AudioToolbox
import CoreAudio
import Foundation
#if os(macOS)
import Darwin
#endif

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

final class WavWriter {
    private let handle: FileHandle
    private var dataSize: UInt32 = 0

    init(url: URL, sampleRate: UInt32, channels: UInt16) throws {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        handle = try FileHandle(forWritingTo: url)
        writeASCII("RIFF")
        writeUInt32(0)
        writeASCII("WAVE")
        writeASCII("fmt ")
        writeUInt32(16)
        writeUInt16(3) // IEEE floating-point audio
        writeUInt16(channels)
        writeUInt32(sampleRate)
        writeUInt32(sampleRate * UInt32(channels) * 4)
        writeUInt16(channels * 4)
        writeUInt16(32)
        writeASCII("data")
        writeUInt32(0)
    }

    private func writeASCII(_ text: String) {
        handle.write(text.data(using: .ascii)!)
    }

    private func writeUInt16(_ value: UInt16) {
        var little = value.littleEndian
        handle.write(Data(bytes: &little, count: MemoryLayout<UInt16>.size))
    }

    private func writeUInt32(_ value: UInt32) {
        var little = value.littleEndian
        handle.write(Data(bytes: &little, count: MemoryLayout<UInt32>.size))
    }

    func write(samples: [Float32]) {
        samples.withUnsafeBytes { raw in
            handle.write(Data(raw))
        }
        dataSize += UInt32(samples.count * MemoryLayout<Float32>.size)
    }

    func finish() {
        handle.seek(toFileOffset: 4)
        writeUInt32(36 + dataSize)
        handle.seek(toFileOffset: 40)
        writeUInt32(dataSize)
        handle.synchronizeFile()
        try? handle.close()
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
    let writer = try WavWriter(url: url, sampleRate: UInt32(format.sampleRate), channels: UInt16(format.channelCount))
    input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
        guard let source = buffer.floatChannelData else { return }
        let frames = Int(buffer.frameLength)
        let channels = Int(buffer.format.channelCount)
        var samples = [Float32]()
        samples.reserveCapacity(frames * channels)
        if buffer.format.isInterleaved {
            samples.append(contentsOf: UnsafeBufferPointer(start: source[0], count: frames * channels))
        } else {
            for frame in 0..<frames {
                for channel in 0..<channels {
                    samples.append(source[channel][frame])
                }
            }
        }
        writer.write(samples: samples)
    }
    try engine.start()
    Thread.sleep(forTimeInterval: seconds)
    engine.stop()
    input.removeTap(onBus: 0)
    writer.finish()
}

func writeTone(path: String, frequency: Double, seconds: Double, sampleRate: Double = 48_000) throws {
    let frameCount = Int(seconds * sampleRate)
    var samples = [Float32]()
    samples.reserveCapacity(frameCount * 2)
    for frame in 0..<frameCount {
        let envelope = min(1, min(Double(frame) / (sampleRate * 0.02), Double(frameCount - frame) / (sampleRate * 0.05)))
        let value = Float(sin(2 * .pi * frequency * Double(frame) / sampleRate) * 0.35 * envelope)
        samples.append(value)
        samples.append(value)
    }
    let writer = try WavWriter(url: URL(fileURLWithPath: path), sampleRate: UInt32(sampleRate), channels: 2)
    writer.write(samples: samples)
    writer.finish()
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

func sayText(_ text: String, voice: String?, rate: String?, deviceName: String) throws {
    let temp = NSTemporaryDirectory() + "agentaudio-speech-\(UUID().uuidString).aiff"
    try? FileManager.default.removeItem(atPath: temp)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    var arguments = ["-o", temp]
    if let voice, !voice.isEmpty { arguments += ["-v", voice] }
    let selectedRate = rate ?? ProcessInfo.processInfo.environment["AGENTAUDIO_SPEECH_RATE"]
    if let selectedRate, !selectedRate.isEmpty { arguments += ["-r", selectedRate] }
    arguments.append(text)
    process.arguments = arguments
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw CLIError.message("macOS speech synthesis failed") }
    try playFile(temp, deviceName: deviceName)
    try? FileManager.default.removeItem(atPath: temp)
}

func printOnboarding() {
    print("""
    AgentAudio quick start

    1. Install the release package:
       ./scripts/install-prebuilt.sh
    2. Verify the virtual devices:
       agentaudio doctor
    3. For a voice-agent test, use two rigs:
       app input  = AgentAudio 1
       app output = AgentAudio 2
    4. Inject speech into the app microphone:
       agentaudio say "hello microphone test" --device "AgentAudio 1"
    5. Capture the app response:
       agentaudio record response.wav --device "AgentAudio 2" --seconds 8
       agentaudio analyze response.wav

    Useful generators:
       agentaudio speak "native macOS TTS" --device "AgentAudio 1"
       printf "long prompt" | agentaudio speak - --device "AgentAudio 1"
       agentaudio tone 660 --seconds 2 --device "AgentAudio 1"
       agentaudio play prompt.wav --device "AgentAudio 1"
    """)
}

func doctor() throws {
    let agents = try devices().filter { $0.name.contains("AgentAudio") }
    if agents.isEmpty {
        print("FAIL: no AgentAudio devices are installed. Run ./scripts/install-prebuilt.sh")
        exit(1)
    }
    var healthy = true
    for device in agents {
        let inputs = streamCount(device.id, scope: kAudioObjectPropertyScopeInput)
        let outputs = streamCount(device.id, scope: kAudioObjectPropertyScopeOutput)
        let ok = inputs > 0 && outputs > 0
        healthy = healthy && ok
        print("\(ok ? "PASS" : "FAIL"): \(device.name) inputs=\(inputs) outputs=\(outputs)")
    }
    if agents.count == 1 { print("WARN: one device works, but two devices are recommended for isolated mic/output tests") }
    if !healthy { exit(1) }
    print("AgentAudio is installed. Next: agentaudio onboard")
}

let cliVersion = "1.1.0-dev"

func styled(_ text: String, _ code: String) -> String {
    isatty(STDOUT_FILENO) == 1 ? "\u{001B}[\(code)m\(text)\u{001B}[0m" : text
}

func printBanner() {
    print(styled("┌────────────────────────────────────────────┐", "36"))
    print(styled("│  AGENT·AUDIO  v\(cliVersion)               │", "36"))
    print(styled("│  virtual audio testing for agents          │", "36"))
    print(styled("└────────────────────────────────────────────┘", "36"))
    print()
}

func printCommands() {
    print("""
      Setup
        agentaudio onboard                 guided agent routing overview
        agentaudio doctor                  verify the virtual device fleet
        agentaudio list                    machine-readable device list

      Inject
        agentaudio speak "text" [--device "AgentAudio 1"] [--voice Samantha] [--rate 180]
        agentaudio play fixture.wav [--device "AgentAudio 1"]
        agentaudio tone 660 [--seconds 2] [--device "AgentAudio 1"]

      Capture
        agentaudio record response.wav [--device "AgentAudio 2"] [--seconds 5]
        agentaudio analyze response.wav

      Meta
        agentaudio                         interactive menu
        agentaudio --about                 project summary
        agentaudio --version               print version
        agentaudio --update                open latest DMG updater
        agentaudio --uninstall             open latest DMG uninstaller
    """)
}


func openDmgTool(_ toolName: String) throws {
    let directory = NSTemporaryDirectory() + "agentaudio-update-\(UUID().uuidString)"
    try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
    let dmg = directory + "/AgentAudio-macOS.dmg"
    for (executable, arguments) in [
        ("/usr/bin/curl", ["-fL", "https://github.com/ganidhu/agentaudio/releases/latest/download/AgentAudio-macOS.dmg", "-o", dmg]),
        ("/usr/bin/hdiutil", ["attach", "-nobrowse", dmg]),
        ("/usr/bin/open", ["/Volumes/AgentAudio/AgentAudio Tools/\(toolName)"])
    ] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CLIError.message("\(executable) failed with status \(process.terminationStatus)") }
    }
    print("Opened AgentAudio Tools/\(toolName) from the latest DMG.")
}

func usage() -> Never {
    printBanner()
    printCommands()
    exit(0)
}

func prompt(_ label: String, fallback: String = "") -> String {
    print(label, terminator: "")
    let value = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return value.isEmpty ? fallback : value
}

func interactiveMenu() -> Never {
    printBanner()
    while true {
        print("""
          [1] Status check             read-only doctor
          [2] List devices             machine-readable fleet
          [3] Inject speech            speak through a virtual mic
          [4] Capture output           record a virtual speaker
          [5] Analyze audio            peak/RMS for a WAV file
          [6] Show commands            scriptable CLI reference
          [q] Quit
        """)
        let choice = prompt("\n  Choose: ").lowercased()
        do {
            switch choice {
            case "1": try doctor()
            case "2":
                for device in try devices() {
                    print("  \(styled("✔", "32")) \(device.name) inputs=\(streamCount(device.id, scope: kAudioObjectPropertyScopeInput)) outputs=\(streamCount(device.id, scope: kAudioObjectPropertyScopeOutput))")
                }
            case "3":
                let device = prompt("  Input rig [AgentAudio 1]: ", fallback: "AgentAudio 1")
                let text = prompt("  Say: ")
                if !text.isEmpty { try sayText(text, voice: nil, rate: nil, deviceName: device) }
            case "4":
                let device = prompt("  Output rig [AgentAudio 2]: ", fallback: "AgentAudio 2")
                let defaultPath = "response-\(Int(Date().timeIntervalSince1970)).wav"
                let path = prompt("  Save as [\(defaultPath)]: ", fallback: defaultPath)
                try recordFile(path, deviceName: device, seconds: 5)
                try analyzeFile(path)
            case "5":
                try analyzeFile(prompt("  Audio file: "))
            case "6": printCommands()
            case "q", "quit", "": exit(0)
            default: print("  Choose 1-6 or q.")
            }
        } catch {
            print("  \(styled("✘", "31")) \(error)")
        }
        print()
    }
}

let args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first else {
    if isatty(STDIN_FILENO) == 1 && isatty(STDOUT_FILENO) == 1 { interactiveMenu() }
    usage()
}

func option(_ name: String, default fallback: String) -> String {
    guard let index = args.firstIndex(of: name), args.indices.contains(index + 1) else { return fallback }
    return args[index + 1]
}

do {
    switch command {
    case "onboard":
        printOnboarding()
    case "--help", "help":
        usage()
    case "--version", "version":
        print(cliVersion)
    case "--about", "about":
        printBanner()
        print("  AgentAudio installs configurable virtual microphones and speakers so agents can inject prompts, capture app output, and verify real audio behavior end to end.")
        print("  Updates and uninstall tools live inside the AgentAudio DMG toolkit.")
    case "--update":
        try openDmgTool("Install or Update AgentAudio.command")
    case "--uninstall":
        try openDmgTool("Uninstall AgentAudio.command")
    case "doctor":
        try doctor()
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
    case "say", "speak":
        guard args.count > 1, !["--device", "--voice", "--rate"].contains(args[1]) else { usage() }
        let voice: String? = args.contains("--voice") ? option("--voice", default: "") : nil
        var text = args[1]
        if text == "-", let stdin = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) { text = stdin }
        let rate: String? = args.contains("--rate") ? option("--rate", default: "") : nil
        try sayText(text, voice: voice, rate: rate, deviceName: option("--device", default: "AgentAudio"))
    case "tone":
        let frequency = args.count > 1 && !args[1].hasPrefix("--") ? (Double(args[1]) ?? 440) : 440
        let seconds = Double(option("--seconds", default: "2")) ?? 2
        let temp = NSTemporaryDirectory() + "agentaudio-tone-\(UUID().uuidString).wav"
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
