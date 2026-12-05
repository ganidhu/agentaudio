import SwiftUI
import AppKit

enum ControlPage: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard"
    case inject = "Inject"
    case capture = "Capture"
    case devices = "Devices"
    case tests = "Tests"
    case settings = "Settings"

    var id: String { rawValue }
    var title: String { rawValue }
    var icon: String {
        switch self {
        case .dashboard: return "waveform.path.ecg"
        case .inject: return "speaker.wave.2.fill"
        case .capture: return "record.circle"
        case .devices: return "hifispeaker.2.fill"
        case .tests: return "checklist"
        case .settings: return "slider.horizontal.3"
        }
    }
}

struct ControlCenterView: View {
    @EnvironmentObject private var model: AgentAudioModel
    @State private var page: ControlPage = .dashboard

    var body: some View {
        HStack(spacing: 0) {
            ControlSidebar(selection: $page)
                .padding(.leading, 12)
                .padding(.trailing, 10)
                .padding(.vertical, 12)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(VocaSettingsTheme.canvas)
        }
        .background(VocaSettingsTheme.windowShell)
        .ignoresSafeArea(.container, edges: .top)
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .dashboard: DashboardView()
        case .inject: InjectView()
        case .capture: CaptureView()
        case .devices: DevicesView()
        case .tests: TestsView()
        case .settings: ControlSettingsView()
        }
    }
}

struct ControlSidebar: View {
    @Binding var selection: ControlPage
    @State private var hovered: ControlPage?
    @Namespace private var selectionAnimation

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                VocaBrandMark(size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text("AgentAudio")
                        .font(.system(size: 14.5, weight: .semibold))
                        .tracking(-0.2)
                        .foregroundStyle(VocaSettingsTheme.primaryText)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.top, 40)
            .padding(.bottom, 20)

            sidebarGroup("WORK", pages: [.dashboard, .inject, .capture])
            sidebarGroup("AUDIO", pages: [.devices, .tests])
                .padding(.top, 12)
            Spacer(minLength: 20)
            sidebarButton(.settings)
                .padding(.bottom, 18)
        }
        .padding(.horizontal, 14)
        .frame(width: 216)
        .frame(maxHeight: .infinity, alignment: .topLeading)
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

    private func sidebarGroup(_ label: String, pages: [ControlPage]) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold))
                .tracking(1.15)
                .foregroundStyle(VocaSettingsTheme.tertiaryText)
                .padding(.horizontal, 9)
                .padding(.bottom, 2)
            ForEach(pages) { item in sidebarButton(item) }
        }
    }

    private func sidebarButton(_ item: ControlPage) -> some View {
        let selected = selection == item
        let isHovered = hovered == item
        return Button {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) { selection = item }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: item.icon)
                    .font(.system(size: 13))
                    .foregroundStyle(selected ? VocaSettingsTheme.accentText : VocaSettingsTheme.secondaryText)
                    .frame(width: 16, height: 16)
                Text(item.title)
                    .font(.system(size: 13, weight: selected ? .medium : .regular))
                    .foregroundStyle(selected ? VocaSettingsTheme.selectedSidebarText : VocaSettingsTheme.primaryText.opacity(0.74))
                Spacer(minLength: 0)
                if selected {
                    Capsule(style: .continuous)
                        .fill(VocaSettingsTheme.sidebarSelectionRail)
                        .frame(width: 4, height: 15)
                        .matchedGeometryEffect(id: "controlSelectionRail", in: selectionAnimation)
                }
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(VocaSettingsTheme.selectedSidebarFill)
                        .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
                        .matchedGeometryEffect(id: "controlSelectionBackground", in: selectionAnimation)
                } else if isHovered {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(VocaSettingsTheme.sidebarHoverFill)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { hovered = hovering ? item : nil }
        }
    }
}

struct DashboardView: View {
    @EnvironmentObject private var model: AgentAudioModel

    var body: some View {
        SettingsPage(title: "Dashboard", subtitle: "") {
            HStack(spacing: 18) {
                MetricCard(title: "Virtual devices", value: "\(model.devices.count)", icon: "hifispeaker.2.fill")
                MetricCard(title: "Input streams", value: "\(model.devices.reduce(0) { $0 + $1.inputs })", icon: "mic.fill")
                MetricCard(title: "Output streams", value: "\(model.devices.reduce(0) { $0 + $1.outputs })", icon: "speaker.wave.2.fill")
            }

            SettingsGroup("Quick start") {
                SettingsRow(icon: "waveform", title: "Run a loopback self-test", subtitle: "Inject a tone into AgentAudio 1 and verify it returns on the same virtual microphone.", accentedIcon: true) {
                    Button("Run test") {
                        Task { _ = await model.runLoopbackTest(device: model.devices.first?.name ?? "AgentAudio 1") }
                    }
                    .buttonStyle(VocaKeycapPrimaryButtonStyle())
                    .disabled(model.isBusy)
                }
                SettingsDivider()
                SettingsRow(icon: "arrow.triangle.2.circlepath", title: "Refresh device fleet", subtitle: "Ask CoreAudio for the currently registered virtual devices and stream directions.") {
                    Button("Refresh") { Task { await model.refreshDevices() } }
                        .buttonStyle(VocaSecondaryButtonStyle())
                }
            }

            ActivityCard()
        }
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(VocaSettingsTheme.primaryText)
            Spacer()
            Text(value)
                .font(.system(size: 32, weight: .bold))
                .tracking(-1)
                .foregroundStyle(VocaSettingsTheme.primaryText)
            Text(title.uppercased())
                .font(.system(size: 9.5, weight: .bold))
                .tracking(1)
                .foregroundStyle(VocaSettingsTheme.tertiaryText)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(VocaSettingsTheme.card))
        .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
        .shadow(color: VocaSettingsTheme.cardShadow.opacity(0.5), radius: 16, y: 8)
    }
}

struct InjectView: View {
    @EnvironmentObject private var model: AgentAudioModel
    @AppStorage("injectVoice") private var voice = "Samantha"
    @AppStorage("injectRate") private var rate = 180
    @AppStorage("injectText") private var text = "Hello, this is an AgentAudio microphone test."
    @State private var selectedDevice = ""
    @State private var frequency = 660
    @State private var ratePopover = false
    @State private var toneSeconds = 2.0

    var body: some View {
        SettingsPage(title: "Inject", subtitle: "Generate native speech, play prerecorded fixtures, or send precise tones into a virtual microphone.") {
            SettingsGroup("Speech injection") {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        devicePicker
                        VocaMenuPicker(options: ["Samantha", "Alex", "Ava", "Zoe"], selection: $voice, width: 142) { $0 }
                    }

                    TextEditor(text: $text)
                        .font(.system(size: 14))
                        .frame(minHeight: 112)
                        .padding(10)
                        .scrollContentBackground(.hidden)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VocaSettingsTheme.controlFill))
                        .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }

                    HStack(spacing: 12) {
                        Button {
                            ratePopover.toggle()
                        } label: {
                            HStack(spacing: 7) {
                                Text("Rate \(rate) wpm")
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                            }
                        }
                        .buttonStyle(VocaSecondaryButtonStyle())
                        .popover(isPresented: $ratePopover, arrowEdge: .bottom) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Speech rate")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(VocaSettingsTheme.primaryText)
                                Slider(value: Binding(
                                    get: { Double(rate) },
                                    set: { rate = Int($0.rounded()) }
                                ), in: 120...260, step: 10)
                                HStack {
                                    Text("120")
                                    Spacer()
                                    Text("\(rate) wpm")
                                        .font(.system(size: 11, weight: .semibold))
                                    Spacer()
                                    Text("260")
                                }
                                .font(.system(size: 10))
                                .foregroundStyle(VocaSettingsTheme.tertiaryText)
                            }
                            .padding(16)
                            .frame(width: 240)
                        }
                        Spacer()
                        Button("Speak through mic") {
                            Task { await model.speak(text, device: selectedDevice, voice: voice, rate: rate) }
                        }
                        .buttonStyle(VocaKeycapPrimaryButtonStyle())
                        .disabled(selectedDevice.isEmpty)
                    }
                }
                .padding(22)
            }

            SettingsGroup("Fixture and tone injection") {
                SettingsRow(icon: "waveform", title: "Play prerecorded audio", subtitle: "Use WAV, AIFF, or another AVAudioFile-compatible fixture as microphone input.") {
                    Button("Choose file…") { chooseFile() }
                        .buttonStyle(VocaSecondaryButtonStyle())
                        .disabled(selectedDevice.isEmpty)
                }
                SettingsDivider()
                SettingsRow(icon: "waveform.path", title: "Generate a tone", subtitle: "Useful for fast loopback and level verification.") {
                    Stepper("\(frequency) Hz", value: $frequency, in: 110...1200, step: 110)
                        .frame(width: 150)
                }
                HStack {
                    Spacer()
                    Button("Tone") { Task { await model.tone(frequency, seconds: toneSeconds, device: selectedDevice) } }
                        .buttonStyle(VocaKeycapPrimaryButtonStyle())
                        .disabled(selectedDevice.isEmpty)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 18)
            }

            ActivityCard()
        }
        .onAppear { syncDevice() }
        .onChange(of: model.devices) { _, _ in syncDevice() }
    }

    @ViewBuilder
    private var devicePicker: some View {
        if model.devices.isEmpty {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 10, weight: .bold))
                Text("No devices installed")
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(VocaSettingsTheme.tertiaryText)
            .padding(.horizontal, 11)
            .frame(width: 178, height: 31)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(VocaSettingsTheme.controlFill))
            .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
        } else {
            VocaMenuPicker(options: model.devices.map(\.name), selection: $selectedDevice, width: 178) { $0 }
        }
    }

    private func syncDevice() {
        if selectedDevice.isEmpty || !model.devices.map(\.name).contains(selectedDevice) {
            selectedDevice = model.devices.first(where: { $0.name.contains("1") })?.name ?? model.devices.first?.name ?? ""
        }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            Task { await model.playFile(url.path, device: selectedDevice) }
        }
    }
}

struct CaptureView: View {
    @EnvironmentObject private var model: AgentAudioModel
    @State private var selectedDevice = ""
    @State private var seconds = 6.0

    var body: some View {
        SettingsPage(title: "Capture", subtitle: "Record what an app sends to a virtual output and inspect the resulting audio signal.") {
            SettingsGroup("Record output") {
                VStack(alignment: .leading, spacing: 17) {
                    HStack(spacing: 12) {
                        if model.devices.isEmpty {
                            Text("No devices installed")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(VocaSettingsTheme.tertiaryText)
                                .padding(.horizontal, 11)
                                .frame(width: 178, height: 31)
                                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(VocaSettingsTheme.controlFill))
                                .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(VocaSettingsTheme.border, lineWidth: 1) }
                        } else {
                            VocaMenuPicker(options: model.devices.map(\.name), selection: $selectedDevice, width: 178) { $0 }
                        }
                        Stepper("\(Int(seconds)) seconds", value: $seconds, in: 2...30, step: 1)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(VocaSettingsTheme.secondaryText)
                    }
                    HStack {
                        Text(model.lastCaptureURL?.path ?? "Captures are saved in Documents/AgentAudio")
                            .font(.system(size: 12))
                            .foregroundStyle(VocaSettingsTheme.secondaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button(model.isBusy ? "Working…" : "Record") {
                            Task {
                                if let url = await model.record(device: selectedDevice, seconds: seconds) {
                                    model.lastCaptureURL = url
                                    model.captureAnalysis = await model.analyze(url.path) ?? ""
                                    model.captureTranscript = await model.transcribe(url) ?? ""
                                }
                            }
                        }
                        .buttonStyle(VocaKeycapPrimaryButtonStyle())
                        .disabled(model.isBusy || selectedDevice.isEmpty)
                    }
                }
                .padding(22)
            }

            if !model.captureAnalysis.isEmpty {
                SettingsGroup("Analysis") {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(model.captureAnalysis, systemImage: "waveform")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(VocaSettingsTheme.primaryText)
                        Text("A nonzero peak means the virtual output ring captured audio. Use the second device for isolated response capture during full-duplex tests.")
                            .font(.system(size: 12))
                            .foregroundStyle(VocaSettingsTheme.secondaryText)
                    }
                    .padding(22)
                }
            }

            if !model.captureTranscript.isEmpty {
                SettingsGroup("Speech transcription") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(model.captureTranscript)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(VocaSettingsTheme.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Transcribed locally with Apple's Speech framework after capture.")
                            .font(.system(size: 12))
                            .foregroundStyle(VocaSettingsTheme.secondaryText)
                    }
                    .padding(22)
                }
            }

            ActivityCard()
        }
        .onAppear { syncDevice() }
        .onChange(of: model.devices) { _, _ in syncDevice() }
    }

    private func syncDevice() {
        if selectedDevice.isEmpty || !model.devices.map(\.name).contains(selectedDevice) {
            selectedDevice = model.devices.first(where: { $0.name.contains("2") })?.name ?? (model.devices.count > 1 ? model.devices[1].name : (model.devices.first?.name ?? ""))
        }
    }
}

struct DevicesView: View {
    @EnvironmentObject private var model: AgentAudioModel

    var body: some View {
        SettingsPage(title: "Devices", subtitle: "Inspect the virtual fleet and choose how apps under test should route input and output.") {
            SettingsGroup("Registered devices") {
                if model.devices.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("No AgentAudio devices are installed")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(VocaSettingsTheme.primaryText)
                        Text("Install the bundled virtual driver fleet, then refresh this panel.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(VocaSettingsTheme.secondaryText)
                        Button("Install CLI + devices") { Task { _ = await model.installDrivers() } }
                            .buttonStyle(VocaKeycapPrimaryButtonStyle())
                            .disabled(model.isBusy)
                    }
                    .padding(22)
                } else {
                    ForEach(Array(model.devices.enumerated()), id: \.element.id) { index, device in
                        if index > 0 { SettingsDivider() }
                        SettingsRow(icon: "hifispeaker", title: device.name, subtitle: "CoreAudio id \(device.id) · \(device.inputs) input stream · \(device.outputs) output stream") {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(VocaSettingsTheme.accent)
                                    .frame(width: 5, height: 5)
                                Text("Ready")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(VocaSettingsTheme.secondaryText)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(VocaSettingsTheme.controlFill, in: Capsule())
                            .overlay { Capsule().stroke(VocaSettingsTheme.border, lineWidth: 1) }
                        }
                    }
                }
            }

            SettingsGroup("Recommended full-duplex routing") {
                SettingsRow(icon: "mic", title: "Microphone rig", subtitle: "Set the app under test input to AgentAudio 1. Inject TTS, tones, or fixture files here.") { EmptyView() }
                SettingsDivider()
                SettingsRow(icon: "speaker.wave.2", title: "Speaker rig", subtitle: "Set the app under test output to AgentAudio 2. Record this device to capture only the app response.") { EmptyView() }
            }

            ActivityCard()
        }
    }
}

struct TestsView: View {
    @EnvironmentObject private var model: AgentAudioModel
    @State private var testOutput = ""

    var body: some View {
        SettingsPage(title: "Tests", subtitle: "Repeatable verification tools for agents, fixtures, and release validation.") {
            SettingsGroup("Automated checks") {
                SettingsRow(icon: "stethoscope", title: "Loopback diagnostic", subtitle: "Records AgentAudio while injecting a known tone, then reports peak and RMS.", accentedIcon: true) {
                    Button("Run") {
                        Task {
                            testOutput = await model.runLoopbackTest(device: model.devices.first?.name ?? "AgentAudio 1") ?? ""
                        }
                    }
                    .buttonStyle(VocaKeycapPrimaryButtonStyle())
                    .disabled(model.isBusy)
                }
                SettingsDivider()
                SettingsRow(icon: "terminal", title: "CLI contract", subtitle: "The GUI uses the same agentaudio commands agents can use directly, so workflows remain scriptable.") {
                    Button("Copy examples") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString("agentaudio doctor\nagentaudio speak \"hello\" --device \"AgentAudio 1\"\nagentaudio record response.wav --device \"AgentAudio 2\" --seconds 8", forType: .string)
                    }
                    .buttonStyle(VocaSecondaryButtonStyle())
                }
            }

            if !testOutput.isEmpty {
                SettingsGroup("Latest output") {
                    Text(testOutput)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(VocaSettingsTheme.secondaryText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(22)
                }
            }

            ActivityCard()
        }
    }
}

struct ControlSettingsView: View {
    @EnvironmentObject private var model: AgentAudioModel
    @AppStorage("appAppearance") private var appearance = AppAppearance.system.rawValue
    @AppStorage("settingsTransparencyEnabled") private var transparency = false
    @AppStorage("controlCenterOnboardingComplete") private var onboardingComplete = true

    var body: some View {
        SettingsPage(title: "Settings", subtitle: "Tune the control center without changing how agents use the CLI.") {
            SettingsGroup("Appearance") {
                SettingsRow(icon: "circle.lefthalf.filled", title: "Appearance", subtitle: "Use AgentAudio's adaptive settings visual language in light or dark mode.") {
                    VocaMenuPicker(options: AppAppearance.allCases, selection: Binding(
                        get: { AppAppearance(rawValue: appearance) ?? .system },
                        set: { appearance = $0.rawValue }
                    ), width: 132) { $0.title }
                }
                SettingsDivider()
                SettingsRow(icon: "sparkles", title: "Translucent surfaces", subtitle: "Allow AgentAudio's glass materials to show through supported panels.") {
                    Toggle("", isOn: $transparency)
                        .toggleStyle(VocaToggleStyle())
                        .labelsHidden()
                }
            }

            SettingsGroup("Updates") {
                SettingsRow(icon: "arrow.triangle.2.circlepath", title: "Update AgentAudio", subtitle: "Downloads the latest DMG and opens its install/update tool, including the CLI and drivers.") {
                    Button("Update") { Task { await model.openUpdateTool() } }
                        .buttonStyle(VocaSecondaryButtonStyle())
                }
                SettingsDivider()
                SettingsRow(icon: "trash", title: "Uninstall AgentAudio", subtitle: "Downloads the latest DMG uninstaller so removal behavior stays current.") {
                    Button("Uninstall") { Task { await model.openUninstallTool() } }
                        .buttonStyle(VocaSecondaryButtonStyle())
                }
            }

            SettingsGroup("Onboarding") {
                SettingsRow(icon: "arrow.counterclockwise", title: "Replay first-run setup", subtitle: "Return to the guided installation, routing, and loopback test flow.") {
                    Button("Replay") { onboardingComplete = false }
                        .buttonStyle(VocaSecondaryButtonStyle())
                }
            }

            ActivityCard()
        }
    }
}

struct ActivityCard: View {
    @EnvironmentObject private var model: AgentAudioModel
    @State private var expanded = false
    @State private var detailVisible = false

    private let detailMaxHeight: CGFloat = 420

    var body: some View {
        SettingsGroup("Activity") {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    toggle()
                } label: {
                    HStack(spacing: 11) {
                        Image(systemName: expanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(VocaSettingsTheme.tertiaryText)
                            .frame(width: 12)
                        Circle()
                            .fill(model.lastError == nil ? VocaSettingsTheme.accent : Color.orange)
                            .frame(width: 7, height: 7)
                        Text("Recent activity")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(model.lastError == nil ? VocaSettingsTheme.secondaryText : VocaSettingsTheme.primaryText)
                            .lineLimit(1)
                        if !model.activity.isEmpty {
                            Text("\(model.activity.count)")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(VocaSettingsTheme.tertiaryText)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule(style: .continuous).fill(VocaSettingsTheme.controlFill))
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 15)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 0) {
                    Divider()
                        .overlay(VocaSettingsTheme.divider)
                        .padding(.horizontal, 18)
                    VStack(alignment: .leading, spacing: 0) {
                        if let error = model.lastError {
                            ActivityRow(icon: "exclamationmark.triangle.fill", tint: .orange, text: concise(error))
                        }
                        if model.activity.isEmpty && model.lastError == nil {
                            Text("No activity yet")
                                .font(.system(size: 12.5))
                                .foregroundStyle(VocaSettingsTheme.tertiaryText)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 16)
                        } else {
                            ForEach(Array(model.activity.prefix(5).enumerated()), id: \.offset) { index, item in
                                if index > 0 || model.lastError != nil {
                                    Divider()
                                        .overlay(VocaSettingsTheme.divider.opacity(0.65))
                                        .padding(.leading, 48)
                                }
                                ActivityRow(
                                    icon: icon(for: item),
                                    tint: tint(for: item),
                                    text: concise(item)
                                )
                            }
                        }
                    }
                    .padding(.bottom, 5)
                }
                .frame(maxWidth: .infinity, maxHeight: expanded ? detailMaxHeight : 0, alignment: .top)
                .clipped()
                .opacity(detailVisible ? 1 : 0)
                .allowsHitTesting(expanded)
                .accessibilityHidden(!expanded)
            }
        }
    }

    private func toggle() {
        if expanded {
            withAnimation(.easeOut(duration: 0.08)) { detailVisible = false }
            withAnimation(.spring(response: 0.30, dampingFraction: 0.88).delay(0.04)) { expanded = false }
        } else {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.88)) { expanded = true }
            withAnimation(.easeOut(duration: 0.15).delay(0.11)) { detailVisible = true }
        }
    }

    private func concise(_ text: String) -> String {
        let flattened = text.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if flattened.contains("curl:") && flattened.contains("404") {
            return "Latest release asset is not available yet (404)"
        }
        if flattened.contains("No audio device matches") {
            return "No matching AgentAudio device is installed"
        }
        if flattened.contains("silent capture") {
            let suffix = flattened.components(separatedBy: "silent capture").last?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return suffix.isEmpty ? "Loopback self-test captured silence" : "Loopback self-test captured silence \(suffix)"
        }
        if flattened.count <= 150 { return flattened }
        return String(flattened.prefix(147)) + "…"
    }

    private func icon(for item: String) -> String {
        let lower = item.lowercased()
        if lower.contains("failed") || lower.contains("error") { return "exclamationmark.triangle.fill" }
        if lower.contains("passed") || lower.contains("found") || lower.contains("installed") { return "checkmark.circle.fill" }
        return "waveform"
    }

    private func tint(for item: String) -> Color {
        let lower = item.lowercased()
        if lower.contains("failed") || lower.contains("error") { return .orange }
        if lower.contains("passed") || lower.contains("found") || lower.contains("installed") { return VocaSettingsTheme.accent }
        return VocaSettingsTheme.tertiaryText
    }
}

private struct ActivityRow: View {
    let icon: String
    let tint: Color
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 15)
                .padding(.top, 2)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(VocaSettingsTheme.secondaryText)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
    }
}
