import AppKit
import Foundation
import Speech

struct AudioDeviceInfo: Identifiable, Hashable {
    let id: Int
    let name: String
    let inputs: Int
    let outputs: Int
}

struct ProcessResult {
    let status: Int32
    let output: String
}

@MainActor
final class AgentAudioModel: ObservableObject {
    @Published var devices: [AudioDeviceInfo] = []
    @Published var activity: [String] = []
    @Published var lastError: String?
    @Published var isBusy = false
    @Published var captureAnalysis = ""
    @Published var captureTranscript = ""
    @Published var lastCaptureURL: URL?
    private var busyOperations = 0

    var bundledResources: URL? { Bundle.main.resourceURL }

    var cliURL: URL? {
        if let bundled = bundledResources?.appendingPathComponent("agentaudio"),
           FileManager.default.fileExists(atPath: bundled.path) {
            return bundled
        }
        let installed = URL(fileURLWithPath: "/usr/local/bin/agentaudio")
        return FileManager.default.fileExists(atPath: installed.path) ? installed : nil
    }

    func log(_ message: String) {
        activity.insert(message, at: 0)
        if activity.count > 80 { activity.removeLast() }
    }

    func refreshDevices() async {
        do {
            let output = try await runCLI(["list"])
            devices = Self.parseDevices(output)
            if devices.isEmpty {
                log("No AgentAudio devices are currently registered")
            } else {
                log("Found \(devices.count) AgentAudio device\(devices.count == 1 ? "" : "s")")
            }
            lastError = nil
        } catch {
            devices = []
            lastError = error.localizedDescription
            log("Device refresh failed: \(error.localizedDescription)")
        }
    }

    func speak(_ text: String, device: String, voice: String, rate: Int) async {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            lastError = "Enter text to speak first"
            return
        }
        await perform("Speaking through \(device)") {
            var args = ["speak", text, "--device", device, "--rate", String(rate)]
            if !voice.isEmpty { args += ["--voice", voice] }
            _ = try await runCLI(args)
        }
    }

    func playFile(_ path: String, device: String) async {
        await perform("Playing \(URL(fileURLWithPath: path).lastPathComponent) through \(device)") {
            _ = try await runCLI(["play", path, "--device", device])
        }
    }

    func tone(_ frequency: Int, seconds: Double, device: String) async {
        await perform("Playing a \(frequency) Hz tone through \(device)") {
            _ = try await runCLI(["tone", String(frequency), "--seconds", String(seconds), "--device", device])
        }
    }

    func record(device: String, seconds: Double) async -> URL? {
        let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent("AgentAudio", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH-mm-ss"
        let url = directory.appendingPathComponent("Capture \(formatter.string(from: Date())).wav")
        var success = false
        await perform("Recording \(device) for \(Int(seconds)) seconds") {
            _ = try await runCLI(["record", url.path, "--device", device, "--seconds", String(seconds)])
            success = true
        }
        return success ? url : nil
    }


    func transcribe(_ url: URL) async -> String? {
        do {
            let text = try await Self.transcribeFile(url)
            if let text, !text.isEmpty {
                log("Transcribed \(url.lastPathComponent)")
                return text
            }
            log("No speech was detected in \(url.lastPathComponent)")
            return nil
        } catch {
            lastError = error.localizedDescription
            log("Transcription failed: \(error.localizedDescription)")
            return nil
        }
    }

    func analyze(_ path: String) async -> String? {
        do {
            let output = try await runCLI(["analyze", path])
            log("Analysis: \(output.trimmingCharacters(in: .whitespacesAndNewlines))")
            lastError = nil
            return output.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            lastError = error.localizedDescription
            log("Analysis failed: \(error.localizedDescription)")
            return nil
        }
    }

    func runLoopbackTest(device: String) async -> String? {
        guard let script = bundledResources?.appendingPathComponent("scripts/loopback-test.sh"),
              FileManager.default.fileExists(atPath: script.path) else {
            lastError = "The bundled loopback test script is missing"
            return nil
        }
        let outputPath = NSTemporaryDirectory() + "agentaudio-gui-loopback.wav"
        beginBusy()
        defer { endBusy() }
        do {
            var environment = ProcessInfo.processInfo.environment
            if let cliURL {
                environment["PATH"] = cliURL.deletingLastPathComponent().path + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
            }
            let result = try await Self.run(script, arguments: [device, outputPath], environment: environment)
            let text = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            if result.status == 0 {
                log("Loopback self-test passed on \(device)")
                lastError = nil
                return text
            }
            throw NSError(domain: "AgentAudio", code: Int(result.status), userInfo: [NSLocalizedDescriptionKey: text.isEmpty ? "Loopback test failed" : text])
        } catch {
            lastError = error.localizedDescription
            log("Loopback self-test failed: \(error.localizedDescription)")
            return nil
        }
    }

    func openUpdateTool() async {
        await perform("Opening the latest AgentAudio updater") {
            _ = try await runCLI(["--update"])
        }
    }

    func openUninstallTool() async {
        await perform("Opening the latest AgentAudio uninstaller") {
            _ = try await runCLI(["--uninstall"])
        }
    }

    func installDrivers() async -> Bool {
        guard let resources = bundledResources else {
            lastError = "Application resources are unavailable"
            return false
        }
        let driversDirectory = resources.appendingPathComponent("Drivers", isDirectory: true)
        let drivers = ((try? FileManager.default.contentsOfDirectory(at: driversDirectory, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "driver" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        guard !drivers.isEmpty, let cliURL else {
            lastError = "The bundled drivers or CLI are missing"
            return false
        }

        var command = "set -e; mkdir -p /usr/local/bin /Library/Audio/Plug-Ins/HAL"
        for driver in drivers {
            let target = "/Library/Audio/Plug-Ins/HAL/" + driver.lastPathComponent
            command += " && rm -rf \(Self.shellQuote(target)) && cp -R \(Self.shellQuote(driver.path)) /Library/Audio/Plug-Ins/HAL/ && chown -R root:wheel \(Self.shellQuote(target))"
        }
        command += " && cp \(Self.shellQuote(cliURL.path)) /usr/local/bin/agentaudio && chmod 755 /usr/local/bin/agentaudio && { killall coreaudiod 2>/dev/null || true; }"

        let escaped = command.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let script = "do shell script \"\(escaped)\" with administrator privileges"
        isBusy = true
        defer { isBusy = false }
        do {
            let result = try await Self.run(URL(fileURLWithPath: "/usr/bin/osascript"), arguments: ["-e", script])
            if result.status != 0 {
                throw NSError(domain: "AgentAudio", code: Int(result.status), userInfo: [NSLocalizedDescriptionKey: result.output])
            }
            log("Installed AgentAudio devices")
            lastError = nil
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            await refreshDevices()
            return true
        } catch {
            lastError = error.localizedDescription
            log("Install failed: \(error.localizedDescription)")
            return false
        }
    }

    private func perform(_ description: String, operation: () async throws -> Void) async {
        beginBusy()
        defer { endBusy() }
        do {
            try await operation()
            log(description)
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            log("\(description) failed: \(error.localizedDescription)")
        }
    }

    private func beginBusy() {
        busyOperations += 1
        isBusy = true
    }

    private func endBusy() {
        busyOperations = max(0, busyOperations - 1)
        isBusy = busyOperations > 0
    }

    private func runCLI(_ arguments: [String]) async throws -> String {
        guard let cliURL else {
            throw NSError(domain: "AgentAudio", code: 1, userInfo: [NSLocalizedDescriptionKey: "agentaudio CLI is not installed or bundled"])
        }
        let result = try await Self.run(cliURL, arguments: arguments)
        if result.status != 0 {
            throw NSError(domain: "AgentAudio", code: Int(result.status), userInfo: [NSLocalizedDescriptionKey: result.output.trimmingCharacters(in: .whitespacesAndNewlines)])
        }
        return result.output
    }

    nonisolated static func run(_ executable: URL, arguments: [String], environment: [String: String]? = nil) async throws -> ProcessResult {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = executable
            process.arguments = arguments
            process.standardOutput = pipe
            process.standardError = pipe
            if let environment { process.environment = environment }
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return ProcessResult(status: process.terminationStatus, output: String(data: data, encoding: .utf8) ?? "")
        }.value
    }


    nonisolated static func transcribeFile(_ url: URL) async throws -> String? {
        let status = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard status == .authorized else {
            throw NSError(domain: "AgentAudio", code: 2, userInfo: [NSLocalizedDescriptionKey: "Speech recognition permission was not granted"])
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en_US")), recognizer.isAvailable else {
            throw NSError(domain: "AgentAudio", code: 3, userInfo: [NSLocalizedDescriptionKey: "Speech recognition is unavailable on this Mac"])
        }
        final class ResumeBox: @unchecked Sendable {
            private let lock = NSLock()
            private var resumed = false
            func claim() -> Bool {
                lock.lock()
                defer { lock.unlock() }
                if resumed { return false }
                resumed = true
                return true
            }
        }
        let box = ResumeBox()
        return await withCheckedContinuation { continuation in
            let request = SFSpeechURLRecognitionRequest(url: url)
            request.shouldReportPartialResults = false
            request.requiresOnDeviceRecognition = true
            recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal, box.claim() {
                    continuation.resume(returning: result.bestTranscription.formattedString)
                } else if error != nil, box.claim() {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    nonisolated static func parseDevices(_ output: String) -> [AudioDeviceInfo] {
        output.split(separator: "\n").compactMap { line in
            let columns = line.split(separator: "\t").map(String.init)
            guard columns.count >= 2, let id = Int(columns[0]), columns[1].contains("AgentAudio") else { return nil }
            func count(for prefix: String) -> Int {
                guard let range = columns.last?.range(of: prefix) else { return 0 }
                let tail = columns.last?[range.upperBound...] ?? ""
                return Int(String(tail.prefix(while: \.isNumber))) ?? 0
            }
            return AudioDeviceInfo(id: id, name: columns[1], inputs: count(for: "inputs="), outputs: count(for: "outputs="))
        }
    }

    nonisolated static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
