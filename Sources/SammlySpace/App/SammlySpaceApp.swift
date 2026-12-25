import AppKit
import SwiftUI

final class SpaceAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--render-demo-qa") { return }
        if let bid = Bundle.main.bundleIdentifier {
            let matches = NSRunningApplication.runningApplications(withBundleIdentifier: bid)
            if matches.count > 1 {
                for app in matches where app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
                    app.activate(options: [])
                }
                NSApp.terminate(nil)
            }
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct SpaceRootView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let isRTL = store.effectiveLanguage.layoutDirection == .rightToLeft
        ZStack {
            // Root native macOS frosted glass layers stay OUTSIDE `.id(store.effectiveLanguage)`
            // so NSVisualEffectView is never torn down or flipped mid-layout during RTL <-> LTR switch.
            if store.settings.onboardingCompleted {
                HStack(spacing: 0) {
                    if !isRTL {
                        GlassSurfaceBackground(role: .sidebar)
                            .frame(width: 230)
                        Rectangle().fill(Color.primary.opacity(0.08)).frame(width: 1)
                        GlassSurfaceBackground(role: .detail)
                    } else {
                        GlassSurfaceBackground(role: .detail)
                        Rectangle().fill(Color.primary.opacity(0.08)).frame(width: 1)
                        GlassSurfaceBackground(role: .sidebar)
                            .frame(width: 230)
                    }
                }
                .ignoresSafeArea()
            } else {
                GlassSurfaceBackground(role: .detail)
                    .ignoresSafeArea()
            }

            Group {
                if !store.settings.onboardingCompleted {
                    OnboardingView()
                        .frame(minWidth: 1060, minHeight: 720)
                } else {
                    SpaceMainSplitShell()
                }
            }
            .id(store.effectiveLanguage)
            .environment(\.layoutDirection, store.effectiveLanguage.layoutDirection)
            .environment(\.locale, store.effectiveLanguage.locale)
            .preferredColorScheme(store.settings.appearance.colorScheme)
        }
        .background(WindowGlassConfigurator())
    }
}

private struct SpaceMainSplitShell: View {
    @EnvironmentObject var store: AppStore
    @State private var hoveredSection: NavSection? = nil
    @State private var selectionBounce: Int = 0

    var body: some View {
        NavigationSplitView {
            List(visibleSections, selection: $store.selectedSection) { sec in
                sidebarRow(sec)
                    .tag(sec)
                    .padding(.vertical, 2)
            }
            .scrollContentBackground(.hidden)
            .navigationSplitViewColumnWidth(min: 224, ideal: 230, max: 236)
            .safeAreaInset(edge: .top) {
                HStack(spacing: 11) {
                    SammlySpaceLogoMark(
                        size: 42,
                        isScanning: store.isScanning,
                        reduceMotion: store.shouldReduceMotion
                    )
                    .shadow(color: SpaceTheme.cyan.opacity(0.28), radius: 8, x: 0, y: 2)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(ProductInfo.displayName(store.lang))
                            .font(.headline.weight(.bold))
                            .lineLimit(1)
                        Text("v\(ProductInfo.version)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 13).padding(.vertical, 12)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    if store.settings.demoMode {
                        Button {
                            store.setDemoMode(false)
                        } label: {
                            StatusPill(
                                text: store.lang == .ar ? "وضع تجريبي • اضغط للوضع الحقيقي" : "Demo Mode • Switch to Real",
                                color: SpaceTheme.cyan,
                                icon: "eye"
                            )
                        }
                        .buttonStyle(.plain)
                        .help(store.lang == .ar ? "اضغط للتبديل الفوري إلى الوضع الحقيقي" : "Click to switch immediately to Real Mode")
                    }
                    SammlyBrandFooter(lang: store.lang, compact: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14).padding(.vertical, 10)
            }
            .background(Color.clear)
            .onChange(of: store.selectedSection) { _, _ in
                selectionBounce &+= 1
            }
        } detail: {
            detailContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.clear)
        }
    }

    @ViewBuilder
    private func sidebarRow(_ sec: NavSection) -> some View {
        let isSelected = store.selectedSection == sec
        let isHovered = hoveredSection == sec
        let reduceMotion = store.shouldReduceMotion

        Label {
            Text(sec.title(store.lang))
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(isSelected ? Color.white : (isHovered ? Color.primary : Color.secondary))
        } icon: {
            Group {
                if reduceMotion {
                    Image(systemName: sec.symbol)
                } else {
                    Image(systemName: sec.symbol)
                        .symbolEffect(.bounce, value: isSelected ? selectionBounce : 0)
                        .symbolEffect(.bounce, value: isHovered)
                }
            }
            .foregroundStyle(isSelected ? Color.white : (isHovered ? Color.primary : Color.secondary))
        }
        .onHover { h in
            if h { hoveredSection = sec }
            else if hoveredSection == sec { hoveredSection = nil }
        }
        .listRowBackground(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? SpaceTheme.primary : (isHovered ? Color.secondary.opacity(0.14) : Color.clear))
                .padding(.horizontal, 4)
        )
    }

    private var visibleSections: [NavSection] {
        NavSection.allCases.filter { sec in
            if !store.settings.developerMode && (sec == .projects || sec == .development || sec == .services || sec == .aiTools) {
                return false
            }
            return true
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch store.selectedSection {
        case .overview: OverviewView()
        case .growth: SpaceGrowthView()
        case .explorer: StorageExplorerView()
        case .largeAndDuplicates: LargeFilesDuplicatesView()
        case .uninstaller: AppUninstallerView()
        case .startupItems: StartupItemsView()
        case .aiTools: AIToolsView()
        case .projects: ProjectsView()
        case .development: DevelopmentView()
        case .services: ServicesView()
        case .cleanupPlanner: CleanupPlannerView()
        case .history: HistoryView()
        case .settings: SettingsView()
        }
    }
}

@main
struct SammlySpaceApp: App {
    @NSApplicationDelegateAdaptor(SpaceAppDelegate.self) var appDelegate
    @StateObject private var store = AppStore()
    @Environment(\.openWindow) private var openWindow

    init() {
        if let idx = CommandLine.arguments.firstIndex(of: "--render-demo-qa"),
           idx + 1 < CommandLine.arguments.count {
            let outDir = CommandLine.arguments[idx + 1]
            Task { @MainActor in
                Self.renderAllDemoQA(to: outDir)
                exit(0)
            }
        }
    }

    var body: some Scene {
        Window("Sammly Space", id: "main-space") {
            SpaceRootView().environmentObject(store).frame(minWidth: 1060, minHeight: 720)
        }
        .defaultSize(width: 1320, height: 860)
        .windowResizability(.contentMinSize)

        MenuBarExtra(isInserted: Binding(get: { store.settings.menuBarMode != .hidden }, set: { if !$0 { store.settings.menuBarMode = .hidden } })) {
            MenuBarPopoverV3 {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "main-space")
            }.environmentObject(store)
        } label: {
            HStack(spacing: 4) {
                if let p = Bundle.main.path(forResource: "MenuBarTemplate", ofType: "png"),
                   let img = NSImage(contentsOfFile: p) {
                    let _ = { img.isTemplate = true; img.size = NSSize(width: 16, height: 16) }()
                    Image(nsImage: img)
                } else {
                    Image(systemName: store.isScanning ? "internaldrive.fill" : "internaldrive")
                        .symbolEffect(.pulse, isActive: store.isScanning && !store.shouldReduceMotion)
                }
                if !store.menuBarLabelText.isEmpty {
                    Text(store.menuBarLabelText).monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)
    }

    // Renders sanitized Demo-Mode Retina screenshots using synthetic AppStore (zero personal data!)
    @MainActor
    private static func renderAllDemoQA(to outDir: String) {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: outDir, withIntermediateDirectories: true)

        func makeStore(lang: AppLanguage, appearance: AppearanceMode, privacy: Bool = false, onboarded: Bool = true, settingsTab: SettingsTab = .general, goalGB: Double? = 120) -> AppStore {
            let st = AppStore(skipAutoLoad: true)
            st.settings.onboardingCompleted = onboarded
            st.setDemoMode(true)
            st.settings.developerMode = true
            st.settings.language = lang
            st.settings.appearance = appearance
            st.settings.privacyMode = privacy
            st.settings.reduceMotionOverride = true
            st.settings.unitSystem = .decimal
            st.settings.smartSpaceGoalGB = goalGB
            st.selectedSettingsTab = settingsTab
            return st
        }

        func capture<V: View>(_ view: V, file: String, width: CGFloat, height: CGFloat, scheme: ColorScheme, lang: AppLanguage, sidebar: NavSection? = nil, store: AppStore) {
            let shell: AnyView
            if let active = sidebar {
                shell = AnyView(
                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 9) {
                                SammlySpaceLogoMark(size: 30)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(ProductInfo.displayName(lang)).font(.callout.weight(.bold))
                                    Text("v\(ProductInfo.version)").font(.caption2).foregroundStyle(.secondary)
                                }
                            }.padding(.bottom, 8)
                            ForEach(NavSection.allCases) { sec in
                                HStack(spacing: 8) {
                                    Image(systemName: sec.symbol).frame(width: 18)
                                        .foregroundStyle(sec == active ? SpaceTheme.primary : .secondary)
                                    Text(sec.title(lang)).font(.callout.weight(sec == active ? .semibold : .regular))
                                        .foregroundStyle(sec == active ? .primary : .secondary).lineLimit(1)
                                    Spacer()
                                }
                                .padding(.horizontal, 9).padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 8).fill(sec == active ? SpaceTheme.primary.opacity(0.14) : .clear))
                            }
                            Spacer()
                            StatusPill(text: lang == .ar ? "وضع تجريبي" : "Demo Mode", color: SpaceTheme.cyan, icon: "eye")
                                .padding(.bottom, 4)
                            SammlyBrandFooter(lang: lang, compact: true)
                        }
                        .padding(12).frame(width: 230).frame(maxHeight: .infinity)
                        .background(GlassSurfaceBackground(role: .sidebar))
                        Rectangle().fill(SpaceTheme.border(scheme)).frame(width: 1)
                        view.frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(GlassSurfaceBackground(role: .detail))
                    }
                    .background(QAAmbientBackdrop(scheme: scheme))
                )
            } else {
                shell = AnyView(
                    view.background(GlassSurfaceBackground(role: .detail))
                        .background(QAAmbientBackdrop(scheme: scheme))
                )
            }
            let wrapped = shell
                .frame(width: width, height: height)
                .environment(\.spaceQARender, true)
                .environment(\.colorScheme, scheme)
                .environment(\.layoutDirection, lang.layoutDirection)
                .environment(\.locale, lang.locale)
            let r = ImageRenderer(content: wrapped)
            r.scale = 2.0
            if let cg = r.cgImage, let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: "\(outDir)/\(file).png"))
            }
        }

        let enL = makeStore(lang: .en, appearance: .light)
        let enD = makeStore(lang: .en, appearance: .dark)
        let arD = makeStore(lang: .ar, appearance: .dark)
        let privD = makeStore(lang: .en, appearance: .dark, privacy: true)
        let onb = makeStore(lang: .en, appearance: .dark, onboarded: false)
        let setAbout = makeStore(lang: .ar, appearance: .dark, settingsTab: .about)

        capture(OverviewView().environmentObject(enL), file: "01-overview-light", width: 1320, height: 860, scheme: .light, lang: .en, sidebar: .overview, store: enL)
        capture(OverviewView().environmentObject(enD), file: "02-overview-dark", width: 1320, height: 860, scheme: .dark, lang: .en, sidebar: .overview, store: enD)
        capture(OverviewView().environmentObject(arD), file: "03-overview-arabic", width: 1320, height: 860, scheme: .dark, lang: .ar, sidebar: .overview, store: arD)
        capture(MenuBarPopoverV3(openDashboard: {}).environmentObject(arD), file: "04-menubar-popover", width: 360, height: 396, scheme: .dark, lang: .ar, store: arD)
        capture(StorageExplorerView(mode: .treemap).environmentObject(enD), file: "05-storage-treemap", width: 1320, height: 780, scheme: .dark, lang: .en, sidebar: .explorer, store: enD)
        capture(StorageExplorerView(mode: .sunburst).environmentObject(enD), file: "06-storage-sunburst", width: 1320, height: 780, scheme: .dark, lang: .en, sidebar: .explorer, store: enD)
        capture(SpaceGrowthView().environmentObject(enD), file: "07-space-growth", width: 1320, height: 860, scheme: .dark, lang: .en, sidebar: .growth, store: enD)
        capture(AIToolsView().environmentObject(enD), file: "08-ai-tools", width: 1320, height: 780, scheme: .dark, lang: .en, sidebar: .aiTools, store: enD)
        capture(ProjectsView().environmentObject(enD), file: "09-projects", width: 1320, height: 860, scheme: .dark, lang: .en, sidebar: .projects, store: enD)
        capture(DevelopmentView().environmentObject(enD), file: "10-development", width: 1320, height: 720, scheme: .dark, lang: .en, sidebar: .development, store: enD)
        capture(ServicesView().environmentObject(enD), file: "11-services", width: 1320, height: 600, scheme: .dark, lang: .en, sidebar: .services, store: enD)
        capture(LargeFilesDuplicatesView().environmentObject(enD), file: "12-duplicates", width: 1320, height: 860, scheme: .dark, lang: .en, sidebar: .largeAndDuplicates, store: enD)
        capture(CleanupPlannerView().environmentObject(enD), file: "13-cleanup-planner", width: 1320, height: 860, scheme: .dark, lang: .en, sidebar: .cleanupPlanner, store: enD)
        capture(HistoryView().environmentObject(enD), file: "14-history", width: 1320, height: 680, scheme: .dark, lang: .en, sidebar: .history, store: enD)
        capture(SettingsView().environmentObject(enD), file: "15-settings-general", width: 1320, height: 780, scheme: .dark, lang: .en, sidebar: .settings, store: enD)
        capture(SettingsView().environmentObject(setAbout), file: "16-settings-about-arabic", width: 1320, height: 720, scheme: .dark, lang: .ar, sidebar: .settings, store: setAbout)
        capture(OverviewView().environmentObject(privD), file: "17-privacy-mode", width: 1320, height: 860, scheme: .dark, lang: .en, sidebar: .overview, store: privD)
        capture(OnboardingView(step: 1).environmentObject(onb), file: "18-first-launch", width: 1060, height: 720, scheme: .dark, lang: .en, store: onb)
        print("Rendered 18 Sammly Space v\(ProductInfo.version) Demo QA screenshots to \(outDir)")
    }
}
