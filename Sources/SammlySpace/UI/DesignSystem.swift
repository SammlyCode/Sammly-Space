import AppKit
import Combine
import SwiftUI

// MARK: - Live Accessibility Display Preferences (Reduce Transparency & Increase Contrast)

final class AccessibilityDisplayMonitor: ObservableObject {
    static let shared = AccessibilityDisplayMonitor()

    @Published private(set) var reduceTransparency: Bool
    @Published private(set) var increaseContrast: Bool

    private var observer: NSObjectProtocol?

    private init() {
        let ws = NSWorkspace.shared
        self.reduceTransparency = ws.accessibilityDisplayShouldReduceTransparency
        self.increaseContrast = ws.accessibilityDisplayShouldIncreaseContrast
        self.observer = ws.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            let ws = NSWorkspace.shared
            self.reduceTransparency = ws.accessibilityDisplayShouldReduceTransparency
            self.increaseContrast = ws.accessibilityDisplayShouldIncreaseContrast
        }
    }

    deinit {
        if let observer = observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }
}

// MARK: - Native macOS Frosted Glass (NSVisualEffectView, blendingMode = .behindWindow)

struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active
    var emphasized: Bool = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.translatesAutoresizingMaskIntoConstraints = true
        v.autoresizingMask = [.width, .height]
        v.material = material
        v.blendingMode = blendingMode
        v.state = state
        v.isEmphasized = emphasized
        v.wantsLayer = true
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        // Only touch changed properties; never modify frame, constraints, or layoutDirection here
        // to avoid re-entrant AppKit _postWindowNeedsUpdateConstraints crashes on RTL <-> LTR switch.
        if nsView.material != material { nsView.material = material }
        if nsView.blendingMode != blendingMode { nsView.blendingMode = blendingMode }
        if nsView.state != state { nsView.state = state }
        if nsView.isEmphasized != emphasized { nsView.isEmphasized = emphasized }
    }
}

/// Adaptive window background: native NSVisualEffectView when transparency is enabled;
/// smooth opaque fallback when Reduce Transparency or Increase Contrast is active.
struct GlassSurfaceBackground: View {
    enum Role { case sidebar, detail, onboarding }

    let role: Role
    @Environment(\.colorScheme) private var scheme
    @Environment(\.spaceQARender) private var qa
    @ObservedObject private var a11y = AccessibilityDisplayMonitor.shared

    private var useSolidFallback: Bool {
        a11y.reduceTransparency || a11y.increaseContrast
    }

    var body: some View {
        if useSolidFallback {
            switch role {
            case .sidebar: SpaceTheme.solidSidebar(scheme)
            case .detail, .onboarding: SpaceTheme.solidCanvas(scheme)
            }
        } else if qa {
            // Headless ImageRenderer cannot paint AppKit NSVisualEffectView, so render an equivalent translucent layer.
            switch role {
            case .sidebar:
                (scheme == .dark ? Color(red: 0.055, green: 0.082, blue: 0.160).opacity(0.68) : Color(red: 0.94, green: 0.96, blue: 0.99).opacity(0.68))
            case .detail, .onboarding:
                (scheme == .dark ? Color(red: 0.043, green: 0.067, blue: 0.130).opacity(0.56) : Color(red: 0.965, green: 0.975, blue: 0.995).opacity(0.58))
            }
        } else {
            ZStack {
                VisualEffectBackground(
                    material: role == .sidebar ? .sidebar : .hudWindow,
                    blendingMode: .behindWindow,
                    state: .active
                )
                // Lightweight tint so wallpaper blurs through richly while text stays razor-sharp
                switch role {
                case .sidebar:
                    (scheme == .dark
                     ? Color(red: 0.045, green: 0.070, blue: 0.140).opacity(0.16)
                     : Color.white.opacity(0.14))
                case .detail, .onboarding:
                    LinearGradient(
                        colors: scheme == .dark
                            ? [Color(red: 0.043, green: 0.070, blue: 0.145).opacity(0.18),
                               Color(red: 0.032, green: 0.052, blue: 0.112).opacity(0.24)]
                            : [Color(red: 0.960, green: 0.972, blue: 0.995).opacity(0.16),
                               Color(red: 0.925, green: 0.945, blue: 0.980).opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
        }
    }
}

/// Subtle ambient backdrop used exclusively in headless Demo QA renders so frosted layers are visible.
struct QAAmbientBackdrop: View {
    let scheme: ColorScheme

    var body: some View {
        ZStack {
            if scheme == .dark {
                LinearGradient(
                    colors: [
                        Color(red: 0.035, green: 0.058, blue: 0.145),
                        Color(red: 0.055, green: 0.095, blue: 0.215),
                        Color(red: 0.028, green: 0.068, blue: 0.165),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [SpaceTheme.primary.opacity(0.42), .clear],
                    center: .init(x: 0.18, y: 0.16),
                    startRadius: 20,
                    endRadius: 520
                )
                RadialGradient(
                    colors: [SpaceTheme.cyan.opacity(0.34), .clear],
                    center: .init(x: 0.85, y: 0.22),
                    startRadius: 20,
                    endRadius: 480
                )
                RadialGradient(
                    colors: [Color(red: 0.43, green: 0.25, blue: 0.92).opacity(0.28), .clear],
                    center: .init(x: 0.56, y: 0.88),
                    startRadius: 20,
                    endRadius: 500
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.84, green: 0.90, blue: 0.99),
                        Color(red: 0.91, green: 0.94, blue: 0.99),
                        Color(red: 0.82, green: 0.92, blue: 0.96),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [SpaceTheme.primary.opacity(0.22), .clear],
                    center: .init(x: 0.15, y: 0.18),
                    startRadius: 20,
                    endRadius: 500
                )
                RadialGradient(
                    colors: [SpaceTheme.cyan.opacity(0.24), .clear],
                    center: .init(x: 0.86, y: 0.78),
                    startRadius: 20,
                    endRadius: 480
                )
            }
        }
    }
}

/// Configures the hosting NSWindow: comfortable default size (~85% of visibleFrame, centered),
/// minimum size 1060x720, FrameAutosaveName, and translucent glass window flags.
struct WindowGlassConfigurator: NSViewRepresentable {
    var autosaveName: String = "SammlySpaceMainWindow"
    var minSize: NSSize = NSSize(width: 1060, height: 720)
    @ObservedObject private var a11y = AccessibilityDisplayMonitor.shared

    func makeNSView(context: Context) -> NSView {
        let view = ConfiguratorHostView()
        view.translatesAutoresizingMaskIntoConstraints = true
        view.autoresizingMask = [.width, .height]
        view.autosaveName = autosaveName
        view.targetMinSize = minSize
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let host = nsView as? ConfiguratorHostView,
              let window = host.window else { return }
        let solid = a11y.reduceTransparency || a11y.increaseContrast
        guard host.lastAppliedSolidFallback != solid else { return }
        host.lastAppliedSolidFallback = solid
        // Defer window mutation out of NSHostingView.layout() to avoid constraint cycles.
        DispatchQueue.main.async { [weak window] in
            guard let window = window else { return }
            Self.applyGlassFlags(to: window, solidFallback: solid)
        }
    }

    fileprivate static func applyGlassFlags(to window: NSWindow, solidFallback: Bool) {
        if window.titlebarAppearsTransparent != true {
            window.titlebarAppearsTransparent = true
        }
        // Hide redundant window title so "Sammly Space" never overlaps page headings in LTR or RTL.
        if window.titleVisibility != .hidden {
            window.titleVisibility = .hidden
        }
        if solidFallback {
            if !window.isOpaque { window.isOpaque = true }
            if window.backgroundColor != .windowBackgroundColor {
                window.backgroundColor = .windowBackgroundColor
            }
        } else {
            if window.isOpaque { window.isOpaque = false }
            if window.backgroundColor != .clear {
                window.backgroundColor = .clear
            }
        }
    }

    final class ConfiguratorHostView: NSView {
        var autosaveName: String = "SammlySpaceMainWindow"
        var targetMinSize: NSSize = NSSize(width: 1060, height: 720)
        var lastAppliedSolidFallback: Bool? = nil
        private weak var configuredWindow: NSWindow?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window = self.window, window !== configuredWindow else { return }
            configuredWindow = window

            let autosave = self.autosaveName
            let minSz = self.targetMinSize
            // Defer all frame/minSize/autosave changes outside AppKit's layout/display cycle.
            DispatchQueue.main.async { [weak window, weak self] in
                guard let window = window else { return }
                window.minSize = minSz
                window.contentMinSize = minSz

                let ws = NSWorkspace.shared
                let solid = ws.accessibilityDisplayShouldReduceTransparency || ws.accessibilityDisplayShouldIncreaseContrast
                self?.lastAppliedSolidFallback = solid
                WindowGlassConfigurator.applyGlassFlags(to: window, solidFallback: solid)

                let frameKey = "NSWindow Frame \(autosave)"
                let hasSavedFrame = UserDefaults.standard.string(forKey: frameKey) != nil
                if !hasSavedFrame {
                    if let screen = window.screen ?? NSScreen.main {
                        let vf = screen.visibleFrame
                        let targetW = min(max(minSz.width, min(1320, vf.width * 0.85)), max(minSz.width, vf.width - 24))
                        let targetH = min(max(minSz.height, min(860, vf.height * 0.85)), max(minSz.height, vf.height - 24))
                        let originX = vf.minX + (vf.width - targetW) / 2.0
                        let originY = vf.minY + (vf.height - targetH) / 2.0
                        window.setFrame(NSRect(x: originX, y: originY, width: targetW, height: targetH), display: true)
                    } else {
                        window.setContentSize(NSSize(width: 1320, height: 860))
                        window.center()
                    }
                }
                window.setFrameAutosaveName(autosave)
            }
        }
    }
}

// MARK: - Brand Design System, Official Circular Sammly Logo & Native Motion Helpers

enum SpaceTheme {
    static let primary = Color(red: 0.145, green: 0.388, blue: 0.922) // #2563EB
    static let cyan = Color(red: 0.024, green: 0.714, blue: 0.831)    // #06B6D4
    static let success = Color(red: 0.063, green: 0.725, blue: 0.506) // #10B981
    static let warning = Color(red: 0.961, green: 0.620, blue: 0.043) // #F59E0B
    static let critical = Color(red: 0.937, green: 0.267, blue: 0.267)// #EF4444

    static func solidCanvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.043, green: 0.067, blue: 0.125) : Color(red: 0.957, green: 0.965, blue: 0.980)
    }
    static func solidSidebar(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.059, green: 0.086, blue: 0.153) : Color(red: 0.925, green: 0.941, blue: 0.969)
    }
    static func solidCard(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.086, green: 0.122, blue: 0.204) : Color.white
    }

    static func canvas(_ scheme: ColorScheme) -> Color { solidCanvas(scheme) }
    static func sidebar(_ scheme: ColorScheme) -> Color { solidSidebar(scheme) }
    static func card(_ scheme: ColorScheme) -> Color { solidCard(scheme) }
    static func border(_ scheme: ColorScheme, highContrast: Bool = false) -> Color {
        if highContrast {
            return scheme == .dark ? Color.white.opacity(0.32) : Color.black.opacity(0.24)
        }
        return scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.09)
    }

    static func glassCardBorder(_ scheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            colors: scheme == .dark
                ? [Color.white.opacity(0.24), Color.white.opacity(0.07)]
                : [Color.white.opacity(0.88), Color.black.opacity(0.10)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func spring(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)
    }
    static func quickEase(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
    }
}

/// Loads the official circular Sammly brand logo bundled in Resources (cached once).
enum SammlyBrandAsset {
    static let circularLogo: NSImage? = {
        if let p = Bundle.main.path(forResource: "sammly-icon", ofType: "png"),
           let img = NSImage(contentsOfFile: p) {
            return img
        }
        return nil
    }()
}

/// Official circular Sammly logo framed by a subtle segmented storage capacity ring.
/// Outer APFS ring smoothly rotates with a soft cyan glow ONLY while scanning (respects Reduce Motion).
struct SammlySpaceLogoMark: View {
    var size: CGFloat = 28
    var showSquircle: Bool = true
    var isScanning: Bool = false
    var reduceMotion: Bool = false

    @State private var ringAngle: Double = 0
    @State private var glowPulse: Bool = false

    var body: some View {
        let activeSpin = isScanning && !reduceMotion
        ZStack {
            if showSquircle {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.059, green: 0.090, blue: 0.165), Color(red: 0.039, green: 0.102, blue: 0.184)], startPoint: .topLeading, endPoint: .bottomTrailing))
            } else {
                Circle()
                    .fill(Color(red: 0.059, green: 0.090, blue: 0.165))
            }

            // Rotating segmented APFS-inspired capacity ring
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: size * 0.068)
                    .padding(size * 0.12)
                Circle()
                    .trim(from: 0, to: 0.50)
                    .stroke(LinearGradient(colors: [SpaceTheme.primary, SpaceTheme.cyan], startPoint: .topLeading, endPoint: .bottomTrailing), style: StrokeStyle(lineWidth: size * 0.072, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(size * 0.12)
                Circle()
                    .trim(from: 0.57, to: 0.74)
                    .stroke(SpaceTheme.success, style: StrokeStyle(lineWidth: size * 0.072, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(size * 0.12)
                Circle()
                    .trim(from: 0.80, to: 0.91)
                    .stroke(SpaceTheme.warning, style: StrokeStyle(lineWidth: size * 0.072, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(size * 0.12)
            }
            .rotationEffect(.degrees(activeSpin ? ringAngle : 0))

            // Crisp white circular plate + official Sammly circular logo
            Circle()
                .fill(LinearGradient(colors: [.white, Color(red: 0.93, green: 0.95, blue: 0.97)], startPoint: .top, endPoint: .bottom))
                .padding(size * 0.21)

            if let img = SammlyBrandAsset.circularLogo {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(size * 0.26)
            } else {
                Text("S")
                    .font(.system(size: size * 0.34, weight: .bold, design: .rounded))
                    .foregroundStyle(SpaceTheme.primary)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: activeSpin ? SpaceTheme.cyan.opacity(glowPulse ? 0.55 : 0.18) : .clear, radius: activeSpin ? (glowPulse ? 10 : 4) : 0)
        .overlay(
            Group {
                if showSquircle {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .strokeBorder(SpaceTheme.cyan.opacity(activeSpin ? 0.65 : 0.28), lineWidth: 0.8)
                } else {
                    Circle().strokeBorder(SpaceTheme.cyan.opacity(activeSpin ? 0.65 : 0.28), lineWidth: 0.8)
                }
            }
        )
        .onChange(of: activeSpin) { _, spinning in
            if spinning {
                ringAngle = 0
                withAnimation(.linear(duration: 2.6).repeatForever(autoreverses: false)) {
                    ringAngle = 360
                }
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    glowPulse = true
                }
            } else {
                withAnimation(.easeOut(duration: 0.35)) {
                    ringAngle = 0
                    glowPulse = false
                }
            }
        }
        .onAppear {
            if activeSpin {
                withAnimation(.linear(duration: 2.6).repeatForever(autoreverses: false)) {
                    ringAngle = 360
                }
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    glowPulse = true
                }
            }
        }
        .accessibilityLabel("Sammly Space Logo")
    }
}

/// Refined subtle Sammly brand attribution footer for Sidebar, Onboarding, About & Menu Bar.
struct SammlyBrandFooter: View {
    let lang: AppLanguage
    var compact: Bool = false

    var body: some View {
        HStack(spacing: compact ? 6 : 8) {
            SammlySpaceLogoMark(size: compact ? 16 : 20, showSquircle: false)
            Text(ProductInfo.signature(lang))
                .font(compact ? .caption2.weight(.medium) : .caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Ensures Latin filesystem paths & Git branches keep left-to-right character order inside RTL Arabic layouts.
struct LTRPathText: View {
    let text: String
    var font: Font = .caption.monospaced()
    var color: Color = .secondary
    var lineLimit: Int = 1

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(lineLimit)
            .truncationMode(.middle)
            .environment(\.layoutDirection, .leftToRight)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Active-only animated SF Symbol compatible with macOS 14+ (uses `.rotate` on macOS 15+, `.pulse` on macOS 14).
struct ScanActivityIcon: View {
    let systemName: String
    let isActive: Bool
    let reduceMotion: Bool

    var body: some View {
        let animate = isActive && !reduceMotion
        if #available(macOS 15.0, *) {
            Image(systemName: systemName)
                .symbolEffect(.rotate, isActive: animate)
        } else {
            Image(systemName: systemName)
                .symbolEffect(.pulse, isActive: animate)
        }
    }
}

/// Tactile bouncing SF Symbol helper respecting Reduce Motion (macOS 14+).
struct BouncingSymbolIcon<V: Equatable>: View {
    let systemName: String
    let trigger: V
    let reduceMotion: Bool
    var isPulsing: Bool = false

    var body: some View {
        if reduceMotion {
            Image(systemName: systemName)
        } else {
            Image(systemName: systemName)
                .symbolEffect(.bounce, value: trigger)
                .symbolEffect(.pulse, isActive: isPulsing)
        }
    }
}

/// Rotating radar sweep + pulsing ring used in the Live Scanning HUD.
struct RadarSweepDiskIcon: View {
    let isScanning: Bool
    let justCompleted: Bool
    let reduceMotion: Bool

    @State private var sweepAngle: Double = 0
    @State private var pulseScale: CGFloat = 0.88

    var body: some View {
        let animate = isScanning && !reduceMotion
        ZStack {
            if justCompleted && !isScanning {
                Circle()
                    .fill(SpaceTheme.success.opacity(0.18))
                    .frame(width: 44, height: 44)
                if reduceMotion {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(SpaceTheme.success)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(SpaceTheme.success)
                        .symbolEffect(.bounce, value: justCompleted)
                }
            } else {
                // Soft expanding pulse ring
                Circle()
                    .stroke(SpaceTheme.cyan.opacity(animate ? 0.42 : 0.16), lineWidth: 1.5)
                    .frame(width: 44, height: 44)
                    .scaleEffect(animate ? pulseScale : 1.0)

                // Radar sweep arc
                Circle()
                    .trim(from: 0.0, to: 0.34)
                    .stroke(
                        AngularGradient(
                            colors: [.clear, SpaceTheme.primary, SpaceTheme.cyan],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 3.2, lineCap: .round)
                    )
                    .frame(width: 38, height: 38)
                    .rotationEffect(.degrees(animate ? sweepAngle : -90))

                // Center disk icon
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: [SpaceTheme.primary, SpaceTheme.cyan], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .symbolEffect(.pulse, isActive: animate)
            }
        }
        .frame(width: 48, height: 48)
        .onAppear { startAnimationsIfNeeded(animate) }
        .onChange(of: animate) { _, nv in startAnimationsIfNeeded(nv) }
    }

    private func startAnimationsIfNeeded(_ animate: Bool) {
        if animate {
            sweepAngle = 0
            pulseScale = 0.86
            withAnimation(.linear(duration: 1.05).repeatForever(autoreverses: false)) {
                sweepAngle = 360
            }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulseScale = 1.12
            }
        } else {
            sweepAngle = 0
            pulseScale = 1.0
        }
    }
}

/// Sleek sweeping progress bar (indeterminate glowing shimmer while scanning, solid green on finish).
struct LiveScanProgressBar: View {
    let isScanning: Bool
    let justCompleted: Bool
    let reduceMotion: Bool

    @State private var shimmerOffset: CGFloat = -0.35

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.18))
                if justCompleted && !isScanning {
                    Capsule()
                        .fill(LinearGradient(colors: [SpaceTheme.success, SpaceTheme.cyan], startPoint: .leading, endPoint: .trailing))
                        .frame(width: w)
                        .animation(SpaceTheme.spring(reduceMotion: reduceMotion), value: justCompleted)
                } else if reduceMotion {
                    Capsule()
                        .fill(LinearGradient(colors: [SpaceTheme.primary, SpaceTheme.cyan], startPoint: .leading, endPoint: .trailing))
                        .frame(width: w * 0.55)
                } else {
                    Capsule()
                        .fill(LinearGradient(colors: [SpaceTheme.primary.opacity(0.25), SpaceTheme.primary, SpaceTheme.cyan, SpaceTheme.primary.opacity(0.25)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(80, w * 0.36))
                        .offset(x: shimmerOffset * w)
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: 6)
        .onAppear { startShimmer() }
        .onChange(of: isScanning) { _, _ in startShimmer() }
    }

    private func startShimmer() {
        guard isScanning && !reduceMotion else {
            shimmerOffset = 0
            return
        }
        shimmerOffset = -0.38
        withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: false)) {
            shimmerOffset = 1.05
        }
    }
}

/// Live Scanning HUD shown immediately when Quick Scan or Analyze Folder runs.
struct LiveScanningHUD: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let priv = store.settings.privacyMode
        let reduceMotion = store.shouldReduceMotion
        let folderDisplay: String = {
            let raw = store.liveCurrentFolder
            if raw.isEmpty {
                return lang == .ar ? "حاوية APFS والجذور المختارة" : "APFS Container & selected folders"
            }
            return store.privacy.redactPath(raw, enabled: priv)
        }()

        SpaceCard(padding: 12) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 12) {
                    RadarSweepDiskIcon(
                        isScanning: store.isScanning,
                        justCompleted: store.scanJustCompleted,
                        reduceMotion: reduceMotion
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(store.scanJustCompleted && !store.isScanning
                                 ? (lang == .ar ? "اكتمل الفحص بنجاح" : "Scan Completed")
                                 : (store.scanStage.isEmpty ? (lang == .ar ? "جارٍ الفحص الحي..." : "Live Scan in Progress...") : store.scanStage))
                                .font(.callout.weight(.bold))
                                .foregroundStyle(store.scanJustCompleted && !store.isScanning ? SpaceTheme.success : .primary)
                            if store.isScanning {
                                StatusPill(text: lang == .ar ? "مباشر" : "Live", color: SpaceTheme.cyan, icon: "dot.radiowaves.left.and.right")
                            }
                        }
                        if !folderDisplay.isEmpty && store.isScanning {
                            LTRPathText(text: folderDisplay, font: .caption2.monospaced(), color: .secondary, lineLimit: 1)
                        } else if store.scanJustCompleted {
                            Text(lang == .ar ? "تم تحديث جميع المؤشرات والرسوم البيانية." : "All storage metrics and charts are up to date.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    // Fast live counters
                    HStack(spacing: 16) {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("\(store.liveScannedFiles.formatted())")
                                .font(.callout.weight(.bold).monospacedDigit())
                                .contentTransition(reduceMotion ? .identity : .numericText())
                            Text(lang == .ar ? "ملف" : "files")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(StorageUnits.format(store.liveScannedBytes, system: sys, decimals: 1))
                                .font(.callout.weight(.bold).monospacedDigit())
                                .foregroundStyle(SpaceTheme.cyan)
                                .contentTransition(reduceMotion ? .identity : .numericText())
                            Text(lang == .ar ? "تم فحصه" : "scanned")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }

                    if store.isScanning {
                        Button(lang == .ar ? "إلغاء" : "Cancel") {
                            store.cancelScans()
                        }
                        .buttonStyle(.bordered)
                    }
                }

                LiveScanProgressBar(
                    isScanning: store.isScanning,
                    justCompleted: store.scanJustCompleted,
                    reduceMotion: reduceMotion
                )
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    (store.scanJustCompleted && !store.isScanning ? SpaceTheme.success : SpaceTheme.cyan).opacity(0.45),
                    lineWidth: 1
                )
        )
    }
}

// MARK: - Core Layout Components

struct SpaceCard<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.spaceQARender) private var qa
    @ObservedObject private var a11y = AccessibilityDisplayMonitor.shared
    var padding: CGFloat = 15
    var fillHeight: Bool = false
    @ViewBuilder var content: () -> Content

    private var solidFallback: Bool {
        a11y.reduceTransparency || a11y.increaseContrast
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: fillHeight ? .infinity : nil, alignment: .topLeading)
            .background {
                if solidFallback {
                    shape
                        .fill(SpaceTheme.solidCard(scheme))
                        .shadow(color: Color.black.opacity(scheme == .dark ? 0.28 : 0.06), radius: 8, x: 0, y: 2)
                } else if qa {
                    shape
                        .fill(
                            scheme == .dark
                                ? Color(red: 0.082, green: 0.118, blue: 0.210).opacity(0.72)
                                : Color.white.opacity(0.74)
                        )
                        .shadow(color: Color.black.opacity(scheme == .dark ? 0.28 : 0.06), radius: 12, x: 0, y: 4)
                } else {
                    shape
                        .fill(.regularMaterial)
                        .overlay(
                            shape.fill(
                                scheme == .dark
                                    ? Color(red: 0.075, green: 0.110, blue: 0.195).opacity(0.38)
                                    : Color.white.opacity(0.46)
                            )
                        )
                        .shadow(color: Color.black.opacity(scheme == .dark ? 0.28 : 0.065), radius: 12, x: 0, y: 4)
                }
            }
            .overlay {
                if solidFallback {
                    shape.strokeBorder(SpaceTheme.border(scheme, highContrast: a11y.increaseContrast), lineWidth: 1)
                } else {
                    shape.strokeBorder(SpaceTheme.glassCardBorder(scheme), lineWidth: 1)
                }
            }
    }
}

struct StatusPill: View {
    let text: String
    let color: Color
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon).font(.caption2.weight(.semibold))
            }
            Text(text).font(.caption.weight(.semibold)).lineLimit(1)
        }
        .padding(.horizontal, 8.5)
        .padding(.vertical, 3.5)
        .foregroundStyle(color)
        .background(Capsule().fill(color.opacity(0.15)))
        .overlay(Capsule().strokeBorder(color.opacity(0.32), lineWidth: 0.7))
    }
}

struct SpaceMetricCard: View {
    let title: String
    let value: String
    let detail: String
    let symbol: String
    let tint: Color
    var reduceMotion: Bool = false
    var bounceTrigger: Int = 0
    var isLivePulse: Bool = false
    var onTap: (() -> Void)? = nil

    @State private var isHovered: Bool = false

    var body: some View {
        let interactive = onTap != nil
        let cardContent = SpaceCard(padding: 11, fillHeight: true) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Group {
                        if reduceMotion {
                            Image(systemName: symbol)
                        } else {
                            Image(systemName: symbol)
                                .symbolEffect(.bounce, value: bounceTrigger)
                                .symbolEffect(.bounce, value: isHovered)
                                .symbolEffect(.pulse, isActive: isLivePulse)
                        }
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tint.opacity(isHovered ? 0.26 : 0.16)))
                    Spacer()
                    if interactive {
                        Image(systemName: "chevron.forward")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(isHovered ? tint : Color.secondary.opacity(0.6))
                    }
                }
                Text(value)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(title).font(.callout.weight(.semibold)).lineLimit(1)
                Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(interactive && isHovered ? tint.opacity(0.55) : .clear, lineWidth: 1.2)
        )
        .scaleEffect(interactive && isHovered && !reduceMotion ? 1.012 : 1.0)
        .animation(SpaceTheme.quickEase(reduceMotion: reduceMotion), value: isHovered)

        Group {
            if let action = onTap {
                Button(action: action) { cardContent }
                    .buttonStyle(.plain)
            } else {
                cardContent
            }
        }
        .onHover { h in
            isHovered = h
            if interactive {
                if h { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
        }
    }
}

// MARK: - Segmented Storage Visualization

struct SegmentSlice: Identifiable {
    var id: String { label }
    let label: String
    let bytes: Int64
    let color: Color
    let category: StorageCategory?
}

struct SegmentedStorageBar: View {
    let slices: [SegmentSlice]
    let totalBytes: Int64
    let unitSystem: UnitSystem
    var reduceMotion: Bool = false
    var onTapCategory: ((StorageCategory) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(slices) { sl in
                        let w = totalBytes > 0 ? max(4, (geo.size.width - CGFloat(slices.count * 2)) * CGFloat(Double(sl.bytes) / Double(totalBytes))) : 4
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(sl.color)
                            .frame(width: w)
                            .animation(SpaceTheme.spring(reduceMotion: reduceMotion), value: sl.bytes)
                            .help("\(sl.label): \(StorageUnits.format(sl.bytes, system: unitSystem))")
                            .onTapGesture {
                                if let cat = sl.category { onTapCategory?(cat) }
                            }
                    }
                }
            }
            .frame(height: 16)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: min(4, max(1, slices.count))), alignment: .leading, spacing: 6) {
                ForEach(slices) { sl in
                    HStack(spacing: 6) {
                        Circle().fill(sl.color).frame(width: 8, height: 8)
                        Text(sl.label).font(.caption).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(StorageUnits.format(sl.bytes, system: unitSystem, decimals: 1))
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                            .contentTransition(reduceMotion ? .identity : .numericText())
                            .lineLimit(1)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if let cat = sl.category { onTapCategory?(cat) }
                    }
                }
            }
        }
    }
}

// MARK: - Animated Capacity Ring

struct SpaceCapacityRing: View {
    let usedFraction: Double
    let percentInt: Int
    let subtitle: String
    let tint: Color
    var size: CGFloat = 136
    var lineWidth: CGFloat = 14
    var reduceMotion: Bool = false
    var isScanning: Bool = false

    @State private var shown: Double = 0
    @State private var sweepAngle: Double = 0

    var body: some View {
        let animateSweep = isScanning && !reduceMotion
        ZStack {
            Circle().stroke(tint.opacity(0.14), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(min(1, max(0, shown))))
                .stroke(
                    AngularGradient(colors: [SpaceTheme.primary, SpaceTheme.cyan, tint], center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            if animateSweep {
                Circle()
                    .trim(from: 0, to: 0.22)
                    .stroke(
                        AngularGradient(colors: [.clear, SpaceTheme.cyan.opacity(0.95)], center: .center),
                        style: StrokeStyle(lineWidth: lineWidth * 0.65, lineCap: .round)
                    )
                    .frame(width: size - lineWidth * 1.9, height: size - lineWidth * 1.9)
                    .rotationEffect(.degrees(sweepAngle))
            }
            VStack(spacing: 1) {
                Text("\(percentInt)%")
                    .font(.system(size: size > 110 ? 28 : 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                Text(subtitle)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(percentInt)% \(subtitle)")
        .onAppear {
            if reduceMotion { shown = usedFraction }
            else { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { shown = usedFraction } }
            startSweepIfNeeded(animateSweep)
        }
        .onChange(of: usedFraction) { _, nv in
            if reduceMotion { shown = nv }
            else { withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) { shown = nv } }
        }
        .onChange(of: animateSweep) { _, nv in
            startSweepIfNeeded(nv)
        }
    }

    private func startSweepIfNeeded(_ active: Bool) {
        if active {
            sweepAngle = 0
            withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                sweepAngle = 360
            }
        } else {
            sweepAngle = 0
        }
    }
}

// MARK: - Interactive Treemap View (Pure SwiftUI with Selection Highlight)

struct TreemapView: View {
    let nodes: [ExplorerNode]
    let unitSystem: UnitSystem
    var selectedID: String? = nil
    let onSelect: (ExplorerNode) -> Void
    var onDrillIn: ((ExplorerNode) -> Void)? = nil

    var body: some View {
        let top = Array(nodes.filter { $0.allocatedBytes > 0 }.sorted { $0.allocatedBytes > $1.allocatedBytes }.prefix(12))
        let total = max(1, top.reduce(0) { $0 + $1.allocatedBytes })

        GeometryReader { geo in
            let cols = splitRects(items: top, total: Double(total), rect: CGRect(origin: .zero, size: geo.size))
            ZStack(alignment: .topLeading) {
                ForEach(cols, id: \.node.id) { item in
                    let isSel = item.node.id == selectedID
                    Button {
                        onSelect(item.node)
                    } label: {
                        ZStack(alignment: .bottomLeading) {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(item.node.category.color.opacity(isSel ? 1.0 : 0.82))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(isSel ? Color.white : Color.clear, lineWidth: isSel ? 2.5 : 0)
                                )
                            if item.rect.width > 74 && item.rect.height > 44 {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 4) {
                                        Text(item.node.name)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        if !item.node.children.isEmpty {
                                            Image(systemName: "chevron.forward.circle.fill")
                                                .font(.caption2)
                                                .foregroundStyle(.white.opacity(0.85))
                                        }
                                    }
                                    Text(StorageUnits.format(item.node.allocatedBytes, system: unitSystem, decimals: 1))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.92))
                                }
                                .padding(8)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .simultaneousGesture(TapGesture(count: 2).onEnded {
                        if !item.node.children.isEmpty { onDrillIn?(item.node) }
                    })
                    .frame(width: max(8, item.rect.width - 4), height: max(8, item.rect.height - 4))
                    .offset(x: item.rect.minX + 2, y: item.rect.minY + 2)
                    .help("\(item.node.name) — \(StorageUnits.format(item.node.allocatedBytes, system: unitSystem))")
                    .accessibilityLabel("\(item.node.name), \(StorageUnits.format(item.node.allocatedBytes, system: unitSystem))")
                }
            }
        }
    }

    private func splitRects(items: [ExplorerNode], total: Double, rect: CGRect) -> [(node: ExplorerNode, rect: CGRect)] {
        guard !items.isEmpty, rect.width > 2, rect.height > 2 else { return [] }
        if items.count == 1 { return [(items[0], rect)] }
        let mid = max(1, items.count / 2)
        let leftItems = Array(items.prefix(mid))
        let rightItems = Array(items.dropFirst(mid))
        let leftSum = Double(leftItems.reduce(0) { $0 + $1.allocatedBytes })
        let frac = CGFloat(leftSum / max(1, total))
        if rect.width >= rect.height {
            let w = rect.width * frac
            return splitRects(items: leftItems, total: leftSum, rect: CGRect(x: rect.minX, y: rect.minY, width: w, height: rect.height))
                + splitRects(items: rightItems, total: max(1, total - leftSum), rect: CGRect(x: rect.minX + w, y: rect.minY, width: rect.width - w, height: rect.height))
        } else {
            let h = rect.height * frac
            return splitRects(items: leftItems, total: leftSum, rect: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: h))
                + splitRects(items: rightItems, total: max(1, total - leftSum), rect: CGRect(x: rect.minX, y: rect.minY + h, width: rect.width, height: rect.height - h))
        }
    }
}

// MARK: - Interactive 2-Ring Sunburst (Honestly labeled when only 1 level exists!)

struct SunburstView: View {
    let nodes: [ExplorerNode]
    let unitSystem: UnitSystem
    let centerTitle: String
    var selectedID: String? = nil
    let lang: AppLanguage
    let onSelect: (ExplorerNode) -> Void

    var hasNestedChildren: Bool {
        nodes.contains { !$0.children.isEmpty }
    }

    var body: some View {
        let top = Array(nodes.filter { $0.allocatedBytes > 0 }.sorted { $0.allocatedBytes > $1.allocatedBytes }.prefix(12))
        let total = max(1.0, Double(top.reduce(0) { $0 + $1.allocatedBytes }))

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                StatusPill(
                    text: hasNestedChildren
                        ? (lang == .ar ? "مخطط شمسي من مستويين" : "2-Level Sunburst")
                        : (lang == .ar ? "مخطط حلقي (مستوى واحد)" : "Ring Breakdown (1 level)"),
                    color: hasNestedChildren ? SpaceTheme.cyan : .secondary,
                    icon: hasNestedChildren ? "circle.circle" : "circle"
                )
                Spacer()
            }
            HStack(spacing: 24) {
                ZStack {
                    ForEach(Array(angles(top, total: total).enumerated()), id: \.offset) { _, seg in
                        let isSel = seg.node.id == selectedID
                        Circle()
                            .trim(from: CGFloat(seg.start), to: CGFloat(max(seg.start + 0.008, seg.end - 0.006)))
                            .stroke(seg.node.category.color.opacity(isSel ? 1.0 : 0.86), style: StrokeStyle(lineWidth: isSel ? 34 : 28, lineCap: .butt))
                            .frame(width: 174, height: 174)
                            .rotationEffect(.degrees(-90))
                            .onTapGesture { onSelect(seg.node) }

                        // Outer nested ring for subdirectories (level 2!)
                        if !seg.node.children.isEmpty {
                            let validKids = Array(seg.node.children.filter { $0.allocatedBytes > 0 }.prefix(6))
                            let cTotal = max(1.0, Double(validKids.reduce(0) { $0 + $1.allocatedBytes }))
                            let span = max(0, seg.end - seg.start - 0.006)
                            ForEach(Array(angles(validKids, total: cTotal).enumerated()), id: \.offset) { _, ch in
                                let chSel = ch.node.id == selectedID
                                Circle()
                                    .trim(from: CGFloat(seg.start + ch.start * span), to: CGFloat(seg.start + max(ch.start + 0.01, ch.end - 0.007) * span))
                                    .stroke(seg.node.category.color.opacity(chSel ? 0.95 : 0.48), style: StrokeStyle(lineWidth: chSel ? 22 : 18, lineCap: .butt))
                                    .frame(width: 232, height: 232)
                                    .rotationEffect(.degrees(-90))
                                    .onTapGesture { onSelect(ch.node) }
                            }
                        }
                    }
                    VStack(spacing: 2) {
                        Text(centerTitle).font(.caption).foregroundStyle(.secondary)
                        Text(StorageUnits.format(Int64(total), system: unitSystem, decimals: 1))
                            .font(.title3.weight(.bold).monospacedDigit())
                    }
                }
                .frame(width: 266, height: 266)

                VStack(alignment: .leading, spacing: 7) {
                    ForEach(top.prefix(8)) { n in
                        let isSel = n.id == selectedID
                        Button { onSelect(n) } label: {
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 3).fill(n.category.color).frame(width: 10, height: 10)
                                Text(n.name).font(.callout.weight(isSel ? .bold : .medium)).lineLimit(1)
                                Spacer()
                                Text(StorageUnits.format(n.allocatedBytes, system: unitSystem, decimals: 1))
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 6).padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(isSel ? SpaceTheme.primary.opacity(0.14) : .clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: 240)
            }
        }
    }

    private func angles(_ list: [ExplorerNode], total: Double) -> [(node: ExplorerNode, start: Double, end: Double)] {
        var acc = 0.0
        return list.map { n in
            let frac = Double(n.allocatedBytes) / total
            let s = acc
            acc += frac
            return (n, s, acc)
        }
    }
}

// MARK: - Pure SwiftUI Segmented Control & Search Field (zero AppKit fallback artifacts)

struct SpaceSegmentedControl<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    var reduceMotion: Bool = false
    var animateSelection: Bool = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, opt in
                let active = selection == opt.0
                Button {
                    if animateSelection && !reduceMotion {
                        withAnimation(SpaceTheme.spring(reduceMotion: reduceMotion)) { selection = opt.0 }
                    } else {
                        selection = opt.0
                    }
                } label: {
                    Text(opt.1)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(active ? SpaceTheme.primary : .clear))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? [.isSelected] : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.06)))
    }
}

struct SpaceSearchBox: View {
    let placeholder: String
    @Binding var text: String
    @Environment(\.spaceQARender) private var qa
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.caption).foregroundStyle(.secondary)
            if qa {
                Text(text.isEmpty ? placeholder : text)
                    .font(.callout)
                    .foregroundStyle(text.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                TextField(placeholder, text: $text).textFieldStyle(.plain).font(.callout)
            }
            if !text.isEmpty && !qa {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.caption).foregroundStyle(.secondary)
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(SpaceTheme.border(scheme), lineWidth: 0.8))
    }
}

// MARK: - Adaptive Scroll (normal ScrollView at runtime, flat layout in headless QA)

private struct SpaceQARenderKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var spaceQARender: Bool {
        get { self[SpaceQARenderKey.self] }
        set { self[SpaceQARenderKey.self] = newValue }
    }
}

struct SpaceScroll<Content: View>: View {
    @Environment(\.spaceQARender) private var qa
    @ViewBuilder var content: () -> Content
    var body: some View {
        if qa { content().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top) }
        else { ScrollView { content() } }
    }
}
