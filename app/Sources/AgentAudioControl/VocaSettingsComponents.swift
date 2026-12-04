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
    static let islandCornerRadius: CGFloat = 18

    // Product palette. Accent is the single warm-yellow brand token used by controls,
    // icons, selection, onboarding, and status emphasis in both appearances.
    private static let accentNS = NSColor(red: 255.0 / 255.0, green: 214.0 / 255.0, blue: 64.0 / 255.0, alpha: 1)
    private static let accentTextLightNS = NSColor(red: 133.0 / 255.0, green: 93.0 / 255.0, blue: 0.0 / 255.0, alpha: 1)
    static let accent = Color(nsColor: accentNS)
    static let whiteSmoke = Color(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0)
    static let ironGrey = Color(red: 67.0 / 255.0, green: 80.0 / 255.0, blue: 88.0 / 255.0)
    static let greyOlive = Color(red: 132.0 / 255.0, green: 140.0 / 255.0, blue: 142.0 / 255.0)
    static let deepBlack = Color(red: 8.0 / 255.0, green: 9.0 / 255.0, blue: 9.0 / 255.0)
    static let surfaceBlack = Color(red: 13.0 / 255.0, green: 15.0 / 255.0, blue: 16.0 / 255.0)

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
        light: NSColor(red: 249.0 / 255.0, green: 249.0 / 255.0, blue: 249.0 / 255.0, alpha: 1),
        dark: NSColor(red: 13.0 / 255.0, green: 15.0 / 255.0, blue: 15.0 / 255.0, alpha: 1),
        transparencyAlpha: tuningValue("settingsGlassCanvasOpacity", default: 0.28)
    ) }

    // The floating island supplies the sidebar separation now; the surrounding
    // shell intentionally matches the content canvas instead of reading as a strip.
    static var windowShell: Color { adaptive(
        light: NSColor(red: 249.0 / 255.0, green: 249.0 / 255.0, blue: 249.0 / 255.0, alpha: 1),
        dark: NSColor(red: 13.0 / 255.0, green: 15.0 / 255.0, blue: 15.0 / 255.0, alpha: 1),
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
                ? NSColor(red: 13.0 / 255.0, green: 15.0 / 255.0, blue: 15.0 / 255.0, alpha: 1)
                : NSColor(red: 249.0 / 255.0, green: 249.0 / 255.0, blue: 249.0 / 255.0, alpha: 1)
        })
    }

    static var card: Color { adaptive(
        light: NSColor.white,
        dark: NSColor(red: 22.0 / 255.0, green: 24.0 / 255.0, blue: 24.0 / 255.0, alpha: 1),
        transparencyAlpha: tuningValue("settingsGlassCardOpacity", default: 0.44)
    ) }

    static var cardHover: Color { adaptive(
        light: NSColor.white,
        dark: NSColor(red: 26.0 / 255.0, green: 28.0 / 255.0, blue: 28.0 / 255.0, alpha: 1),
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
        dark: NSColor(red: 34.0 / 255.0, green: 35.0 / 255.0, blue: 35.0 / 255.0, alpha: 1),
        transparencyAlpha: tuningValue("settingsGlassSelectionOpacity", default: 0.52)
    ) }

    static let selectedSidebarText = adaptive(
        light: NSColor(red: 20.0 / 255.0, green: 22.0 / 255.0, blue: 22.0 / 255.0, alpha: 1),
        dark: NSColor(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0, alpha: 1)
    )

    static let sidebarSelectionRail = adaptive(
        light: accentNS,
        dark: accentNS.withAlphaComponent(0.95)
    )

    // Accent yellow works as a fill in light mode, but small text needs a darker amber.
    static let accentText = adaptive(
        light: accentTextLightNS,
        dark: accentNS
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
        dark: NSColor.white.withAlphaComponent(0.085)
    )

    static let rowIconText = adaptive(
        light: NSColor(red: 67.0 / 255.0, green: 80.0 / 255.0, blue: 88.0 / 255.0, alpha: 0.84),
        dark: NSColor(red: 241.0 / 255.0, green: 242.0 / 255.0, blue: 238.0 / 255.0, alpha: 0.82)
    )

    static let accentedRowIconFill = adaptive(
        light: accentNS.withAlphaComponent(0.18),
        dark: accentNS.withAlphaComponent(0.14)
    )

    static let accentedRowIconText = adaptive(
        light: accentTextLightNS,
        dark: accentNS
    )
}

struct VocaBrandMark: View {
    var size: CGFloat = 32

    private static let logoImage: NSImage? = {
        guard let url = Bundle.module.url(forResource: "AgentAudioLogo", withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        Group {
            if let image = Self.logoImage {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            } else {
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
                                .fill(VocaSettingsTheme.accent)
                                .frame(width: size * 0.075, height: size * CGFloat([0.34, 0.62, 0.46, 0.72][index]))
                        }
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .stroke(Color.white.opacity(0.16), lineWidth: 1)
                }
            }
        }
        .frame(width: size, height: size)
        .shadow(color: VocaSettingsTheme.accent.opacity(0.10), radius: size * 0.16, y: size * 0.04)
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

            let resolvedSubtitle = subtitle ?? defaultSubtitle
            if !resolvedSubtitle.isEmpty {
                Text(resolvedSubtitle)
                    .font(.system(size: 14.5, weight: .regular))
                    .foregroundStyle(VocaSettingsTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 610, alignment: .leading)
            }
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
                    .fill(accentedIcon ? VocaSettingsTheme.accentedRowIconFill : VocaSettingsTheme.rowIconFill)
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(accentedIcon ? VocaSettingsTheme.accentedRowIconText : VocaSettingsTheme.rowIconText)
            }
            .frame(width: 34, height: 34)
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(VocaSettingsTheme.border, lineWidth: 1)
            }
            .shadow(color: .black.opacity(accentedIcon ? 0.04 : 0.02), radius: 3, y: 1)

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
                    .fill(configuration.isOn ? VocaSettingsTheme.accent : VocaSettingsTheme.controlFill)
                    .frame(width: 42, height: 24)
                    .overlay {
                        Capsule(style: .continuous)
                            .stroke(VocaSettingsTheme.border, lineWidth: 1)
                    }

                Circle()
                    .fill(Color.white)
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
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(VocaSettingsTheme.accent)
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.black.opacity(isPressed ? 0.08 : 0))
                    }
                    .overlay(alignment: .top) {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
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
                color: VocaSettingsTheme.accent.opacity(isPressed ? 0.07 : (isHovered ? 0.18 : 0.12)),
                radius: isPressed ? 2 : (isHovered ? 9 : 7),
                y: isPressed ? 1 : (isHovered ? 4 : 3)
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
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(VocaSettingsTheme.accent)
            )
            .shadow(color: VocaSettingsTheme.accent.opacity(configuration.isPressed ? 0.06 : 0.13), radius: 6, y: 2)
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
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(VocaSettingsTheme.controlFill)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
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
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(VocaSettingsTheme.controlFill)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(VocaSettingsTheme.border, lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
    }
}

struct VocaControlSurface: ViewModifier {
    var cornerRadius: CGFloat = 7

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
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(VocaSettingsTheme.controlFill)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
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
                                    .fill(VocaSettingsTheme.accent)
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .padding(.horizontal, 11)
                        .frame(height: 31)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(
                                    selected
                                        ? VocaSettingsTheme.subtleFillStrong
                                        : (hovered ? VocaSettingsTheme.subtleFill : Color.clear)
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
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
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(VocaSettingsTheme.accent)
                                        .shadow(color: VocaSettingsTheme.accent.opacity(0.24), radius: isScrubbing ? 9 : 5, y: 2)
                                        .matchedGeometryEffect(id: "vocaSegmentSelection", in: selectionMotion)
                                } else if hovered {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(VocaSettingsTheme.subtleFill)
                                }
                            }
                            .scaleEffect(selected && isScrubbing ? 1.025 : 1)
                            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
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
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(VocaSettingsTheme.controlFill)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(VocaSettingsTheme.border, lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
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
