import SwiftUI
import AppKit

private enum OnboardingStep: Int, CaseIterable, Identifiable {
    case welcome
    case cli
    case devices
    case install
    case routing
    case firstTest
    case done

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .welcome: return "Welcome"
        case .cli: return "CLI"
        case .devices: return "Devices"
        case .install: return "Install"
        case .routing: return "Routing"
        case .firstTest: return "First test"
        case .done: return "Ready"
        }
    }
    var icon: String {
        switch self {
        case .welcome: return "waveform"
        case .cli: return "terminal"
        case .devices: return "speaker.wave.2"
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
                .padding(.leading, 12)
                .padding(.trailing, 10)
                .padding(.vertical, 12)
            VStack(spacing: 0) {
                progressRail
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                footer
            }
            .background(VocaSettingsTheme.canvas)
        }
        .background(VocaSettingsTheme.windowShell)
        .ignoresSafeArea(.container, edges: .top)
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
            .padding(.top, 40)
            .padding(.bottom, 26)

            ForEach(OnboardingStep.allCases) { item in
                HStack(spacing: 11) {
                    ZStack {
                        Circle()
                            .fill(item.rawValue <= step.rawValue ? VocaSettingsTheme.accent : VocaSettingsTheme.controlFill)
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
        .padding(.horizontal, 16)
        .frame(width: 216)
        .background(
            RoundedRectangle(cornerRadius: VocaSettingsTheme.islandCornerRadius, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay {
            RoundedRectangle(cornerRadius: VocaSettingsTheme.islandCornerRadius, style: .continuous)
                .stroke(VocaSettingsTheme.sidebarBorder, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: VocaSettingsTheme.islandCornerRadius, style: .continuous))
        .shadow(color: Color.black.opacity(0.08), radius: 16, y: 7)
    }

    private var progressRail: some View {
        HStack(spacing: 7) {
            ForEach(OnboardingStep.allCases) { item in
                Capsule(style: .continuous)
                    .fill(item.rawValue <= step.rawValue ? VocaSettingsTheme.accent : VocaSettingsTheme.primaryText.opacity(0.14))
                    .frame(width: item == step ? 64 : 44, height: 6)
                    .shadow(color: VocaSettingsTheme.accent.opacity(item == step ? 0.28 : 0), radius: 7, y: 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 56)
        .padding(.top, 22)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: step)
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome: welcome
        case .cli: cli
        case .devices: devices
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
            VStack(alignment: .leading, spacing: 22) {
                CapabilityStrip()
                AgentPromptCard()
            }
        }
    }

    private var cli: some View {
        OnboardingCard(
            eyebrow: "STEP 1",
            title: "First, agents get a simple CLI.",
            subtitle: "The agentaudio command is the scriptable control surface for device discovery, speech injection, output capture, and signal analysis."
        ) {
            VStack(alignment: .leading, spacing: 12) {
                CliIntroRow(command: "agentaudio list", detail: "Discover the registered virtual devices and stream directions.")
                CliIntroRow(command: "agentaudio speak", detail: "Generate native speech and inject it through a virtual microphone.")
                CliIntroRow(command: "agentaudio record", detail: "Capture isolated output from a virtual speaker for verification.")
            }
            .frame(maxWidth: 610, alignment: .leading)
        }
    }

    private var devices: some View {
        OnboardingCard(
            eyebrow: "STEP 2",
            title: "Then CoreAudio gets isolated virtual devices.",
            subtitle: "Each device is duplex inside itself, while separate devices stay independent so prompts and responses do not bleed into each other."
        ) {
            VStack(alignment: .leading, spacing: 12) {
                DeviceIntroRow(icon: "mic.fill", title: "AgentAudio 1", detail: "Use this as the microphone rig when injecting prompts into the app under test.")
                DeviceIntroRow(icon: "speaker.wave.2.fill", title: "AgentAudio 2", detail: "Use this as the speaker rig when recording only the app response.")
            }
            .frame(maxWidth: 610, alignment: .leading)
        }
    }

    private var install: some View {
        OnboardingCard(
            eyebrow: "STEP 3",
            title: model.devices.isEmpty ? "Install both pieces together." : "Your virtual devices are live.",
            subtitle: model.devices.isEmpty
                ? "One approved install copies the CLI and drivers, then restarts macOS audio services so CoreAudio can register the fleet. Audio may drop briefly; your Mac does not reboot."
                : "CoreAudio can see the AgentAudio fleet. Each device is independent, so injected prompts and captured responses do not bleed into each other."
        ) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 15) {
                    InstallStateIcon(ok: !model.devices.isEmpty)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(model.devices.isEmpty ? "Not installed yet" : "\(model.devices.count) device\(model.devices.count == 1 ? "" : "s") registered")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(VocaSettingsTheme.primaryText)
                        Text(model.devices.isEmpty ? "Recommended fleet: AgentAudio 1 and AgentAudio 2" : model.devices.map(\.name).joined(separator: " · "))
                            .font(.system(size: 12))
                            .foregroundStyle(VocaSettingsTheme.secondaryText)
                    }
                    Spacer()
                }

                if model.devices.isEmpty {
                    HStack(spacing: 10) {
                        Button(installAttempted ? "Try install again" : "Install CLI + devices") {
                            installAttempted = true
                            Task { _ = await model.installDrivers() }
                        }
                        .buttonStyle(VocaKeycapPrimaryButtonStyle())
                        .disabled(model.isBusy)
                        Button("Refresh") { Task { await model.refreshDevices() } }
                            .buttonStyle(VocaSecondaryButtonStyle())
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: 560, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VocaSettingsTheme.controlFill.opacity(0.72)))
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
        }
    }

    private var routing: some View {
        OnboardingCard(
            eyebrow: "STEP 4",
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
            eyebrow: "STEP 5",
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
                    .focusable(false)
                    .keyboardShortcut("[", modifiers: [.command])
                    .help("Back (⌘[)")
            }
            Spacer()
            if step != .done {
                Button("Skip setup") { complete = true }
                    .buttonStyle(VocaSecondaryButtonStyle())
                    .focusable(false)
                    .keyboardShortcut(.escape, modifiers: [])
                    .help("Skip setup (Esc)")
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
        VStack(alignment: .leading, spacing: 24) {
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 56)
        .padding(.top, 34)
        .padding(.bottom, 28)
    }
}


struct AgentPromptCard: View {
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .center, spacing: 12) {
                Text("AGENT SETUP PROMPT")
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(VocaSettingsTheme.tertiaryText)
                Spacer()
                HStack(spacing: 9) {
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
            }
            Text("Paste this into a macOS-capable agent to install AgentAudio, verify the virtual devices, inject speech into AgentAudio 1, capture responses from AgentAudio 2, and report loopback peak/RMS before claiming success.")
                .font(.system(size: 12))
                .foregroundStyle(VocaSettingsTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VocaSettingsTheme.controlFill.opacity(0.78)))
        .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
    }

    static let prompt = """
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
    """
}

struct CliIntroRow: View {
    let command: String
    let detail: String

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(command)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(VocaSettingsTheme.primaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(VocaSettingsTheme.accent.opacity(0.18)))
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(VocaSettingsTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(VocaSettingsTheme.controlFill.opacity(0.68)))
        .overlay { RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
    }
}

struct DeviceIntroRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(VocaSettingsTheme.accent)
                .frame(width: 30, height: 30)
                .overlay {
                    Image(systemName: icon)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(VocaSettingsTheme.deepBlack)
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(VocaSettingsTheme.primaryText)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(VocaSettingsTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(VocaSettingsTheme.controlFill.opacity(0.68)))
        .overlay { RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
    }
}

struct CapabilityStrip: View {
    var body: some View {
        HStack(spacing: 12) {
            CapabilityCard(icon: "mic.fill", title: "Inject", detail: "Speech, fixtures, and tones")
            CapabilityCard(icon: "speaker.wave.2.fill", title: "Capture", detail: "Isolated app output")
            CapabilityCard(icon: "checkmark.circle", title: "Verify", detail: "Peak, RMS, and transcript")
        }
    }
}

private struct CapabilityCard: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(VocaSettingsTheme.accent)
                .frame(width: 30, height: 30)
                .overlay {
                    Image(systemName: icon)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(VocaSettingsTheme.deepBlack)
                }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(VocaSettingsTheme.primaryText)
                Text(detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(VocaSettingsTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(VocaSettingsTheme.controlFill.opacity(0.68)))
        .overlay { RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
    }
}

struct InstallStateIcon: View {
    let ok: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(ok ? VocaSettingsTheme.accent : VocaSettingsTheme.controlFill)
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
