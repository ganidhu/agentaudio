// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AgentAudioControl",
    platforms: [.macOS(.v14)],
    targets: [.executableTarget(name: "AgentAudioControl", path: "Sources/AgentAudioControl", resources: [.process("Resources")])]
)
