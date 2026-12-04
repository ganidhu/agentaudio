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
        .windowToolbarStyle(.unifiedCompact)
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
        .task {
            await model.refreshDevices()
        }
    }
}
