import SwiftUI
import AppKit

private enum OnboardingStep: Int, CaseIterable, Identifiable {
    case welcome
    case install
    case routing
    case firstTest
    case done

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .welcome: return "Welcome"
        case .install: return "Install"
        case .routing: return "Routing"
        case .firstTest: return "First test"
        case .done: return "Ready"
        }
    }
    var icon: String {
        switch self {
        case .welcome: return "waveform"
        case .install: return "shippingbox"
        case .routing: return "point.topleft.down.curvedto.point.bottomright.up"
        case .firstTest: return "checkmark.circle"
        case .done: return "sparkles"
        }
    }
}

struct OnboardingView: View {
    @EnvironmentObject private var model: AgentAudioModel
    @AppStorage("controlCenterOnboardingComplete") private var complete = false
    @State private var step: OnboardingStep = .welcome
    @State private var testPassed = false
    @State private var installAttempted = false

    var body: some View {
        HStack(spacing: 0) {
            rail
            VStack(spacing: 0) {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                footer
            }
            .background(VocaSettingsTheme.canvas)
        }
        .background(VocaSettingsTheme.windowShell)
    }

    private var rail: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                VocaBrandMark(size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("AgentAudio")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(VocaSettingsTheme.primaryText)
                    Text("FIRST RUN")
                        .font(.system(size: 8.5, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(VocaSettingsTheme.tertiaryText)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 48)
            .padding(.bottom, 34)

            ForEach(OnboardingStep.allCases) { item in
                HStack(spacing: 11) {
                    ZStack {
                        Circle()
                            .fill(item.rawValue <= step.rawValue ? VocaSettingsTheme.limeCream : VocaSettingsTheme.controlFill)
                            .frame(width: 22, height: 22)
                        Image(systemName: item.icon)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(item.rawValue <= step.rawValue ? VocaSettingsTheme.deepBlack : VocaSettingsTheme.secondaryText)
                    }
                    Text(item.title)
                        .font(.system(size: 12.5, weight: item == step ? .semibold : .medium))
                        .foregroundStyle(item.rawValue <= step.rawValue ? VocaSettingsTheme.primaryText : VocaSettingsTheme.tertiaryText)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .frame(height: 38)
            }
            Spacer()
        }
        .padding(.horizontal, 18)
        .frame(width: 242)
        .background(VocaSettingsTheme.sidebar)
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome: welcome
        case .install: install
        case .routing: routing
        case .firstTest: firstTest
        case .done: done
        }
    }

    private var welcome: some View {
        OnboardingCard(
            eyebrow: "WELCOME",
            title: "A virtual audio lab for agents\nthat need actual audio tests.",
            subtitle: "AgentAudio creates isolated virtual microphones and speakers, so agents can speak, play fixtures, capture responses, and verify real audio behavior end to end."
        ) {
            VStack(alignment: .leading, spacing: 20) {
                HeroLoopbackVisual()
                    .padding(.top, 12)
                AgentPromptCard()
            }
        }
    }

    private var install: some View {
        OnboardingCard(
            eyebrow: "STEP 1",
            title: model.devices.isEmpty ? "Install the CLI and virtual device fleet." : "Your virtual devices are live.",
            subtitle: model.devices.isEmpty
                ? "The app can install two bundled duplex loopback devices. macOS will ask for administrator approval because CoreAudio drivers live in a system directory."
                : "CoreAudio can see the AgentAudio fleet. Each device is independent, so injected prompts and captured responses do not bleed into each other."
        ) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    InstallStateIcon(ok: !model.devices.isEmpty)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.devices.isEmpty ? "Not installed yet" : "\(model.devices.count) device\(model.devices.count == 1 ? "" : "s") registered")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(VocaSettingsTheme.primaryText)
                        Text(model.devices.isEmpty ? "Recommended fleet: AgentAudio 1 and AgentAudio 2" : model.devices.map(\.name).joined(separator: " · "))
                            .font(.system(size: 12))
                            .foregroundStyle(VocaSettingsTheme.secondaryText)
                    }
                }

                if model.devices.isEmpty {
                    HStack(spacing: 12) {
                        Button(installAttempted ? "Try install again" : "Install devices") {
                            installAttempted = true
                            Task { _ = await model.installDrivers() }
                        }
                        .buttonStyle(VocaKeycapPrimaryButtonStyle())
                        .disabled(model.isBusy)
                        Button("Refresh") { Task { await model.refreshDevices() } }
                            .buttonStyle(VocaSecondaryButtonStyle())
                    }
                    Text("Terminal fallback: unzip the release package and run ./scripts/install-prebuilt.sh")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(VocaSettingsTheme.tertiaryText)
                }
            }
        }
    }

    private var routing: some View {
        OnboardingCard(
            eyebrow: "STEP 2",
            title: "Use one rig for input and another for output.",
            subtitle: "This is the small mental model that makes AgentAudio powerful: the loop inside each device moves audio forward, while separate devices keep prompts and responses isolated."
        ) {
            HStack(spacing: 16) {
                RoutingCard(icon: "mic.fill", title: "AgentAudio 1", subtitle: "App microphone", detail: "Speak or play prompts into this device.")
                Image(systemName: "arrow.right")
                    .foregroundStyle(VocaSettingsTheme.tertiaryText)
                RoutingCard(icon: "speaker.wave.2.fill", title: "AgentAudio 2", subtitle: "App output", detail: "Record this device to hear only the app response.")
            }
        }
    }

    private var firstTest: some View {
        OnboardingCard(
            eyebrow: "STEP 3",
            title: testPassed ? "Audio made the round trip." : "Prove the loop with one click.",
            subtitle: testPassed
                ? "The tone was injected into the virtual output and captured on the virtual input with a clear nonzero signal."
                : "The test records AgentAudio 1 while playing a calibrated tone through it. It takes about three seconds and does not use your real microphone."
        ) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    InstallStateIcon(ok: testPassed)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(testPassed ? "Loopback verified" : "Ready to self-test")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(VocaSettingsTheme.primaryText)
                        Text(testPassed ? "Your agents can now inject and capture audio." : "A valid result should show a peak near 0.35.")
                            .font(.system(size: 12))
                            .foregroundStyle(VocaSettingsTheme.secondaryText)
                    }
                }
                if !testPassed {
                    Button("Run first audio test") {
                        Task {
                            if let output = await model.runLoopbackTest(device: model.devices.first?.name ?? "AgentAudio 1") {
                                testPassed = output.contains("peak=0.350000") || output.contains("peak=0.") && !output.contains("peak=0.000000")
                            }
                        }
                    }
                    .buttonStyle(VocaKeycapPrimaryButtonStyle())
                    .disabled(model.isBusy || model.devices.isEmpty)
                }
            }
        }
    }

    private var done: some View {
        OnboardingCard(
            eyebrow: "READY",
            title: "Your audio test bench is set.",
            subtitle: "Use the main window for interactive control, or let agents drive the same workflows through the agentaudio CLI."
        ) {
            VStack(alignment: .leading, spacing: 12) {
                OnboardingCommand("agentaudio doctor")
                OnboardingCommand("agentaudio speak \"hello\" --device \"AgentAudio 1\"")
                OnboardingCommand("agentaudio record response.wav --device \"AgentAudio 2\" --seconds 8")
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if step != .welcome {
                Button("Back") { previous() }
                    .buttonStyle(VocaSecondaryButtonStyle())
            }
            Spacer()
            if step != .done {
                Button("Skip setup") { complete = true }
                    .buttonStyle(VocaSecondaryButtonStyle())
            }
            if step != .done {
                Button(step == .firstTest ? "Finish" : "Continue") { next() }
                    .buttonStyle(VocaKeycapPrimaryButtonStyle())
                    .disabled(step == .install && model.devices.isEmpty)
            } else {
                Button("Open control center") { complete = true }
                    .buttonStyle(VocaKeycapPrimaryButtonStyle())
            }
        }
        .padding(.horizontal, 34)
        .padding(.vertical, 22)
        .background(VocaSettingsTheme.canvas)
    }

    private func next() {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
            step = OnboardingStep(rawValue: min(step.rawValue + 1, OnboardingStep.done.rawValue)) ?? .done
        }
    }

    private func previous() {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
            step = OnboardingStep(rawValue: max(step.rawValue - 1, 0)) ?? .welcome
        }
    }
}

struct OnboardingCard<Content: View>: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    let content: Content

    init(eyebrow: String, title: String, subtitle: String, @ViewBuilder content: () -> Content) {
        self.eyebrow = eyebrow
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Text(eyebrow)
                .font(.system(size: 10, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(VocaSettingsTheme.accentText)
            Text(title)
                .font(.system(size: 42, weight: .semibold))
                .tracking(-1.8)
                .foregroundStyle(VocaSettingsTheme.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.system(size: 15))
                .foregroundStyle(VocaSettingsTheme.secondaryText)
                .frame(maxWidth: 650, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            content
        }
        .frame(maxWidth: 760, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .padding(.horizontal, 52)
    }
}


struct AgentPromptCard: View {
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("AGENT SETUP PROMPT")
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(VocaSettingsTheme.tertiaryText)
                Spacer()
                Button(copied ? "Copied" : "Copy prompt") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(AgentPromptCard.prompt, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copied = false }
                }
                .buttonStyle(VocaSecondaryButtonStyle())
                Button("GitHub docs") {
                    if let url = URL(string: "https://docs.github.com/en/copilot/how-tos/copilot-on-github/customize-copilot/customize-cloud-agent/customize-the-agent-environment") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(VocaSecondaryButtonStyle())
            }
            Text("Paste this into a macOS-capable agent to install AgentAudio, verify the virtual devices, inject speech into AgentAudio 1, capture responses from AgentAudio 2, and report loopback peak/RMS before claiming success.")
                .font(.system(size: 12))
                .foregroundStyle(VocaSettingsTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VocaSettingsTheme.controlFill))
        .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
    }

    static let prompt = """
    Set up AgentAudio on this Mac for virtual audio testing. Download and unzip the latest release from https://github.com/ganidhu/agentaudio/releases/latest/download/agentaudio-macos-universal.zip, run ./scripts/install-prebuilt.sh with administrator approval, then verify with agentaudio doctor and agentaudio list. Use AgentAudio 1 as the app microphone/input rig and AgentAudio 2 as the app speaker/output rig. Inject prompts with agentaudio speak or agentaudio play into AgentAudio 1. Capture responses with agentaudio record from AgentAudio 2 and inspect them with agentaudio analyze. Run ./scripts/loopback-test.sh "AgentAudio 1" and report the measured peak/RMS before claiming setup works. Do not use the real microphone or speaker unless explicitly asked.
    """
}

struct HeroLoopbackVisual: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            let base = (timeline.date.timeIntervalSinceReferenceDate * 0.22).truncatingRemainder(dividingBy: 1)
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                VocaSettingsTheme.controlFill.opacity(0.72),
                                VocaSettingsTheme.limeCream.opacity(0.08),
                                VocaSettingsTheme.controlFill.opacity(0.48)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(VocaSettingsTheme.border, lineWidth: 1)
                    }

                Circle()
                    .stroke(VocaSettingsTheme.limeCream.opacity(0.09), lineWidth: 24)
                    .frame(width: 230, height: 230)
                    .blur(radius: 2)
                    .offset(x: 0, y: -62)

                VStack(spacing: 30) {
                    FlowLane(label: "PROMPT IN", progress: base, reverse: false)
                    FlowLane(label: "RESPONSE OUT", progress: (base + 0.48).truncatingRemainder(dividingBy: 1), reverse: true)
                }
                .padding(.horizontal, 118)
                .padding(.top, 7)

                HStack {
                    EndpointNode(icon: "mic.fill", title: "INPUT RIG", device: "AgentAudio 1")
                    Spacer()
                    EndpointNode(icon: "speaker.wave.2.fill", title: "OUTPUT RIG", device: "AgentAudio 2")
                }
                .padding(.horizontal, 22)

                Label("DUPLEX LOOPBACK", systemImage: "arrow.left.arrow.right")
                    .font(.system(size: 8, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(VocaSettingsTheme.deepBlack)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule(style: .continuous).fill(VocaSettingsTheme.limeCream))
                    .shadow(color: VocaSettingsTheme.limeCream.opacity(0.34), radius: 10, y: 3)
            }
            .frame(height: 140)
        }
    }
}

private struct FlowLane: View {
    let label: String
    let progress: Double
    let reverse: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack {
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                VocaSettingsTheme.ironGrey.opacity(0.08),
                                VocaSettingsTheme.limeCream.opacity(0.34),
                                VocaSettingsTheme.ironGrey.opacity(0.08)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 3)

                ForEach(0..<3, id: \.self) { index in
                    ParticleDot(progress: particleProgress(index), reverse: reverse, width: width, scale: 1 - Double(index) * 0.2)
                }

                Text(label)
                    .font(.system(size: 7.5, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(VocaSettingsTheme.tertiaryText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule(style: .continuous).fill(VocaSettingsTheme.canvas.opacity(0.86)))
                    .offset(y: -13)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 22)
    }

    private func particleProgress(_ index: Int) -> Double {
        (progress + Double(index) * 0.075).truncatingRemainder(dividingBy: 1)
    }
}

private struct ParticleDot: View {
    let progress: Double
    let reverse: Bool
    let width: CGFloat
    let scale: Double

    var body: some View {
        let travel = max(width - 10, 1)
        let progressWidth = travel * CGFloat(progress)
        let x = reverse ? width / 2 - 5 - progressWidth : -width / 2 + 5 + progressWidth
        Circle()
            .fill(VocaSettingsTheme.limeCream.opacity(scale))
            .frame(width: 8 * scale, height: 8 * scale)
            .shadow(color: VocaSettingsTheme.limeCream.opacity(0.5 * scale), radius: 8)
            .offset(x: x)
    }
}

private struct EndpointNode: View {
    let icon: String
    let title: String
    let device: String

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .stroke(VocaSettingsTheme.limeCream.opacity(0.24), lineWidth: 5)
                    .frame(width: 58, height: 58)
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [VocaSettingsTheme.deepBlack, VocaSettingsTheme.surfaceBlack],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 49, height: 49)
                    .overlay {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                    }
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(VocaSettingsTheme.limeCream)
            }
            .shadow(color: VocaSettingsTheme.limeCream.opacity(0.20), radius: 12, y: 4)
            Text(title)
                .font(.system(size: 7.5, weight: .bold))
                .tracking(1)
                .foregroundStyle(VocaSettingsTheme.tertiaryText)
            Text(device)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(VocaSettingsTheme.primaryText)
        }
        .frame(width: 104)
    }
}

struct InstallStateIcon: View {
    let ok: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(ok ? VocaSettingsTheme.limeCream : VocaSettingsTheme.controlFill)
                .frame(width: 48, height: 48)
            Image(systemName: ok ? "checkmark" : "waveform")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(ok ? VocaSettingsTheme.deepBlack : VocaSettingsTheme.secondaryText)
        }
        .overlay { Circle().stroke(VocaSettingsTheme.border, lineWidth: 1) }
    }
}

struct RoutingCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(VocaSettingsTheme.accentText)
            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(VocaSettingsTheme.primaryText)
            Text(subtitle.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(1)
                .foregroundStyle(VocaSettingsTheme.tertiaryText)
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(VocaSettingsTheme.secondaryText)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(VocaSettingsTheme.card))
        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
    }
}

struct OnboardingCommand: View {
    let command: String

    init(_ command: String) { self.command = command }

    var body: some View {
        Text(command)
            .font(.system(size: 12, design: .monospaced))
            .foregroundStyle(VocaSettingsTheme.primaryText)
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(VocaSettingsTheme.controlFill))
            .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
    }
}
