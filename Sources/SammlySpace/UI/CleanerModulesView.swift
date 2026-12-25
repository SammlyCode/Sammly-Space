import AppKit
import SwiftUI

// MARK: - Live Cleaning Progress HUD (v5.0.0)

struct LiveCleaningHUD: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let lang = store.lang
        SpaceCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "trash.circle.fill")
                        .font(.title2)
                        .foregroundStyle(SpaceTheme.success)
                        .symbolEffect(.pulse, isActive: !store.shouldReduceMotion)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.cleanStage.isEmpty ? (lang == .ar ? "جارٍ التنظيف..." : "Cleaning...") : store.cleanStage)
                            .font(.callout.weight(.bold))
                            .lineLimit(1)
                        Text("\(Int((store.cleanProgress * 100).rounded()))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.secondary.opacity(0.18))
                        Capsule()
                            .fill(LinearGradient(colors: [SpaceTheme.success, SpaceTheme.cyan], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(12, geo.size.width * min(1, max(0, store.cleanProgress))))
                            .animation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion), value: store.cleanProgress)
                    }
                }
                .frame(height: 6)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(SpaceTheme.success.opacity(0.45), lineWidth: 1)
        )
    }
}

// MARK: - App Uninstaller & Leftover Cleaner View (v5.0.0)

struct AppUninstallerView: View {
    @EnvironmentObject var store: AppStore
    @State private var query: String = ""
    @State private var includeLeftovers: Bool = true

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let priv = store.settings.privacyMode
        let filtered = store.installedApps.filter {
            query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.bundleID.localizedCaseInsensitiveContains(query)
        }
        let totalLeftovers = store.installedApps.reduce(Int64(0)) { $0 + $1.leftoversSizeBytes }

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lang == .ar ? "إزالة التطبيقات وبقاياها" : "App Uninstaller").font(.title2.weight(.bold))
                        Text(lang == .ar
                             ? "يكتشف البقايا في Application Support وCaches وPreferences وContainers وينقلها بأمان لسلة المهملات."
                             : "Detects leftovers in Application Support, Caches, Preferences & Containers — moves safely to Trash.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        store.scanInstalledApps()
                    } label: {
                        HStack(spacing: 5) {
                            ScanActivityIcon(systemName: "arrow.clockwise", isActive: store.isScanningApps, reduceMotion: store.shouldReduceMotion)
                            Text(store.isScanningApps ? (lang == .ar ? "جارٍ الفحص..." : "Scanning...") : (lang == .ar ? "إعادة الفحص" : "Rescan Apps"))
                        }
                    }
                    .buttonStyle(.borderedProminent).tint(SpaceTheme.primary)
                    .disabled(store.isScanningApps)
                }

                if store.isCleaning {
                    LiveCleaningHUD()
                }

                HStack(spacing: 12) {
                    SpaceSearchBox(
                        placeholder: lang == .ar ? "ابحث عن تطبيق..." : "Search installed apps...",
                        text: $query
                    )
                    Button {
                        includeLeftovers.toggle()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: includeLeftovers ? "checkmark.square.fill" : "square")
                                .foregroundStyle(includeLeftovers ? SpaceTheme.primary : .secondary)
                            Text(lang == .ar ? "تضمين البقايا" : "Include Leftovers")
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.14)))
                    }
                    .buttonStyle(.plain)

                    StatusPill(
                        text: "\(store.installedApps.count) \(lang == .ar ? "تطبيق" : "apps") • \(StorageUnits.format(totalLeftovers, system: sys, decimals: 1)) \(lang == .ar ? "بقايا" : "leftovers")",
                        color: SpaceTheme.cyan,
                        icon: "trash"
                    )
                }

                if store.isScanningApps && store.installedApps.isEmpty {
                    SpaceCard(padding: 36) {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text(lang == .ar ? "جارٍ فحص التطبيقات وبقاياها..." : "Scanning installed apps & leftovers...")
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else if filtered.isEmpty {
                    SpaceCard(padding: 32) {
                        Text(lang == .ar ? "لا توجد تطبيقات مطابقة. اضغط «إعادة الفحص»." : "No matching apps found. Click Rescan Apps.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(filtered) { app in
                        SpaceCard(padding: 13) {
                            HStack(spacing: 14) {
                                AppIconBadge(bundlePath: app.bundlePath)
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        Text(priv ? store.privacy.redactProject(app.name, enabled: true) : app.name)
                                            .font(.headline)
                                        Text("v\(app.version)").font(.caption).foregroundStyle(.secondary)
                                        if app.isRunning {
                                            StatusPill(text: lang == .ar ? "قيد التشغيل" : "Running", color: SpaceTheme.success)
                                        }
                                        if !app.leftovers.isEmpty {
                                            StatusPill(
                                                text: "\(app.leftovers.count) \(lang == .ar ? "بقايا" : "leftovers")",
                                                color: SpaceTheme.warning,
                                                icon: "doc.on.doc"
                                            )
                                        }
                                    }
                                    LTRPathText(text: priv ? "com.example.hidden" : app.bundleID, font: .caption2.monospaced(), color: .secondary)
                                    HStack(spacing: 12) {
                                        Text("\(lang == .ar ? "التطبيق:" : "App:") \(StorageUnits.format(app.appSizeBytes, system: sys, decimals: 1))")
                                        if app.leftoversSizeBytes > 0 {
                                            Text("\(lang == .ar ? "البقايا:" : "Leftovers:") \(StorageUnits.format(app.leftoversSizeBytes, system: sys, decimals: 1))")
                                                .foregroundStyle(SpaceTheme.warning)
                                        }
                                    }
                                    .font(.caption.monospacedDigit())
                                }
                                Spacer()
                                Text(StorageUnits.format(includeLeftovers ? app.totalSizeBytes : app.appSizeBytes, system: sys, decimals: 1))
                                    .font(.title3.weight(.bold).monospacedDigit())
                                Button {
                                    store.revealInFinder(app.bundlePath)
                                } label: {
                                    Image(systemName: "arrow.up.forward.square").foregroundStyle(SpaceTheme.primary)
                                }
                                .buttonStyle(.plain)
                                .disabled(store.settings.demoMode)

                                Button {
                                    store.uninstallApp(app, includeLeftovers: includeLeftovers)
                                } label: {
                                    Label(lang == .ar ? "إزالة للـ Trash" : "Uninstall", systemImage: "trash")
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(app.isRunning ? .secondary : SpaceTheme.critical)
                                .disabled(store.settings.demoMode || app.isRunning || store.isCleaning)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 16)
        }
        .onAppear {
            if store.installedApps.isEmpty {
                store.scanInstalledApps()
            }
        }
    }
}

private struct AppIconBadge: View {
    let bundlePath: String
    var body: some View {
        let icon = FileManager.default.fileExists(atPath: bundlePath)
            ? NSWorkspace.shared.icon(forFile: bundlePath)
            : nil
        Group {
            if let img = icon {
                Image(nsImage: img).resizable().scaledToFit()
            } else {
                Image(systemName: "app.fill").font(.title2).foregroundStyle(SpaceTheme.primary)
            }
        }
        .frame(width: 38, height: 38)
    }
}

// MARK: - Startup & Background Items View (LaunchAgents, v5.0.0)

struct StartupItemsView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let lang = store.lang
        let priv = store.settings.privacyMode
        let userItems = store.startupItems.filter { $0.scope == "user" }
        let systemItems = store.startupItems.filter { $0.scope == "system" }

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lang == .ar ? "عناصر بدء التشغيل والخدمات الخلفية" : "Startup & Background Items").font(.title2.weight(.bold))
                        Text(lang == .ar
                             ? "تحكّم في LaunchAgents الخاصة بالمستخدم (تفعيل / تعطيل آمن وقابل للتراجع أو نقل للـ Trash)."
                             : "Inspect LaunchAgents — safely enable/disable user items or move them to Trash.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        store.scanStartupItems()
                    } label: {
                        HStack(spacing: 5) {
                            ScanActivityIcon(systemName: "arrow.clockwise", isActive: store.isScanningStartup, reduceMotion: store.shouldReduceMotion)
                            Text(lang == .ar ? "تحديث" : "Refresh")
                        }
                    }
                    .buttonStyle(.borderedProminent).tint(SpaceTheme.primary)
                    .disabled(store.isScanningStartup)
                }

                if store.isCleaning {
                    LiveCleaningHUD()
                }

                // User LaunchAgents (Editable)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "person.badge.key.fill").foregroundStyle(SpaceTheme.primary)
                        Text(lang == .ar ? "عناصر المستخدم (~/Library/LaunchAgents)" : "User LaunchAgents (~/Library/LaunchAgents)")
                            .font(.headline)
                        StatusPill(text: "\(userItems.count)", color: SpaceTheme.primary)
                        Spacer()
                    }
                    if userItems.isEmpty {
                        SpaceCard(padding: 16) {
                            Text(lang == .ar ? "لا توجد عناصر LaunchAgents للمستخدم." : "No user LaunchAgents found.")
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        ForEach(userItems) { item in
                            startupRow(item, lang: lang, priv: priv)
                        }
                    }
                }

                // System LaunchAgents (Read-only)
                if !systemItems.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "lock.shield.fill").foregroundStyle(.secondary)
                            Text(lang == .ar ? "عناصر النظام (/Library/LaunchAgents — قراءة فقط)" : "System LaunchAgents (/Library/LaunchAgents — Read-only)")
                                .font(.headline)
                            StatusPill(text: "\(systemItems.count)", color: .secondary)
                            Spacer()
                        }
                        ForEach(systemItems) { item in
                            startupRow(item, lang: lang, priv: priv)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 16)
        }
        .onAppear {
            if store.startupItems.isEmpty {
                store.scanStartupItems()
            }
        }
    }

    private func startupRow(_ item: StartupItemReport, lang: AppLanguage, priv: Bool) -> some View {
        SpaceCard(padding: 13) {
            HStack(spacing: 12) {
                Image(systemName: item.isEnabled ? "bolt.circle.fill" : "pause.circle.fill")
                    .font(.title2)
                    .foregroundStyle(item.isEnabled ? (item.isLoaded ? SpaceTheme.success : SpaceTheme.warning) : .secondary)
                    .symbolEffect(.pulse, isActive: item.isLoaded && !store.shouldReduceMotion)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(priv ? "com.hidden.agent" : item.label).font(.callout.weight(.bold))
                        StatusPill(
                            text: item.isEnabled
                                ? (item.isLoaded ? (lang == .ar ? "نشط" : "Loaded") : (lang == .ar ? "مفعّل" : "Enabled"))
                                : (lang == .ar ? "معطّل" : "Disabled"),
                            color: item.isEnabled ? (item.isLoaded ? SpaceTheme.success : SpaceTheme.warning) : .secondary
                        )
                        if item.runAtLoad {
                            StatusPill(text: "RunAtLoad", color: SpaceTheme.cyan)
                        }
                        if item.keepAlive {
                            StatusPill(text: "KeepAlive", color: SpaceTheme.primary)
                        }
                    }
                    LTRPathText(text: priv ? "Path hidden" : item.executable, font: .caption2.monospaced(), color: .secondary)
                }
                Spacer()
                Button {
                    store.revealInFinder(item.plistPath)
                } label: {
                    Image(systemName: "arrow.up.forward.square").foregroundStyle(SpaceTheme.primary)
                }
                .buttonStyle(.plain)
                .disabled(store.settings.demoMode)

                if item.scope == "user" {
                    Button(item.isEnabled ? (lang == .ar ? "تعطيل" : "Disable") : (lang == .ar ? "تفعيل" : "Enable")) {
                        store.toggleStartupItem(item)
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.settings.demoMode)

                    Button {
                        store.trashStartupItem(item)
                    } label: {
                        Image(systemName: "trash").foregroundStyle(SpaceTheme.critical)
                    }
                    .buttonStyle(.plain)
                    .disabled(store.settings.demoMode || store.isCleaning)
                }
            }
        }
    }
}
