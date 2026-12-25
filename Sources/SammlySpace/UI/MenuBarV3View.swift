import AppKit
import SwiftUI

struct MenuBarPopoverV3: View {
    @EnvironmentObject var store: AppStore
    let openDashboard: () -> Void
    @State private var quickTapCount: Int = 0
    @State private var analyzeTapCount: Int = 0

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let snap = store.currentSnapshot
        let health = store.currentHealth
        let freeBytes = store.activeFreeBytes
        let freeText = freeBytes.map { StorageUnits.format($0, system: sys, decimals: 1) } ?? "—"
        let usedFrac = store.settings.demoMode
            ? (snap?.accounting.usedFractionOfContainer ?? 0)
            : (store.menuBarUsedFraction ?? snap?.accounting.usedFractionOfContainer ?? 0)
        let pctInt = Int((usedFrac * 100.0).rounded())

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                SammlySpaceLogoMark(
                    size: 32,
                    isScanning: store.isScanning,
                    reduceMotion: store.shouldReduceMotion
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text(ProductInfo.displayName(lang)).font(.callout.weight(.bold))
                if store.settings.demoMode {
                    Button {
                        store.setDemoMode(false)
                    } label: {
                        StatusPill(text: lang == .ar ? "وضع تجريبي" : "Demo Data", color: SpaceTheme.cyan, icon: "eye")
                    }
                    .buttonStyle(.plain)
                    .help(lang == .ar ? "اضغط للتبديل إلى الوضع الحقيقي" : "Click to switch to Real Mode")
                } else {
                    Text(ProductInfo.tagline(lang))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                }
                Spacer()
                StatusPill(text: health.label(lang), color: health.color)
            }
            Divider()

            HStack(spacing: 16) {
                SpaceCapacityRing(
                    usedFraction: usedFrac,
                    percentInt: pctInt,
                    subtitle: lang == .ar ? "مستخدم" : "used",
                    tint: health.color,
                    size: 92, lineWidth: 10,
                    reduceMotion: store.shouldReduceMotion,
                    isScanning: store.isScanning
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text(lang == .ar ? "المتاح حاليًا" : "Available").font(.caption).foregroundStyle(.secondary)
                    Text(freeText)
                        .font(.title2.weight(.bold).monospacedDigit())
                        .contentTransition(store.shouldReduceMotion ? .identity : .numericText())
                    if let acc = snap?.accounting {
                        Text("\(lang == .ar ? "من" : "of") \(StorageUnits.format(acc.containerCeilingBytes, system: sys, decimals: 1))")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    if let checkAt = store.lastMenuBarCheckAt, !store.settings.demoMode {
                        Text("\(lang == .ar ? "آخر قراءة سعة:" : "Capacity checked:") \(checkAt.formatted(date: .omitted, time: .shortened))")
                            .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                    } else if let s = snap {
                        Text(s.timestamp.formatted(date: .omitted, time: .shortened))
                            .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }

            if store.settings.developerMode, let s = snap {
                let wtCount = s.projects.reduce(0) { $0 + $1.worktrees.count }
                HStack(spacing: 8) {
                    chip(lang == .ar ? "مشاريع" : "Projects", "\(s.projects.count)", SpaceTheme.primary)
                    chip(lang == .ar ? "بيئات عمل" : "Worktrees", "\(wtCount)", SpaceTheme.cyan)
                    chip(lang == .ar ? "خدمات تعمل" : "Running", "\(s.services.filter(\.running).count)", SpaceTheme.success)
                }
            }

            Divider()
            HStack(spacing: 8) {
                Button {
                    quickTapCount &+= 1
                    store.runScan(fullDepth: false)
                } label: {
                    HStack(spacing: 5) {
                        if store.shouldReduceMotion {
                            Image(systemName: "arrow.clockwise")
                        } else {
                            ScanActivityIcon(systemName: "arrow.clockwise", isActive: store.isScanning, reduceMotion: store.shouldReduceMotion)
                                .symbolEffect(.bounce, value: quickTapCount)
                        }
                        Text(store.isScanning ? (lang == .ar ? "جارٍ..." : "Scanning...") : (lang == .ar ? "فحص سريع" : "Quick Scan"))
                    }
                }
                .buttonStyle(.borderedProminent).tint(SpaceTheme.primary)
                .disabled(store.isScanning)

                Button {
                    analyzeTapCount &+= 1
                    NSApp.activate(ignoringOtherApps: true)
                    openDashboard()
                    store.analyzeSingleFolderOneShot()
                } label: {
                    HStack(spacing: 5) {
                        BouncingSymbolIcon(
                            systemName: "folder.badge.plus",
                            trigger: analyzeTapCount,
                            reduceMotion: store.shouldReduceMotion
                        )
                        Text(lang == .ar ? "تحليل مجلد" : "Analyze Folder")
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 9).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.14)))
                }
                .buttonStyle(.plain)

                Button { openDashboard() } label: {
                    Image(systemName: "macwindow")
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.14)))
                }
                .buttonStyle(.plain)
                .help(lang == .ar ? "فتح اللوحة" : "Open Dashboard")
            }

            HStack {
                Button {
                    store.selectedSection = .settings
                    openDashboard()
                } label: {
                    HStack(spacing: 4) { Image(systemName: "gearshape"); Text(lang == .ar ? "الإعدادات" : "Settings") }
                        .foregroundStyle(.secondary)
                }.buttonStyle(.plain)
                Spacer()
                Button { NSApp.terminate(nil) } label: {
                    HStack(spacing: 4) { Image(systemName: "power"); Text(lang == .ar ? "إنهاء" : "Quit") }
                        .foregroundStyle(.secondary)
                }.buttonStyle(.plain)
            }.font(.caption.weight(.medium))

            Divider()
            HStack {
                Spacer()
                SammlyBrandFooter(lang: lang, compact: true)
                Spacer()
            }
        }
        .padding(14)
        .frame(width: 360)
        .environment(\.layoutDirection, lang.layoutDirection)
        .environment(\.locale, lang.locale)
        .preferredColorScheme(store.settings.appearance.colorScheme)
    }

    private func chip(_ label: String, _ val: String, _ tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(val).font(.callout.weight(.bold).monospacedDigit()).foregroundStyle(tint)
            Text(label).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(tint.opacity(0.10)))
    }
}
