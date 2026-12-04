import SwiftUI
import AppKit

@main
struct AgentAudioControlApp: App {
    @StateObject private var model = AgentAudioModel()
    @AppStorage("appAppearance") private var appearance = AppAppearance.system.rawValue

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("AgentAudio") {
            RootView()
                .environmentObject(model)
                .preferredColorScheme((AppAppearance(rawValue: appearance) ?? .system).colorScheme)
                .frame(minWidth: 1080, minHeight: 720)
        }
        .windowStyle(.hiddenTitleBar)
    }
}

struct RootView: View {
    @AppStorage("controlCenterOnboardingComplete") private var onboardingComplete = false
    @EnvironmentObject private var model: AgentAudioModel

    var body: some View {
        Group {
            if onboardingComplete {
                ControlCenterView()
            } else {
                OnboardingView()
            }
        }
        .background(VocaSettingsTheme.canvas)
        .background(WindowConfigurator())
        .task {
            await model.refreshDevices()
        }
    }
}

struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowConfiguratorView {
        WindowConfiguratorView()
    }

    func updateNSView(_ nsView: WindowConfiguratorView, context: Context) {
        nsView.configureWindow()
    }
}

final class WindowConfiguratorView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        configureWindow()
    }

    func configureWindow() {
        guard let window else { return }
        window.styleMask.insert(.fullSizeContentView)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.toolbar = nil
    }
}
