import SwiftUI
import AppKit

@main
struct AgentAudioControlApp: App {
    @StateObject private var model = AgentAudioModel()
    @AppStorage("appAppearance") private var appearance = AppAppearance.system.rawValue

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
        removeLegacyBundleIfNeeded()
    }

    private func removeLegacyBundleIfNeeded() {
        let legacyPath = "/Applications/AgentAudioControl.app"
        guard Bundle.main.bundleURL.path == "/Applications/AgentAudio.app" else { return }
        try? FileManager.default.removeItem(atPath: legacyPath)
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
    private let desiredTitlebarHeight: CGFloat = 52
    private let trafficLightHorizontalInset: CGFloat = 20
    private var baseTitlebarHeight: CGFloat?
    private var baseButtonXPositions: [NSWindow.ButtonType: CGFloat] = [:]
    private var accessoryController: NSTitlebarAccessoryViewController?
    private weak var observedWindow: NSWindow?
    private var windowObservers: [NSObjectProtocol] = []

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        configureWindow()
    }

    override func layout() {
        super.layout()
        if let window {
            positionTrafficLights(in: window)
        }
    }

    deinit {
        windowObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    func configureWindow() {
        guard let window else { return }
        window.styleMask.insert(.fullSizeContentView)
        window.title = "AgentAudio"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.toolbar = nil

        if baseTitlebarHeight == nil {
            baseTitlebarHeight = titlebarHeight(in: window)
        }
        installAccessoryIfNeeded(in: window)
        observeWindowIfNeeded(window)
        positionTrafficLights(in: window)
        DispatchQueue.main.async { [weak self, weak window] in
            guard let self, let window else { return }
            self.positionTrafficLights(in: window)
        }
    }

    private func installAccessoryIfNeeded(in window: NSWindow) {
        guard accessoryController == nil, let baseTitlebarHeight else { return }
        let extraHeight = max(0, desiredTitlebarHeight - baseTitlebarHeight)
        guard extraHeight > 0 else { return }

        let controller = NSTitlebarAccessoryViewController()
        controller.view = NSView(frame: NSRect(origin: .zero, size: CGSize(width: 0, height: extraHeight)))
        window.addTitlebarAccessoryViewController(controller)
        accessoryController = controller
    }

    private func observeWindowIfNeeded(_ window: NSWindow) {
        guard observedWindow != window else { return }
        windowObservers.forEach { NotificationCenter.default.removeObserver($0) }
        windowObservers.removeAll()
        observedWindow = window

        let center = NotificationCenter.default
        windowObservers.append(center.addObserver(forName: NSWindow.didResizeNotification, object: window, queue: .main) { [weak self, weak window] _ in
            guard let self, let window else { return }
            self.positionTrafficLights(in: window)
        })
        windowObservers.append(center.addObserver(forName: NSWindow.willEnterFullScreenNotification, object: window, queue: .main) { [weak self] _ in
            self?.accessoryController?.isHidden = true
        })
        windowObservers.append(center.addObserver(forName: NSWindow.willExitFullScreenNotification, object: window, queue: .main) { [weak self, weak window] _ in
            guard let self, let window else { return }
            self.accessoryController?.isHidden = false
            self.positionTrafficLights(in: window)
        })
    }

    private func positionTrafficLights(in window: NSWindow) {
        guard !window.styleMask.contains(.fullScreen) else { return }
        let barHeight = titlebarHeight(in: window)
        for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            guard let button = window.standardWindowButton(type) else { continue }
            if baseButtonXPositions[type] == nil {
                baseButtonXPositions[type] = button.frame.origin.x
            }
            guard let baseX = baseButtonXPositions[type] else { continue }
            let y = max(0, (barHeight - button.frame.height) / 2)
            let target = NSPoint(x: baseX + trafficLightHorizontalInset, y: y)
            if abs(button.frame.origin.x - target.x) > 0.1 || abs(button.frame.origin.y - target.y) > 0.1 {
                button.setFrameOrigin(target)
            }
        }
    }

    private func titlebarHeight(in window: NSWindow) -> CGFloat {
        window.contentRect(forFrameRect: window.frame).height - window.contentLayoutRect.height
    }
}
