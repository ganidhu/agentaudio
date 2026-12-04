import AppKit
import CoreImage.CIFilterBuiltins
import QuartzCore
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Resolves the machine's current light/dark mode independently of SwiftUI's view-scoped
/// `preferredColorScheme` override. Voca never assigns `NSApp.appearance`, so the application-level
/// effective appearance still follows the system appearance while a settings preview is forced.
enum SystemAppearanceResolver {
    static var currentProfileName: String {
        profileName(for: NSApplication.shared.effectiveAppearance)
    }

    static func profileName(for appearance: NSAppearance) -> String {
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? "Dark" : "Light"
    }
}

enum VocaSettingsTheme {
    // Landing-page palette.
    static let brightGreen = Color(red: 74.0 / 255.0, green: 195.0 / 255.0, blue: 17.0 / 255.0)
    static let limeCream = Color(red: 220.0 / 255.0, green: 247.0 / 255.0, blue: 99.0 / 255.0)
    static let whiteSmoke = Color(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0)
    static let ironGrey = Color(red: 67.0 / 255.0, green: 80.0 / 255.0, blue: 88.0 / 255.0)
    static let greyOlive = Color(red: 132.0 / 255.0, green: 140.0 / 255.0, blue: 142.0 / 255.0)
    static let deepBlack = Color(red: 8.0 / 255.0, green: 9.0 / 255.0, blue: 9.0 / 255.0)
    static let surfaceBlack = Color(red: 13.0 / 255.0, green: 15.0 / 255.0, blue: 16.0 / 255.0)

    static let accent = limeCream
    static let accentSecondary = ironGrey

    static func tuningValue(_ key: String, default defaultValue: CGFloat) -> CGFloat {
        guard UserDefaults.standard.object(forKey: key) != nil else { return defaultValue }
        return CGFloat(UserDefaults.standard.double(forKey: key))
    }

    static func migrateGlassProfilesIfNeeded() {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "settingsGlassLightCanvasOpacityMigrated") == nil else { return }
        if let stored = defaults.object(forKey: "settingsGlassCanvasOpacityLight") as? Double,
           abs(stored - 0.93) < 0.001 {
            defaults.set(0.18, forKey: "settingsGlassCanvasOpacityLight")
        }
        if let live = defaults.object(forKey: "settingsGlassCanvasOpacity") as? Double,
           abs(live - 0.93) < 0.001 {
            defaults.set(0.18, forKey: "settingsGlassCanvasOpacity")
        }
        defaults.set(true, forKey: "settingsGlassLightCanvasOpacityMigrated")
    }

    static var glassTint: Color { adaptive(
        light: NSColor.black.withAlphaComponent(0.16 * tuningValue("settingsGlassTintStrength", default: 1)),
        dark: NSColor.black.withAlphaComponent(0.32 * tuningValue("settingsGlassTintStrength", default: 1))
    ) }

    private static func adaptive(
        light: NSColor,
        dark: NSColor,
        transparencyAlpha: CGFloat = 1
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let color = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            guard UserDefaults.standard.bool(forKey: "settingsTransparencyEnabled") else {
                return color
            }
            return color.withAlphaComponent(color.alphaComponent * transparencyAlpha)
        })
    }

    static var canvas: Color { adaptive(
        light: NSColor(red: 247.0 / 255.0, green: 247.0 / 255.0, blue: 247.0 / 255.0, alpha: 1),
        dark: NSColor(red: 8.0 / 255.0, green: 9.0 / 255.0, blue: 9.0 / 255.0, alpha: 1),
        transparencyAlpha: tuningValue("settingsGlassCanvasOpacity", default: 0.28)
    ) }

    // AGENTS: Opaque windowShell RGB must match opaque sidebar RGB. The rounded panel corners reveal this chrome; a mismatch is the sidebar divider.
    static var windowShell: Color { adaptive(
        light: NSColor(red: 213.0 / 255.0, green: 214.0 / 255.0, blue: 208.0 / 255.0, alpha: 1),
        dark: NSColor(red: 4.0 / 255.0, green: 5.0 / 255.0, blue: 5.0 / 255.0, alpha: 1),
        transparencyAlpha: tuningValue("settingsGlassSidebarOpacity", default: 0.25)
    ) }

    static let workspaceBorder = adaptive(
        light: NSColor.black.withAlphaComponent(0.055),
        dark: NSColor.white.withAlphaComponent(0.05)
    )

    static let workspaceShadow = adaptive(
        light: NSColor.clear,
        dark: NSColor.black.withAlphaComponent(0.16)
    )

    // AGENTS: Opaque values must match windowShell. Transparent must stay clear so sidebarChromeWash can paint chrome and corner gaps the same.
    static var sidebar: Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let transparent = UserDefaults.standard.bool(forKey: "settingsTransparencyEnabled")
            if transparent {
                return .clear
            }
            return dark
                ? NSColor(red: 4.0 / 255.0, green: 5.0 / 255.0, blue: 5.0 / 255.0, alpha: 1)
                : NSColor(red: 213.0 / 255.0, green: 214.0 / 255.0, blue: 208.0 / 255.0, alpha: 1)
        })
    }

    static var card: Color { adaptive(
        light: NSColor(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 242.0 / 255.0, alpha: 1),
        dark: NSColor(red: 18.0 / 255.0, green: 20.0 / 255.0, blue: 20.0 / 255.0, alpha: 1),
        transparencyAlpha: tuningValue("settingsGlassCardOpacity", default: 0.44)
    ) }

    static var cardHover: Color { adaptive(
        light: NSColor(red: 248.0 / 255.0, green: 248.0 / 255.0, blue: 248.0 / 255.0, alpha: 1),
        dark: NSColor(red: 22.0 / 255.0, green: 24.0 / 255.0, blue: 24.0 / 255.0, alpha: 1),
        transparencyAlpha: min(tuningValue("settingsGlassCardOpacity", default: 0.44) + 0.06, 1)
    ) }

    static var chip: Color { adaptive(
        light: NSColor.white.withAlphaComponent(0.82),
        dark: NSColor.white.withAlphaComponent(0.075),
        transparencyAlpha: tuningValue("settingsGlassControlOpacity", default: 0.58)
    ) }

    static let subtleFill = adaptive(
        light: NSColor(red: 17.0 / 255.0, green: 19.0 / 255.0, blue: 19.0 / 255.0, alpha: 0.035),
        dark: NSColor.white.withAlphaComponent(0.055)
    )

    static var subtleFillStrong: Color { adaptive(
        light: NSColor.white.withAlphaComponent(0.82),
        dark: NSColor.white.withAlphaComponent(0.075),
        transparencyAlpha: tuningValue("settingsGlassControlOpacity", default: 0.58)
    ) }

    static let border = adaptive(
        light: NSColor.black.withAlphaComponent(0.055),
        dark: NSColor.white.withAlphaComponent(0.075)
    )

    static let divider = adaptive(
        light: NSColor.black.withAlphaComponent(0.07),
        dark: NSColor.white.withAlphaComponent(0.07)
    )

    static let sidebarBorder = adaptive(
        light: NSColor.black.withAlphaComponent(0.06),
        dark: NSColor.white.withAlphaComponent(0.065)
    )

    static let primaryText = adaptive(
        light: NSColor(red: 20.0 / 255.0, green: 22.0 / 255.0, blue: 22.0 / 255.0, alpha: 1),
        dark: NSColor(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0, alpha: 1)
    )

    static let secondaryText = adaptive(
        light: NSColor(red: 17.0 / 255.0, green: 19.0 / 255.0, blue: 19.0 / 255.0, alpha: 0.58),
        dark: NSColor(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0, alpha: 0.58)
    )

    static let tertiaryText = adaptive(
        light: NSColor(red: 17.0 / 255.0, green: 19.0 / 255.0, blue: 19.0 / 255.0, alpha: 0.38),
        dark: NSColor(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0, alpha: 0.36)
    )

    static var selectedSidebarFill: Color { adaptive(
        light: NSColor.white.withAlphaComponent(0.82),
        dark: NSColor(red: 31.0 / 255.0, green: 31.0 / 255.0, blue: 31.0 / 255.0, alpha: 1),
        transparencyAlpha: tuningValue("settingsGlassSelectionOpacity", default: 0.52)
    ) }

    static let selectedSidebarText = adaptive(
        light: NSColor(red: 20.0 / 255.0, green: 22.0 / 255.0, blue: 22.0 / 255.0, alpha: 1),
        dark: NSColor(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0, alpha: 1)
    )

    static let sidebarSelectionRail = adaptive(
        light: NSColor(red: 220.0 / 255.0, green: 247.0 / 255.0, blue: 99.0 / 255.0, alpha: 1),
        dark: NSColor(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0, alpha: 0.9)
    )

    // Lime works as a fill/accent in light mode, but not as small text on pale surfaces.
    static let accentText = adaptive(
        light: NSColor(red: 67.0 / 255.0, green: 80.0 / 255.0, blue: 88.0 / 255.0, alpha: 1),
        dark: NSColor(red: 220.0 / 255.0, green: 247.0 / 255.0, blue: 99.0 / 255.0, alpha: 1)
    )

    static let sidebarHoverFill = adaptive(
        light: NSColor.white.withAlphaComponent(0.56),
        dark: NSColor.white.withAlphaComponent(0.055)
    )

    static var controlFill: Color { adaptive(
        light: NSColor.white.withAlphaComponent(0.82),
        dark: NSColor.white.withAlphaComponent(0.07),
        transparencyAlpha: tuningValue("settingsGlassControlOpacity", default: 0.58)
    ) }

    static let cardShadow = adaptive(
        light: NSColor.black.withAlphaComponent(0.075),
        dark: NSColor.black.withAlphaComponent(0.22)
    )

    static let cardHighlight = adaptive(
        light: NSColor.white.withAlphaComponent(0.82),
        dark: NSColor.white.withAlphaComponent(0.10)
    )

    static let rowIconFill = adaptive(
        light: NSColor.black.withAlphaComponent(0.04),
        dark: NSColor.white.withAlphaComponent(0.05)
    )

    static let rowIconText = adaptive(
        light: NSColor(red: 67.0 / 255.0, green: 80.0 / 255.0, blue: 88.0 / 255.0, alpha: 0.84),
        dark: NSColor(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0, alpha: 0.68)
    )
}

struct VocaBrandMark: View {
    var size: CGFloat = 32

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [VocaSettingsTheme.deepBlack, VocaSettingsTheme.ironGrey],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            HStack(alignment: .center, spacing: size * 0.055) {
                ForEach(0..<4, id: \.self) { index in
                    Capsule(style: .continuous)
                        .fill(VocaSettingsTheme.limeCream)
                        .frame(width: size * 0.075, height: size * CGFloat([0.34, 0.62, 0.46, 0.72][index]))
                }
            }
        }
        .frame(width: size, height: size)
        .overlay {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .stroke(Color.white.opacity(0.16), lineWidth: 1)
        }
        .shadow(color: VocaSettingsTheme.limeCream.opacity(0.16), radius: size * 0.22, y: size * 0.06)
    }
}

struct SettingsGlassBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("settingsLiquidGlassAmount") private var liquidGlassAmount = 0.0
    @AppStorage("settingsLiquidGlassStyle") private var liquidGlassStyle = 0.0
    @AppStorage("settingsLiquidGlassTint") private var liquidGlassTint = 0.0

    final class Coordinator {
        var observers: [NSObjectProtocol] = []

        deinit {
            for observer in observers {
                NotificationCenter.default.removeObserver(observer)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let host = NSView()
        let blur = NSVisualEffectView()
        blur.identifier = NSUserInterfaceItemIdentifier("settingsBlur")
        blur.autoresizingMask = [.width, .height]
        host.addSubview(blur)

        if #available(macOS 26.0, *) {
            let glass = AlwaysActiveGlassEffectView()
            glass.identifier = NSUserInterfaceItemIdentifier("settingsGlass")
            glass.autoresizingMask = [.width, .height]
            glass.contentView = NSView()
            host.addSubview(glass)
        }

        configure(host)
        observeFocusChanges(host, context: context)
        return host
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        configure(nsView)
        observeFocusChanges(nsView, context: context)
    }

    private func observeFocusChanges(_ host: NSView, context: Context) {
        guard context.coordinator.observers.isEmpty else { return }
        let names: [Notification.Name] = [
            NSWindow.didResignKeyNotification,
            NSWindow.didBecomeKeyNotification,
            NSWindow.didResignMainNotification,
            NSWindow.didBecomeMainNotification,
            NSApplication.didResignActiveNotification,
            NSApplication.didBecomeActiveNotification
        ]
        for name in names {
            let observer = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak host] _ in
                guard let host else { return }
                Self.lockActiveLook(on: host)
            }
            context.coordinator.observers.append(observer)
        }
    }

    private func configure(_ host: NSView) {
        let appearance = NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)
        if let blur = host.subviews.first(where: { $0.identifier?.rawValue == "settingsBlur" }) as? NSVisualEffectView {
            blur.frame = host.bounds
            blur.material = colorScheme == .light ? .fullScreenUI : material
            blur.blendingMode = blendingMode
            blur.state = .active
            blur.isEmphasized = true
            blur.appearance = appearance
            blur.alphaValue = 1
        }

        if #available(macOS 26.0, *),
           let glass = host.subviews.first(where: { $0.identifier?.rawValue == "settingsGlass" }) as? NSGlassEffectView {
            glass.frame = host.bounds
            glass.appearance = appearance
            glass.alphaValue = liquidGlassAmount
            glass.style = liquidGlassStyle < 0.5 ? .clear : .regular
            glass.tintColor = NSColor.black.withAlphaComponent(liquidGlassTint)
            Self.lockGlassEffect(glass)
        }
    }

    fileprivate static func lockActiveLook(on host: NSView) {
        if let blur = host.subviews.first(where: { $0.identifier?.rawValue == "settingsBlur" }) as? NSVisualEffectView {
            blur.state = .active
            blur.isEmphasized = true
        }
        if #available(macOS 26.0, *),
           let glass = host.subviews.first(where: { $0.identifier?.rawValue == "settingsGlass" }) as? NSGlassEffectView {
            lockGlassEffect(glass)
        }
    }

    @available(macOS 26.0, *)
    fileprivate static func lockGlassEffect(_ glass: NSGlassEffectView) {
        glass.setValue(false, forKey: "_subduedState")
        glass.setValue(false, forKey: "_scrimState")
    }
}

@available(macOS 26.0, *)
private final class AlwaysActiveGlassEffectView: NSGlassEffectView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        SettingsGlassBackground.lockGlassEffect(self)
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        SettingsGlassBackground.lockGlassEffect(self)
    }

    @objc func _windowChangedKeyState() {
        SettingsGlassBackground.lockGlassEffect(self)
    }
}


// Progressive edge blur adapted from usagimaru/ProgressiveBlur.
// It uses the public Core Image CIMaskedVariableBlur filter as a CALayer
// background filter, driven by a grayscale vertical mask.
enum VocaProgressiveBlurEdge {
    case top
    case bottom
}

struct VocaProgressiveBlur: NSViewRepresentable {
    var edge: VocaProgressiveBlurEdge
    var maxBlurRadius: CGFloat = 18

    func makeNSView(context: Context) -> VocaProgressiveBlurNSView {
        VocaProgressiveBlurNSView(edge: edge, maxBlurRadius: maxBlurRadius)
    }

    func updateNSView(_ nsView: VocaProgressiveBlurNSView, context: Context) {
        nsView.configure(edge: edge, maxBlurRadius: maxBlurRadius)
    }
}

final class VocaProgressiveBlurNSView: NSView {
    private var edge: VocaProgressiveBlurEdge
    private var maxBlurRadius: CGFloat
    private var lastMaskSize: CGSize = .zero

    init(edge: VocaProgressiveBlurEdge, maxBlurRadius: CGFloat) {
        self.edge = edge
        self.maxBlurRadius = maxBlurRadius
        super.init(frame: .zero)
        prepareLayer()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        applyFilterIfNeeded(force: bounds.size != lastMaskSize)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyFilterIfNeeded(force: true)
    }

    func configure(edge: VocaProgressiveBlurEdge, maxBlurRadius: CGFloat) {
        let changed = self.edge != edge || self.maxBlurRadius != maxBlurRadius
        self.edge = edge
        self.maxBlurRadius = maxBlurRadius
        applyFilterIfNeeded(force: changed)
    }

    private func prepareLayer() {
        wantsLayer = true
        layerUsesCoreImageFilters = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    private func applyFilterIfNeeded(force: Bool) {
        guard force, bounds.width > 1, bounds.height > 1, let layer else { return }
        guard let filter = CIFilter(name: "CIMaskedVariableBlur"),
              let maskImage = makeMaskImage(size: bounds.size) else { return }

        filter.setDefaults()
        filter.setValue(maskImage, forKey: "inputMask")
        filter.setValue(maxBlurRadius, forKey: kCIInputRadiusKey)
        layer.backgroundFilters = [filter]
        lastMaskSize = bounds.size
    }

    private func makeMaskImage(size: CGSize) -> CIImage? {
        let width = max(2, Int(size.width.rounded(.up)))
        let height = max(2, Int(size.height.rounded(.up)))
        let colorSpace = CGColorSpaceCreateDeviceGray()

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }

        // White = maximum blur, black = clear. Keep a short fully blurred shelf
        // at the edge, then ease out so text seems to disappear into the chrome.
        let values: [CGFloat] = [1.00, 1.00, 0.92, 0.72, 0.48, 0.26, 0.10, 0.025, 0.00]
        let locations: [CGFloat] = [0.00, 0.12, 0.24, 0.39, 0.54, 0.68, 0.80, 0.91, 1.00]
        let colors = values.map { CGColor(gray: $0, alpha: 1) } as CFArray

        guard let gradient = CGGradient(
            colorsSpace: colorSpace,
            colors: colors,
            locations: locations
        ) else { return nil }

        let midX = CGFloat(width) / 2
        let top = CGPoint(x: midX, y: CGFloat(height))
        let bottom = CGPoint(x: midX, y: 0)

        switch edge {
        case .top:
            context.drawLinearGradient(gradient, start: top, end: bottom, options: [])
        case .bottom:
            context.drawLinearGradient(gradient, start: bottom, end: top, options: [])
        }

        guard let cgImage = context.makeImage() else { return nil }
        return CIImage(cgImage: cgImage)
    }
}

struct VocaSettingsScrollEdgeBlur: View {
    let edge: VocaProgressiveBlurEdge

    var body: some View {
        VocaProgressiveBlur(
            edge: edge,
            maxBlurRadius: edge == .top ? 15 : 18
        )
        .frame(height: edge == .top ? 56 : 68)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct SettingsContentFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero

    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero {
            value = next
        }
    }
}

struct SettingsPage<Content: View>: View {
    let title: String
    let subtitle: String?
    let content: Content

    @State private var contentFrame: CGRect = .zero
    @State private var viewportHeight: CGFloat = 0

    init(title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        GeometryReader { viewport in
            ZStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        pageHeader
                        content
                    }
                    .frame(maxWidth: 890, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(.horizontal, 48)
                    .padding(.top, 50)
                    .padding(.bottom, 82)
                    .background(
                        GeometryReader { contentProxy in
                            Color.clear.preference(
                                key: SettingsContentFrameKey.self,
                                value: contentProxy.frame(in: .named("VocaSettingsScroll"))
                            )
                        }
                    )
                }
                .coordinateSpace(name: "VocaSettingsScroll")
                .scrollIndicators(.hidden)

                VStack(spacing: 0) {
                    VocaSettingsScrollEdgeBlur(edge: .top)
                        .opacity(showTopBlur ? 1 : 0)

                    Spacer(minLength: 0)

                    VocaSettingsScrollEdgeBlur(edge: .bottom)
                        .opacity(showBottomBlur ? 1 : 0)
                }
                .animation(.easeOut(duration: 0.16), value: showTopBlur)
                .animation(.easeOut(duration: 0.16), value: showBottomBlur)
                .allowsHitTesting(false)
            }
            .onAppear {
                viewportHeight = viewport.size.height
            }
            .onChange(of: viewport.size.height) { _, newHeight in
                viewportHeight = newHeight
            }
            .onPreferenceChange(SettingsContentFrameKey.self) { newFrame in
                contentFrame = newFrame
            }
        }
    }

    private var isScrollable: Bool {
        contentFrame.height > viewportHeight + 2
    }

    // Edge blur is a scroll affordance, not decoration. It only appears when
    // there is actually hidden content beyond that edge.
    private var showTopBlur: Bool {
        isScrollable && contentFrame.minY < -3
    }

    private var showBottomBlur: Bool {
        isScrollable && contentFrame.maxY > viewportHeight + 3
    }

    private var pageHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 36, weight: .semibold))
                .tracking(-1.35)
                .foregroundStyle(VocaSettingsTheme.primaryText)

            Text(subtitle ?? defaultSubtitle)
                .font(.system(size: 14.5, weight: .regular))
                .foregroundStyle(VocaSettingsTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 610, alignment: .leading)
        }
        .padding(.leading, 1)
        .padding(.bottom, 3)
    }

    private var defaultSubtitle: String {
        switch title {
        case "General":
            return "Set how Voca wakes, behaves, and sends your words."
        case "Appearance":
            return "Make Voca feel native to your Mac and your setup."
        case "Sounds":
            return "Choose the feedback you hear when Voca starts and finishes."
        case "Dictation":
            return "Control your microphone, language, and transcription preferences."
        case "Vocabulary":
            return "Teach Voca the names, terms, and spellings you actually use."
        case "Performance":
            return "Choose the balance between instant response and idle memory use."
        case "X Cross":
            return "Autocomplete where you want it, and nowhere you do not."
        case "AI Commands":
            return "Turn spoken requests into actions through your local agent."
        case "My Account":
            return "Your GAK Account, Voca access, and app information in one place."
        case "About Voca":
            return "Version details and the small print, without the boring look."
        default:
            return "Tune Voca to fit the way you work."
        }
    }
}

struct SettingsGroup<Content: View>: View {
    let title: String?
    let content: Content
    @State private var isHovered = false

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                HStack {
                    Text(title.uppercased())
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.95)
                        .foregroundStyle(VocaSettingsTheme.secondaryText)
                        .padding(.horizontal, 14)
                        .frame(height: 30)
                        .background(
                            Capsule(style: .continuous)
                                .fill(VocaSettingsTheme.chip)
                        )
                        .overlay {
                            Capsule(style: .continuous)
                                .stroke(VocaSettingsTheme.border, lineWidth: 0.7)
                        }
                    Spacer()
                }
                .padding(.horizontal, 22)
                .padding(.top, 20)
                .padding(.bottom, 10)
            }

            VStack(spacing: 0) {
                content
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(isHovered ? VocaSettingsTheme.cardHover : VocaSettingsTheme.card)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(VocaSettingsTheme.border, lineWidth: 1)
        }
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(VocaSettingsTheme.cardHighlight, lineWidth: 0.75)
                .mask(
                    LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center)
                )
                .allowsHitTesting(false)
        }
        .shadow(color: VocaSettingsTheme.cardShadow.opacity(isHovered ? 0.95 : 0.62), radius: isHovered ? 28 : 18, y: isHovered ? 12 : 8)
        .offset(y: isHovered ? -2 : 0)
        .animation(.easeOut(duration: 0.18), value: isHovered)
        .onHover { isHovered = $0 }
    }
}

struct SettingsRow<Accessory: View>: View {
    let icon: String
    let title: String
    let subtitle: String?
    let accentedIcon: Bool
    let accessory: Accessory

    init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        accentedIcon: Bool = false,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.accentedIcon = accentedIcon
        self.accessory = accessory()
    }

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(accentedIcon ? VocaSettingsTheme.deepBlack : VocaSettingsTheme.rowIconFill)
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(accentedIcon ? VocaSettingsTheme.limeCream : VocaSettingsTheme.rowIconText)
            }
            .frame(width: 34, height: 34)
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(VocaSettingsTheme.border.opacity(accentedIcon ? 0 : 1), lineWidth: 1)
            }
            .shadow(color: .black.opacity(accentedIcon ? 0.07 : 0.02), radius: 3, y: 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(VocaSettingsTheme.primaryText)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(VocaSettingsTheme.secondaryText)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 18)
            accessory
        }
        .padding(.horizontal, 22)
        .frame(minHeight: subtitle == nil ? 66 : 80)
        .contentShape(Rectangle())
    }
}

struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(VocaSettingsTheme.divider)
            .frame(height: 1)
            .padding(.leading, 67)
            .padding(.trailing, 22)
    }
}

struct VocaToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                configuration.isOn.toggle()
            }
        } label: {
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule(style: .continuous)
                    .fill(configuration.isOn ? VocaSettingsTheme.deepBlack : VocaSettingsTheme.controlFill)
                    .frame(width: 42, height: 24)
                    .overlay {
                        Capsule(style: .continuous)
                            .stroke(VocaSettingsTheme.border, lineWidth: 1)
                    }

                Circle()
                    .fill(configuration.isOn ? VocaSettingsTheme.limeCream : VocaSettingsTheme.greyOlive)
                    .frame(width: 18, height: 18)
                    .padding(3)
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
            }
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) {
                configuration.label
            }
            .toggleStyle(.switch)
        }
        .focusEffectDisabled()
    }
}



struct VocaKeycapPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        VocaKeycapPrimaryButton(configuration: configuration)
    }
}

private struct VocaKeycapPrimaryButton: View {
    let configuration: ButtonStyle.Configuration
    @State private var isHovered = false

    private var isPressed: Bool { configuration.isPressed }

    var body: some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(VocaSettingsTheme.deepBlack)
            .padding(.horizontal, 18)
            .frame(minHeight: 34)
            .background {
                Capsule(style: .continuous)
                    .fill(VocaSettingsTheme.limeCream)
                    .overlay {
                        Capsule(style: .continuous)
                            .fill(Color.black.opacity(isPressed ? 0.08 : 0))
                    }
                    .overlay(alignment: .top) {
                        Capsule(style: .continuous)
                            .stroke(Color.white.opacity(isPressed ? 0.10 : 0.34), lineWidth: 1)
                            .padding(0.5)
                            .mask(
                                LinearGradient(
                                    colors: [.white, .clear],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                    }
            }
            .scaleEffect(isPressed ? 0.96 : (isHovered ? 1.015 : 1))
            .offset(y: isPressed ? 1.5 : (isHovered ? -0.5 : 0))
            .shadow(
                color: VocaSettingsTheme.limeCream.opacity(isPressed ? 0.10 : (isHovered ? 0.36 : 0.24)),
                radius: isPressed ? 3 : (isHovered ? 14 : 10),
                y: isPressed ? 1 : (isHovered ? 6 : 4)
            )
            .shadow(
                color: Color.black.opacity(isPressed ? 0.05 : 0.12),
                radius: isPressed ? 2 : 7,
                y: isPressed ? 1 : 3
            )
            .animation(.spring(response: 0.28, dampingFraction: 0.78), value: isPressed)
            .animation(.timingCurve(0.22, 1, 0.32, 1, duration: 0.32), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

struct VocaPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(VocaSettingsTheme.deepBlack)
            .padding(.horizontal, 15)
            .frame(height: 32)
            .background(
                Capsule(style: .continuous)
                    .fill(VocaSettingsTheme.limeCream)
            )
            .shadow(color: VocaSettingsTheme.limeCream.opacity(configuration.isPressed ? 0.08 : 0.22), radius: 8, y: 3)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct VocaSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(VocaSettingsTheme.primaryText)
            .padding(.horizontal, 13)
            .frame(height: 30)
            .background(
                Capsule(style: .continuous)
                    .fill(VocaSettingsTheme.controlFill)
            )
            .overlay {
                Capsule(style: .continuous)
                    .stroke(VocaSettingsTheme.border, lineWidth: 1)
            }
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

struct VocaIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: 30, height: 30)
            .foregroundStyle(VocaSettingsTheme.primaryText)
            .background(
                Circle()
                    .fill(VocaSettingsTheme.controlFill)
            )
            .overlay {
                Circle().stroke(VocaSettingsTheme.border, lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
    }
}

struct VocaControlSurface: ViewModifier {
    var cornerRadius: CGFloat = 9

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 5)
            .frame(minHeight: 30)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(VocaSettingsTheme.controlFill)
            )
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(VocaSettingsTheme.border, lineWidth: 1)
            }
    }
}

extension View {
    func vocaControlSurface(cornerRadius: CGFloat = 9) -> some View {
        modifier(VocaControlSurface(cornerRadius: cornerRadius))
    }
}

struct VocaMenuPicker<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    var width: CGFloat = 164
    let title: (Option) -> String

    @State private var isExpanded = false
    @State private var hoveredIndex: Int?

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                Text(title(selection))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(VocaSettingsTheme.primaryText)
                    .lineLimit(1)

                Spacer(minLength: 6)

                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(VocaSettingsTheme.rowIconText)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .padding(.horizontal, 11)
            .frame(width: width, height: 31)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(VocaSettingsTheme.controlFill)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isExpanded ? VocaSettingsTheme.primaryText.opacity(0.12) : VocaSettingsTheme.border, lineWidth: 1)
            }
            .shadow(color: .black.opacity(isExpanded ? 0.06 : 0.02), radius: isExpanded ? 9 : 3, y: 3)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .popover(isPresented: $isExpanded, arrowEdge: .bottom) {
            ScrollView {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(options.indices, id: \.self) { index in
                    let option = options[index]
                    let selected = option == selection
                    let hovered = hoveredIndex == index

                    Button {
                        guard selection != option else {
                            isExpanded = false
                            return
                        }
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                        selection = option
                        isExpanded = false
                    } label: {
                        HStack(spacing: 9) {
                            Text(title(option))
                                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(VocaSettingsTheme.primaryText)
                                .lineLimit(1)

                            Spacer(minLength: 12)

                            if selected {
                                Circle()
                                    .fill(VocaSettingsTheme.limeCream)
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .padding(.horizontal, 11)
                        .frame(height: 31)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(
                                    selected
                                        ? VocaSettingsTheme.subtleFillStrong
                                        : (hovered ? VocaSettingsTheme.subtleFill : Color.clear)
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .onHover { hovering in
                        withAnimation(.easeOut(duration: 0.1)) {
                            hoveredIndex = hovering ? index : nil
                        }
                    }
                }
            }
            .padding(6)
            }
            .frame(width: max(width, 178), height: min(CGFloat(options.count) * 34 + 12, 330))
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(VocaSettingsTheme.card)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(VocaSettingsTheme.border, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.13), radius: 22, y: 10)
            .padding(4)
        }
    }
}

struct VocaSegmentedPicker<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    var hapticFeedback: Bool = false
    var allowsScrubbing: Bool = false
    let title: (Option) -> String

    @Namespace private var selectionMotion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredIndex: Int?
    @State private var isScrubbing = false

    init(
        options: [Option],
        selection: Binding<Option>,
        hapticFeedback: Bool = false,
        allowsScrubbing: Bool = false,
        title: @escaping (Option) -> String
    ) {
        self.options = options
        self._selection = selection
        self.hapticFeedback = hapticFeedback
        self.allowsScrubbing = allowsScrubbing
        self.title = title
    }

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 3) {
                ForEach(options.indices, id: \.self) { index in
                    let option = options[index]
                    let selected = option == selection
                    let hovered = hoveredIndex == index

                    Button {
                        select(option)
                    } label: {
                        Text(title(option))
                            .font(.system(size: 11, weight: selected ? .bold : .semibold))
                            .foregroundStyle(selected ? VocaSettingsTheme.deepBlack : VocaSettingsTheme.secondaryText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 29)
                            .background {
                                if selected {
                                    Capsule(style: .continuous)
                                        .fill(VocaSettingsTheme.limeCream)
                                        .shadow(color: VocaSettingsTheme.limeCream.opacity(0.24), radius: isScrubbing ? 9 : 5, y: 2)
                                        .matchedGeometryEffect(id: "vocaSegmentSelection", in: selectionMotion)
                                } else if hovered {
                                    Capsule(style: .continuous)
                                        .fill(VocaSettingsTheme.subtleFill)
                                }
                            }
                            .scaleEffect(selected && isScrubbing ? 1.025 : 1)
                            .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .focusEffectDisabled()
                    .onHover { hovering in
                        withAnimation(.easeOut(duration: 0.12)) {
                            hoveredIndex = hovering ? index : nil
                        }
                    }
                }
            }
            .padding(3)
            .background(
                Capsule(style: .continuous)
                    .fill(VocaSettingsTheme.controlFill)
            )
            .overlay {
                Capsule(style: .continuous)
                    .stroke(VocaSettingsTheme.border, lineWidth: 1)
            }
            .contentShape(Capsule(style: .continuous))
            .simultaneousGesture(
                DragGesture(minimumDistance: allowsScrubbing ? 0 : .infinity)
                    .onChanged { value in
                        guard allowsScrubbing, !options.isEmpty else { return }
                        isScrubbing = true
                        let inset: CGFloat = 3
                        let usableWidth = max(1, proxy.size.width - inset * 2)
                        let localX = min(max(value.location.x - inset, 0), usableWidth - 0.001)
                        let index = min(options.count - 1, max(0, Int((localX / usableWidth) * CGFloat(options.count))))
                        select(options[index])
                    }
                    .onEnded { _ in
                        guard allowsScrubbing else { return }
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                            isScrubbing = false
                        }
                    }
            )
        }
        .frame(height: 35)
    }

    private func select(_ option: Option) {
        guard option != selection else { return }

        if hapticFeedback {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }

        if reduceMotion {
            selection = option
        } else {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.78, blendDuration: 0.08)) {
                selection = option
            }
        }
    }
}
