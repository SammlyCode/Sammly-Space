import Charts
import SwiftUI

// MARK: - 01 Overview (3-second answer, APFS bar separated from Selected-Folder categories, Smart Space Goal)

struct OverviewView: View {
    @EnvironmentObject var store: AppStore
    @State private var quickScanTapCount: Int = 0
    @State private var analyzeTapCount: Int = 0

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let priv = store.settings.privacyMode
        let snap = store.currentSnapshot
        let health = store.currentHealth

        SpaceScroll {
            VStack(alignment: .leading, spacing: 11) {
                // Header
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(store.privacy.redactDevice(snap?.deviceDisplayName ?? (Host.current().localizedName ?? "Mac"), enabled: priv))
                                .font(.title2.weight(.bold))
                            if store.settings.demoMode || snap?.isDemo == true {
                                Button {
                                    store.setDemoMode(false)
                                } label: {
                                    StatusPill(
                                        text: lang == .ar ? "وضع تجريبي • تبديل للحقيقي" : "Demo Mode • Switch to Real",
                                        color: SpaceTheme.cyan,
                                        icon: "eye"
                                    )
                                }
                                .buttonStyle(.plain)
                                .help(lang == .ar ? "اضغط للتبديل الفوري إلى الوضع الحقيقي" : "Click to switch immediately to Real Mode")
                            }
                            if priv {
                                StatusPill(text: lang == .ar ? "وضع الخصوصية" : "Privacy Mode", color: SpaceTheme.primary, icon: "lock.shield")
                            }
                            if snap?.isOneShotFolderScan == true {
                                StatusPill(text: lang == .ar ? "تحليل مجلد واحد" : "Single Folder", color: SpaceTheme.cyan, icon: "folder")
                            }
                            if snap?.coveragePartial == true {
                                Button {
                                    if (snap?.permissionDeniedCount ?? 0) > 0 && !store.settings.demoMode {
                                        store.openFullDiskAccessSettings()
                                    } else {
                                        store.selectedSection = .settings
                                        store.selectedSettingsTab = .scanning
                                    }
                                } label: {
                                    StatusPill(text: lang == .ar ? "تغطية جزئية" : "Partial Coverage", color: SpaceTheme.warning, icon: "exclamationmark.triangle")
                                }
                                .buttonStyle(.plain)
                                .help(lang == .ar ? "اضغط لفتح صلاحيات Full Disk Access أو إعدادات الفحص" : "Click to open Full Disk Access or Scanning settings")
                                .onHover { h in if h { NSCursor.pointingHand.push() } else { NSCursor.pop() } }
                            }
                            if snap?.updateActive == true {
                                StatusPill(text: lang == .ar ? "تحديث macOS نشط" : "OS Update Active", color: SpaceTheme.warning, icon: "arrow.down.circle")
                            }
                        }
                        if let snap = snap {
                            Text("\(snap.accounting.selectedVolumeName) • \(snap.scanKind.label(lang)) • \(snap.timestamp.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption).foregroundStyle(.secondary)
                        } else if let live = store.liveVolumeAccounting, !store.settings.demoMode {
                            Text(lang == .ar
                                 ? "\(live.selectedVolumeName) • قراءة حية لسعة القرص • اضغط فحص سريع لتحليل المجلدات"
                                 : "\(live.selectedVolumeName) • Live disk capacity • Run Quick Scan to analyze folders")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text(lang == .ar ? "لا يوجد فحص بعد" : "No scan yet")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()

                    if store.isScanning {
                        Button(lang == .ar ? "إلغاء" : "Cancel") {
                            store.cancelScans()
                        }
                        .buttonStyle(.bordered)
                    }

                    Button {
                        quickScanTapCount &+= 1
                        store.runScan(fullDepth: false)
                    } label: {
                        HStack(spacing: 6) {
                            if store.shouldReduceMotion {
                                Image(systemName: "arrow.clockwise")
                            } else {
                                ScanActivityIcon(systemName: "arrow.clockwise", isActive: store.isScanning, reduceMotion: store.shouldReduceMotion)
                                    .symbolEffect(.bounce, value: quickScanTapCount)
                            }
                            Text(store.isScanning ? (lang == .ar ? "جارٍ الفحص..." : "Scanning...") : (lang == .ar ? "فحص سريع" : "Quick Scan"))
                        }
                    }
                    .buttonStyle(.borderedProminent).tint(SpaceTheme.primary).disabled(store.isScanning)

                    Button {
                        store.triggerSmartOneClickClean()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                                .symbolEffect(.pulse, isActive: store.guaranteedSafeCleanupBytes > 0 && !store.shouldReduceMotion)
                            Text(lang == .ar ? "تنظيف ذكي" : "Smart Clean")
                        }
                        .font(.callout.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(SpaceTheme.success)
                    .disabled(store.isScanning || store.isCleaning)

                    Button {
                        analyzeTapCount &+= 1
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
                        .font(.callout.weight(.medium))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isScanning)
                }

                // Live Cleaning HUD
                if store.isCleaning {
                    LiveCleaningHUD()
                        .transition(store.shouldReduceMotion ? .identity : .move(edge: .top).combined(with: .opacity))
                }

                // Live Scanning HUD (radar sweep, live file/byte counters, current folder, progress bar & Cancel)
                if store.isScanning || store.scanJustCompleted {
                    LiveScanningHUD()
                        .transition(store.shouldReduceMotion ? .identity : .move(edge: .top).combined(with: .opacity))
                }

                // Helpful Full Disk Access banner when macOS restricts some folders
                if let s = snap, !store.settings.demoMode, s.permissionDeniedCount > 0, !store.dismissedFDABanner {
                    SpaceCard(padding: 11) {
                        HStack(spacing: 12) {
                            Image(systemName: "lock.shield.fill")
                                .font(.title3)
                                .foregroundStyle(SpaceTheme.warning)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(lang == .ar
                                     ? "قيّد نظام macOS قراءة \(s.permissionDeniedCount) مجلد بسبب الصلاحيات"
                                     : "macOS restricted access to \(s.permissionDeniedCount) folder(s)")
                                    .font(.callout.weight(.semibold))
                                Text(lang == .ar
                                     ? "فعّل Full Disk Access لـ Sammly Space للحصول على قراءة أدق وأشمل للملفات."
                                     : "Enable Full Disk Access for Sammly Space to get more complete folder & large-file coverage.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                store.openFullDiskAccessSettings()
                            } label: {
                                Label(lang == .ar ? "فتح Full Disk Access" : "Open Full Disk Access", systemImage: "gearshape")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(SpaceTheme.warning)
                            Button { store.dismissedFDABanner = true } label: {
                                Image(systemName: "xmark").font(.caption).foregroundStyle(.secondary)
                            }.buttonStyle(.plain)
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(SpaceTheme.warning.opacity(0.45), lineWidth: 1)
                    )
                }

                // Actionable Demo Mode scan prompt banner (never traps the user in a passive message!)
                if store.settings.demoMode, let prompt = store.demoModeScanPrompt {
                    SpaceCard(padding: 12) {
                        HStack(spacing: 12) {
                            Image(systemName: "eye.circle.fill")
                                .font(.title3)
                                .foregroundStyle(SpaceTheme.cyan)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(lang == .ar ? "أنت الآن في الوضع التجريبي (Demo Mode)" : "You are currently in Demo Mode")
                                    .font(.callout.weight(.semibold))
                                Text(prompt == .analyzeFolder
                                     ? (lang == .ar ? "لتحليل مجلد حقيقي من جهازك، بدّل إلى الوضع الحقيقي." : "Switch to Real Mode to analyze a real folder on your Mac.")
                                     : (lang == .ar ? "لا يتم فحص القرص الحقيقي في الوضع التجريبي. بدّل الآن لتشغيل الفحص الفعلي." : "Real disk scans are paused in Demo Mode. Switch now to scan your real Mac."))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                if prompt == .analyzeFolder {
                                    store.switchToRealModeAndAnalyzeFolder()
                                } else {
                                    store.switchToRealModeAndScan(fullDepth: prompt == .fullScan)
                                }
                            } label: {
                                Label(
                                    prompt == .analyzeFolder
                                        ? (lang == .ar ? "التبديل للوضع الحقيقي وتحليل مجلد" : "Switch to Real Mode & Analyze")
                                        : (lang == .ar ? "التبديل للوضع الحقيقي والفحص الآن" : "Switch to Real Mode & Scan"),
                                    systemImage: "arrow.triangle.2.circlepath"
                                )
                                .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(SpaceTheme.primary)

                            Button { store.demoModeScanPrompt = nil } label: {
                                Image(systemName: "xmark").font(.caption).foregroundStyle(.secondary)
                            }.buttonStyle(.plain)
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(SpaceTheme.cyan.opacity(0.45), lineWidth: 1)
                    )
                }

                // Inline banners
                if let err = store.errorBanner {
                    SpaceCard(padding: 10) {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(SpaceTheme.critical)
                            Text(err).font(.callout)
                            Spacer()
                            Button { store.errorBanner = nil } label: { Image(systemName: "xmark").font(.caption) }.buttonStyle(.plain)
                        }
                    }
                }
                if let toast = store.statusToast, !store.scanJustCompleted {
                    SpaceCard(padding: 10) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(SpaceTheme.success)
                            Text(toast).font(.callout)
                            Spacer()
                            Button { store.statusToast = nil } label: { Image(systemName: "xmark").font(.caption) }.buttonStyle(.plain)
                        }
                    }
                }

                if let snap = snap {
                    let acc = snap.accounting
                    let diff = DiffEngine.compare(current: snap, history: store.activeSnapshots, period: .previous)

                    // Hero Card: APFS Container Accounting ONLY (100% mathematically reconciled!)
                    SpaceCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 11) {
                            HStack(spacing: 20) {
                                SpaceCapacityRing(
                                    usedFraction: acc.usedFractionOfContainer,
                                    percentInt: acc.selectedUsedPercentOfContainer,
                                    subtitle: lang == .ar ? "مستخدم" : "used",
                                    tint: health.color,
                                    size: 106, lineWidth: 11,
                                    reduceMotion: store.shouldReduceMotion,
                                    isScanning: store.isScanning
                                )
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 8) {
                                        Text(StorageUnits.format(acc.freeUnallocatedBytes, system: sys, decimals: 1))
                                            .font(.system(size: 31, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                            .contentTransition(store.shouldReduceMotion ? .identity : .numericText())
                                        StatusPill(text: health.label(lang), color: health.color)
                                        if diff.comparable {
                                            StatusPill(
                                                text: "\(diff.netFreeDeltaBytes >= 0 ? "+" : "")\(StorageUnits.format(diff.netFreeDeltaBytes, system: sys, decimals: 1))",
                                                color: diff.netFreeDeltaBytes >= 0 ? SpaceTheme.success : SpaceTheme.warning
                                            )
                                        }
                                    }
                                    Text(lang == .ar ? "متاح فعليًا من أصل \(StorageUnits.format(acc.containerCeilingBytes, system: sys, decimals: 1)) (حاوية APFS)" : "Free of \(StorageUnits.format(acc.containerCeilingBytes, system: sys, decimals: 1)) APFS container")
                                        .font(.callout).foregroundStyle(.secondary)
                                    HStack(spacing: 14) {
                                        Text("\(lang == .ar ? "بيانات القرص:" : "Data:") \(StorageUnits.format(acc.selectedVolumeUsedBytes, system: sys, decimals: 1))")
                                        Text("\(lang == .ar ? "أحجام النظام:" : "System volumes:") \(StorageUnits.format(acc.otherVolumesTotalBytes, system: sys, decimals: 1))")
                                        if acc.containerOverheadBytes > 0 {
                                            Text("\(lang == .ar ? "محجوز APFS:" : "Overhead:") \(StorageUnits.format(acc.containerOverheadBytes, system: sys, decimals: 1))")
                                        }
                                    }
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)

                                    // Optional Smart Space Goal progress meter
                                    if let goalVal = store.settings.smartSpaceGoalGB {
                                        let goalBytes = StorageUnits.majorToBytes(goalVal, system: sys)
                                        let remaining = max(0, goalBytes - acc.freeUnallocatedBytes)
                                        let frac = goalBytes > 0 ? min(1.0, Double(acc.freeUnallocatedBytes) / Double(goalBytes)) : 1.0
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack {
                                                Text(lang == .ar
                                                     ? "هدف المساحة: \(Int(goalVal)) \(StorageUnits.majorLabel(sys))"
                                                     : "Space Goal: \(Int(goalVal)) \(StorageUnits.majorLabel(sys))")
                                                    .font(.caption.weight(.semibold))
                                                Spacer()
                                                Text(remaining == 0
                                                     ? (lang == .ar ? "تم تحقيق الهدف" : "Goal reached")
                                                     : (lang == .ar ? "متبقي \(StorageUnits.format(remaining, system: sys, decimals: 1))" : "\(StorageUnits.format(remaining, system: sys, decimals: 1)) to go"))
                                                    .font(.caption.monospacedDigit().weight(.semibold))
                                                    .foregroundStyle(remaining == 0 ? SpaceTheme.success : SpaceTheme.primary)
                                            }
                                            GeometryReader { geo in
                                                ZStack(alignment: .leading) {
                                                    Capsule().fill(Color.secondary.opacity(0.18))
                                                    Capsule()
                                                        .fill(remaining == 0 ? SpaceTheme.success : SpaceTheme.primary)
                                                        .frame(width: max(6, geo.size.width * frac))
                                                        .animation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion), value: frac)
                                                }
                                            }
                                            .frame(height: 5)
                                        }
                                        .padding(.top, 2)
                                    }
                                }
                                Spacer()
                            }
                            Divider()
                            // APFS Container Slices ONLY (Data + System Volumes + Overhead + Free == Ceiling!)
                            let apfsSlices = buildAPFSSlices(acc: acc, lang: lang)
                            SegmentedStorageBar(slices: apfsSlices, totalBytes: acc.containerCeilingBytes, unitSystem: sys, reduceMotion: store.shouldReduceMotion)
                        }
                    }

                    // Separate Selected-Folders Category Distribution (clickable -> opens Storage Explorer!)
                    let catSlices = buildSelectedFolderSlices(snap: snap, lang: lang)
                    if !catSlices.isEmpty {
                        let catTotal = catSlices.reduce(Int64(0)) { $0 + $1.bytes }
                        Button {
                            store.selectedSection = .explorer
                        } label: {
                            SpaceCard(padding: 12) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(lang == .ar ? "توزيع المجلدات المختارة (مستقل عن سعة الحاوية)" : "Selected Folders Distribution (Separate from APFS Container)")
                                            .font(.callout.weight(.bold))
                                        Spacer()
                                        Text(StorageUnits.format(catTotal, system: sys, decimals: 1))
                                            .font(.caption.monospacedDigit().weight(.bold)).foregroundStyle(.secondary)
                                        Image(systemName: "chevron.forward")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(SpaceTheme.primary)
                                    }
                                    SegmentedStorageBar(slices: catSlices, totalBytes: catTotal, unitSystem: sys, reduceMotion: store.shouldReduceMotion) { _ in
                                        store.selectedSection = .explorer
                                    }
                                    Text(lang == .ar
                                         ? "اضغط لفتح مستكشف التخزين • الكتل المشتركة (APFS CoW) قد تمنع استرداد كامل الحجم عند الحذف."
                                         : "Click to open Storage Explorer • APFS shared blocks (CoW) may reduce byte-for-byte savings.")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .onHover { h in if h { NSCursor.pointingHand.push() } else { NSCursor.pop() } }
                    }

                    // Guaranteed Safe to Clean Summary Card (with direct 1-click Clean Selected action!)
                    let safeItems = store.guaranteedSafeCleanupItems
                    let safeTotal = store.guaranteedSafeCleanupBytes
                    if safeTotal > 0 {
                        SpaceCard(padding: 11) {
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.shield.fill")
                                    .font(.title3)
                                    .foregroundStyle(SpaceTheme.success)
                                    .symbolEffect(.pulse, isActive: !store.shouldReduceMotion)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(lang == .ar ? "مساحة مضمونة للتنظيف الآن" : "Guaranteed Safe to Clean")
                                        .font(.callout.weight(.bold))
                                    Text(lang == .ar
                                         ? "\(safeItems.count) كاش مؤكد قابل لإعادة التوليد (Gradle/npm/uv/DerivedData — الأدوات خاملة)"
                                         : "\(safeItems.count) verified regenerable cache(s) ready to clean (related tools are idle)")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(StorageUnits.format(safeTotal, system: sys, decimals: 1))
                                    .font(.title3.weight(.bold).monospacedDigit())
                                    .foregroundStyle(SpaceTheme.success)
                                    .contentTransition(store.shouldReduceMotion ? .identity : .numericText())
                                Button {
                                    store.selectedSection = .cleanupPlanner
                                } label: {
                                    Text(lang == .ar ? "مراجعة" : "Review")
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.bordered)
                                Button {
                                    store.syncDefaultCleanupSelection()
                                    store.moveSelectedCleanupItemsToTrash()
                                } label: {
                                    Label(lang == .ar ? "تنظيف الآن" : "Clean Now", systemImage: "trash")
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(SpaceTheme.success)
                                .disabled(store.settings.demoMode || store.isCleaning)
                            }
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(SpaceTheme.success.opacity(0.42), lineWidth: 1)
                        )
                    }

                    // Persona-aware KPI row (ALL 4 cards interactively link to their sections!)
                    let kpis = buildPersonaKPIs(snap: snap, sys: sys, lang: lang)
                    let hasRunningSvc = snap.services.contains(where: \.running)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 11), count: kpis.count), spacing: 11) {
                        ForEach(kpis, id: \.0) { k in
                            SpaceMetricCard(
                                title: k.0,
                                value: k.1,
                                detail: k.2,
                                symbol: k.3,
                                tint: k.4,
                                reduceMotion: store.shouldReduceMotion,
                                bounceTrigger: store.scanCompletionToken,
                                isLivePulse: (k.3 == "server.rack" && hasRunningSvc) || (k.3 == "sparkles" && !snap.aiTools.isEmpty),
                                onTap: { store.selectedSection = k.5 }
                            )
                        }
                    }

                    // Bottom split: Compact Trend + Quick Actions
                    HStack(alignment: .top, spacing: 12) {
                        SpaceCard(padding: 13, fillHeight: true) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(lang == .ar ? "اتجاه المساحة الفارغة" : "Free Space Trend").font(.headline)
                                    Spacer()
                                    Button { store.selectedSection = .growth } label: {
                                        Text(lang == .ar ? "المساحة راحت فين؟" : "Where did it go?").font(.caption.weight(.semibold)).foregroundStyle(SpaceTheme.primary)
                                    }.buttonStyle(.plain)
                                }
                                if store.activeSnapshots.count >= 2 {
                                    Chart(store.activeSnapshots.suffix(8)) { pt in
                                        let val = StorageUnits.majorValue(pt.accounting.freeUnallocatedBytes, system: sys)
                                        AreaMark(x: .value("Date", pt.timestamp, unit: .day), y: .value("Free", val))
                                            .foregroundStyle(LinearGradient(colors: [SpaceTheme.primary.opacity(0.28), SpaceTheme.cyan.opacity(0.03)], startPoint: .top, endPoint: .bottom))
                                        LineMark(x: .value("Date", pt.timestamp, unit: .day), y: .value("Free", val))
                                            .foregroundStyle(SpaceTheme.primary)
                                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                                        PointMark(x: .value("Date", pt.timestamp, unit: .day), y: .value("Free", val))
                                            .foregroundStyle(SpaceTheme.cyan)
                                            .symbolSize(42)
                                    }
                                    .chartYAxisLabel(StorageUnits.majorLabel(sys))
                                    .frame(height: 124)
                                } else {
                                    Text(lang == .ar ? "أجرِ فحصًا ثانيًا لعرض اتجاه التغير." : "Run a second scan to plot free-space trend.")
                                        .font(.callout).foregroundStyle(.secondary).frame(height: 124, alignment: .center)
                                }
                            }
                        }

                        SpaceCard(padding: 13, fillHeight: true) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(lang == .ar ? "إجراءات سريعة" : "Quick Actions").font(.headline)
                                quickAction(lang == .ar ? "مقارنة الفحوصات" : "Compare Scans", icon: "chart.line.uptrend.xyaxis") { store.selectedSection = .growth }
                                quickAction(lang == .ar ? "استكشاف المجلدات" : "Explore Folders", icon: "square.grid.3x3") { store.selectedSection = .explorer }
                                quickAction(lang == .ar ? "فحص شامل الآن" : "Run Full Scan", icon: "magnifyingglass.circle") { store.runScan(fullDepth: true) }
                                quickAction(lang == .ar ? "خطة التنظيف الآمنة" : "Plan My Cleanup", icon: "checklist") { store.selectedSection = .cleanupPlanner }
                            }
                        }
                        .frame(width: 268)
                    }
                } else if let liveAcc = store.liveVolumeAccounting, !store.settings.demoMode {
                    liveDiskOverviewState(acc: liveAcc, sys: sys, lang: lang, health: health)
                } else {
                    emptyOverviewState(lang)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 14)
            .animation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion), value: store.isScanning)
            .animation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion), value: store.scanJustCompleted)
        }
    }

    private func buildAPFSSlices(acc: APFSAccounting, lang: AppLanguage) -> [SegmentSlice] {
        var slices: [SegmentSlice] = [
            SegmentSlice(label: lang == .ar ? "بيانات القرص" : "Data Volume", bytes: acc.selectedVolumeUsedBytes, color: SpaceTheme.primary, category: nil),
        ]
        if acc.otherVolumesTotalBytes > 0 {
            slices.append(SegmentSlice(label: lang == .ar ? "أحجام النظام" : "System Volumes", bytes: acc.otherVolumesTotalBytes, color: Color.secondary.opacity(0.65), category: nil))
        }
        if acc.containerOverheadBytes > 0 {
            slices.append(SegmentSlice(label: lang == .ar ? "محجوز APFS" : "APFS Overhead", bytes: acc.containerOverheadBytes, color: SpaceTheme.warning, category: nil))
        }
        slices.append(SegmentSlice(label: StorageCategory.freeSpace.title(lang), bytes: acc.freeUnallocatedBytes, color: SpaceTheme.success, category: .freeSpace))
        return slices
    }

    private func buildSelectedFolderSlices(snap: SpaceSnapshot, lang: AppLanguage) -> [SegmentSlice] {
        var slices: [SegmentSlice] = []
        for cat in StorageCategory.allCases where cat != .freeSpace {
            let b = snap.categoryBytes[cat.rawValue] ?? 0
            if b > 0 { slices.append(SegmentSlice(label: cat.title(lang), bytes: b, color: cat.color, category: cat)) }
        }
        return slices
    }

    private func buildPersonaKPIs(snap: SpaceSnapshot, sys: UnitSystem, lang: AppLanguage) -> [(String, String, String, String, Color, NavSection)] {
        let largeSum = snap.largeFiles.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let aiSum = snap.aiTools.reduce(Int64(0)) { $0 + $1.totalBytes }
        if store.settings.persona.showsDeveloperSections {
            let wtSum = snap.projects.reduce(0) { $0 + $1.worktrees.count }
            let runningSvc = snap.services.filter(\.running).count
            return [
                (lang == .ar ? "المشاريع" : "Projects", "\(snap.projects.count)", lang == .ar ? "\(wtSum) بيئة عمل جانبية" : "\(wtSum) worktrees", "folder.fill", SpaceTheme.primary, .projects),
                (lang == .ar ? "أدوات AI" : "AI Tools", StorageUnits.format(aiSum, system: sys, decimals: 1), "\(snap.aiTools.count) \(lang == .ar ? "مكتشفة" : "detected")", "sparkles", Color(red: 0.925, green: 0.282, blue: 0.600), .aiTools),
                (lang == .ar ? "الملفات الكبيرة" : "Large Files", "\(snap.largeFiles.count)", StorageUnits.format(largeSum, system: sys, decimals: 1), "doc.fill", SpaceTheme.warning, .largeAndDuplicates),
                (lang == .ar ? "الخدمات المحلية" : "Services", "\(runningSvc)/\(snap.services.count)", lang == .ar ? "تعمل الآن" : "running", "server.rack", SpaceTheme.success, .services),
            ]
        } else {
            return [
                (lang == .ar ? "الوسائط" : "Media", StorageUnits.format(snap.categoryBytes[StorageCategory.media.rawValue] ?? 0, system: sys, decimals: 1), lang == .ar ? "صور وفيديو" : "Photos & Video", "film", Color(red: 0.545, green: 0.361, blue: 0.965), .explorer),
                (lang == .ar ? "التطبيقات" : "Applications", StorageUnits.format(snap.categoryBytes[StorageCategory.applications.rawValue] ?? 0, system: sys, decimals: 1), lang == .ar ? "المجلدات المقاسة" : "Measured apps", "app.fill", SpaceTheme.primary, .explorer),
                (lang == .ar ? "الملفات الكبيرة" : "Large Files", "\(snap.largeFiles.count)", StorageUnits.format(largeSum, system: sys, decimals: 1), "doc.fill", SpaceTheme.warning, .largeAndDuplicates),
                (lang == .ar ? "عناصر المراجعة" : "Review Plan", "\(snap.cleanupCandidates.count)", lang == .ar ? "قراءة فقط" : "Read-only", "checklist", SpaceTheme.success, .cleanupPlanner),
            ]
        }
    }

    private func quickAction(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundStyle(SpaceTheme.primary).frame(width: 18)
                Text(title).font(.callout.weight(.medium))
                Spacer()
                Image(systemName: "chevron.forward").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.11)))
        }
        .buttonStyle(.plain)
    }

    private func liveDiskOverviewState(acc: APFSAccounting, sys: UnitSystem, lang: AppLanguage, health: HealthLevel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SpaceCard(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 22) {
                        SpaceCapacityRing(
                            usedFraction: acc.usedFractionOfContainer,
                            percentInt: acc.selectedUsedPercentOfContainer,
                            subtitle: lang == .ar ? "مستخدم" : "used",
                            tint: health.color,
                            size: 112, lineWidth: 12,
                            reduceMotion: store.shouldReduceMotion,
                            isScanning: store.isScanning
                        )
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(StorageUnits.format(acc.freeUnallocatedBytes, system: sys, decimals: 1))
                                    .font(.system(size: 32, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                StatusPill(text: health.label(lang), color: health.color)
                                StatusPill(text: lang == .ar ? "قراءة حية" : "Live Reading", color: SpaceTheme.success, icon: "internaldrive")
                            }
                            Text(lang == .ar ? "متاح فعليًا من أصل \(StorageUnits.format(acc.containerCeilingBytes, system: sys, decimals: 1)) (حاوية APFS)" : "Free of \(StorageUnits.format(acc.containerCeilingBytes, system: sys, decimals: 1)) APFS container")
                                .font(.callout).foregroundStyle(.secondary)
                            HStack(spacing: 14) {
                                Text("\(lang == .ar ? "بيانات القرص:" : "Data:") \(StorageUnits.format(acc.selectedVolumeUsedBytes, system: sys, decimals: 1))")
                                Text("\(lang == .ar ? "أحجام النظام:" : "System volumes:") \(StorageUnits.format(acc.otherVolumesTotalBytes, system: sys, decimals: 1))")
                                if acc.containerOverheadBytes > 0 {
                                    Text("\(lang == .ar ? "محجوز APFS:" : "Overhead:") \(StorageUnits.format(acc.containerOverheadBytes, system: sys, decimals: 1))")
                                }
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    Divider()
                    SegmentedStorageBar(slices: buildAPFSSlices(acc: acc, lang: lang), totalBytes: acc.containerCeilingBytes, unitSystem: sys, reduceMotion: store.shouldReduceMotion)
                }
            }

            SpaceCard(padding: 20) {
                HStack(spacing: 16) {
                    Image(systemName: "magnifyingglass.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(SpaceTheme.primary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lang == .ar ? "جاهز لتحليل مجلدات جهازك الحقيقية" : "Ready to Analyze Your Real Folders")
                            .font(.headline)
                        Text(lang == .ar ? "اضغط «فحص سريع» لإنشاء أول لقطة محفوظة، أو «تحليل مجلد» لفحص أي مجلد منفرد فورًا." : "Click Quick Scan to create your first saved snapshot, or Analyze Folder to inspect any folder right away.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(lang == .ar ? "فحص سريع" : "Quick Scan") {
                        store.runScan(fullDepth: false)
                    }
                    .buttonStyle(.borderedProminent).tint(SpaceTheme.primary)
                    .disabled(store.isScanning)
                    Button(lang == .ar ? "تحليل مجلد" : "Analyze Folder") {
                        store.analyzeSingleFolderOneShot()
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.isScanning)
                }
            }
        }
    }

    private func emptyOverviewState(_ lang: AppLanguage) -> some View {
        SpaceCard(padding: 40) {
            VStack(spacing: 14) {
                SammlySpaceLogoMark(size: 62)
                Text(lang == .ar ? "جارٍ قراءة سعة القرص الحقيقية..." : "Reading Real Disk Capacity...").font(.title3.weight(.bold))
                Text(lang == .ar ? "شغّل الفحص الأول أو حلّل مجلدًا محددًا، أو فعّل الوضع التجريبي اختياريًا للاستكشاف." : "Run your first scan, analyze a folder, or optionally preview Demo Mode.")
                    .font(.callout).foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    Button(lang == .ar ? "فحص الآن" : "Scan Now") { store.runScan(fullDepth: false) }
                        .buttonStyle(.borderedProminent).tint(SpaceTheme.primary)
                    Button(lang == .ar ? "تحليل مجلد" : "Analyze Folder") {
                        store.analyzeSingleFolderOneShot()
                    }.buttonStyle(.bordered)
                    Button(lang == .ar ? "تفعيل الوضع التجريبي" : "Try Demo Mode") {
                        store.setDemoMode(true)
                    }.buttonStyle(.plain).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - 02 Where Did My Space Go? (Strict Compatible Comparison + Largest Changes + Undoable Ignore)

struct SpaceGrowthView: View {
    @EnvironmentObject var store: AppStore
    @State private var period: ComparisonPeriod = .last30d

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let priv = store.settings.privacyMode
        let snap = store.currentSnapshot
        let diff = snap.map { DiffEngine.compare(current: $0, history: store.activeSnapshots, period: period) }
        let fc = ForecastEngine.forecast(history: store.activeSnapshots, warningThresholdBytes: StorageUnits.majorToBytes(store.settings.thresholds.warningGB, system: sys))
        let lastFull = store.lastFullSnapshot

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lang == .ar ? "المساحة راحت فين؟" : "Where Did My Space Go?").font(.title2.weight(.bold))
                        if let lf = lastFull {
                            Text(lang == .ar ? "آخر فحص شامل: \(lf.timestamp.formatted(date: .abbreviated, time: .shortened))" : "Last full scan: \(lf.timestamp.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    SpaceSegmentedControl(
                        options: ComparisonPeriod.allCases.map { ($0, $0.title(lang)) },
                        selection: $period,
                        reduceMotion: store.shouldReduceMotion
                    )
                }

                // Timeline Chart
                SpaceCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(lang == .ar ? "التغير عبر الزمن" : "Storage Change Over Time").font(.headline)
                            Spacer()
                            if let d = diff, d.comparable {
                                if let el = d.elapsedSeconds {
                                    StatusPill(text: DiffEngine.formatElapsed(el, lang: lang), color: SpaceTheme.primary, icon: "clock")
                                }
                                StatusPill(text: "\(lang == .ar ? "الثقة:" : "Confidence:") \(d.confidence)", color: SpaceTheme.cyan)
                            }
                        }
                        if let d = diff, d.comparable, let bDate = d.baselineDate {
                            Text(lang == .ar
                                 ? "مقارنة متوافقة: \(bDate.formatted(date: .abbreviated, time: .shortened)) ← \(d.currentDate.formatted(date: .abbreviated, time: .shortened))"
                                 : "Compatible comparison: \(bDate.formatted(date: .abbreviated, time: .shortened)) → \(d.currentDate.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption).foregroundStyle(.secondary)
                        } else if let r = diff?.reason {
                            Text(r).font(.caption).foregroundStyle(SpaceTheme.warning)
                        }
                        if store.activeSnapshots.count >= 2 {
                            Chart(store.activeSnapshots) { pt in
                                let val = StorageUnits.majorValue(pt.accounting.selectedVolumeUsedBytes, system: sys)
                                LineMark(x: .value("Date", pt.timestamp, unit: .day), y: .value("Used", val))
                                    .foregroundStyle(SpaceTheme.primary).lineStyle(StrokeStyle(lineWidth: 2.5))
                                PointMark(x: .value("Date", pt.timestamp, unit: .day), y: .value("Used", val))
                                    .foregroundStyle(SpaceTheme.cyan).symbolSize(55)
                            }
                            .chartYAxisLabel(StorageUnits.majorLabel(sys))
                            .frame(height: 175)
                        } else {
                            Text(lang == .ar ? "تحتاج فحصين على الأقل بنفس النطاق والنوع والعمق للمقارنة." : "Run at least 2 scans with matching volume, roots, kind, and depth to compare.").font(.callout).foregroundStyle(.secondary)
                        }
                    }
                }

                // Forecast Card
                SpaceCard(padding: 14) {
                    HStack(spacing: 16) {
                        Image(systemName: "waveform.path.ecg").font(.title2).foregroundStyle(SpaceTheme.primary)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(lang == .ar ? "التوقعات المحلية (بدون AI أو سحابة)" : "Local Storage Forecast").font(.headline)
                            if fc.hasEnoughHistory, let daily = fc.avgDailyGrowthBytes {
                                Text(lang == .ar
                                     ? "متوسط النمو اليومي: \(StorageUnits.format(daily, system: sys)) • الأسبوعي: \(StorageUnits.format(fc.avgWeeklyGrowthBytes ?? 0, system: sys))"
                                     : "Median daily change: \(StorageUnits.format(daily, system: sys)) • Weekly: \(StorageUnits.format(fc.avgWeeklyGrowthBytes ?? 0, system: sys))")
                                    .font(.callout.monospacedDigit())
                                if let days = fc.estimatedDaysToWarning {
                                    Text(lang == .ar ? "الوصول لحد التحذير خلال ~\(days) يومًا (ثقة: \(fc.confidence))" : "Estimated days to warning threshold: ~\(days)d (confidence: \(fc.confidence))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            } else {
                                Text(lang == .ar ? fc.explanationAR : fc.explanationEN).font(.callout).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                }

                if let d = diff, d.comparable {
                    // Largest Changes with Finder reveal + Reason + Undoable Ignore!
                    let ignoredSet = Set(store.settings.ignoredGrowthPaths.map(ScanPolicy.normalizePath))
                    let visibleChanges = d.largestChanges.filter { !ignoredSet.contains(ScanPolicy.normalizePath($0.path)) }
                    let hiddenCount = d.largestChanges.count - visibleChanges.count
                    SpaceCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(lang == .ar ? "أكبر التغييرات" : "Largest Changes").font(.headline)
                                Spacer()
                                if hiddenCount > 0 {
                                    Button(lang == .ar ? "استعادة المتجاهلة (\(hiddenCount))" : "Restore Ignored (\(hiddenCount))") {
                                        store.settings.ignoredGrowthPaths.removeAll()
                                    }
                                    .font(.caption.weight(.semibold))
                                    .buttonStyle(.plain)
                                    .foregroundStyle(SpaceTheme.primary)
                                }
                            }
                            if visibleChanges.isEmpty {
                                Text(lang == .ar ? "لا توجد تغييرات ظاهرة في هذه الفترة." : "No visible changes in this window.").font(.callout).foregroundStyle(.secondary)
                            }
                            ForEach(visibleChanges.prefix(8)) { ch in
                                HStack(spacing: 10) {
                                    StatusPill(text: ch.kind.capitalized, color: changeColor(ch.kind))
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(store.privacy.redactPath(ch.name, enabled: priv)).font(.callout.weight(.semibold))
                                        Text(ch.reason).font(.caption2).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text("\(ch.deltaBytes >= 0 ? "+" : "")\(StorageUnits.format(ch.deltaBytes, system: sys, decimals: 1))")
                                        .font(.callout.weight(.bold).monospacedDigit())
                                        .foregroundStyle(ch.deltaBytes > 0 ? SpaceTheme.warning : SpaceTheme.success)
                                    Button {
                                        store.toggleIgnoreGrowthPath(ch.path)
                                    } label: {
                                        Image(systemName: "eye.slash").foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .help(lang == .ar ? "تجاهل (قابل للتراجع)" : "Ignore (undoable)")
                                    Button { store.revealInFinder(ch.path) } label: {
                                        Image(systemName: "arrow.up.forward.square").foregroundStyle(SpaceTheme.primary)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(store.settings.demoMode)
                                }
                                .padding(.vertical, 4)
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private func changeColor(_ kind: String) -> Color {
        switch kind {
        case "grew": return SpaceTheme.warning
        case "new": return SpaceTheme.cyan
        case "shrunk", "missing": return SpaceTheme.success
        default: return .secondary
        }
    }
}

// MARK: - 03 Storage Explorer (Treemap + 2-Level Sunburst + Sortable List + Detail Panel!)

enum ExplorerMode: String, CaseIterable { case treemap, sunburst, list }

struct StorageExplorerView: View {
    @EnvironmentObject var store: AppStore
    @State var mode: ExplorerMode = .treemap

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let priv = store.settings.privacyMode
        let query = store.explorerSearchQuery
        let sortOrder = store.explorerSortOrder

        let rawNodes = (store.explorerStack.last?.children ?? store.currentSnapshot?.explorerRoots ?? [])
            .filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
        let currentNodes = sortNodes(rawNodes, by: sortOrder)
        let selectedNode = findSelectedNode(id: store.selectedExplorerNodeID, in: currentNodes) ?? currentNodes.first

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(lang == .ar ? "مستكشف التخزين" : "Storage Explorer").font(.title2.weight(.bold))
                    Spacer()
                    SpaceSegmentedControl(
                        options: [
                            (ExplorerMode.treemap, "Treemap"),
                            (ExplorerMode.sunburst, "Sunburst"),
                            (ExplorerMode.list, lang == .ar ? "قائمة" : "List"),
                        ],
                        selection: $mode,
                        reduceMotion: store.shouldReduceMotion
                    )
                }

                // Breadcrumbs + Back + Sort + Search
                HStack(spacing: 8) {
                    if !store.explorerStack.isEmpty {
                        Button {
                            withAnimation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion)) {
                                store.explorerStack.removeLast()
                                store.selectedExplorerNodeID = nil
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.backward")
                                Text(lang == .ar ? "رجوع" : "Back")
                            }
                        }.buttonStyle(.bordered)
                    }
                    Text(store.explorerStack.isEmpty ? (lang == .ar ? "الجذر" : "Root") : store.explorerStack.map { store.privacy.redactPath($0.name, enabled: priv) }.joined(separator: " / "))
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                    Spacer()
                    SpaceSegmentedControl(
                        options: ExplorerSortOrder.allCases.map { ($0, $0.label(lang)) },
                        selection: Binding(
                            get: { store.explorerSortOrder },
                            set: { store.explorerSortOrder = $0 }
                        ),
                        reduceMotion: store.shouldReduceMotion
                    )
                    SpaceSearchBox(
                        placeholder: lang == .ar ? "بحث..." : "Search...",
                        text: Binding(
                            get: { store.explorerSearchQuery },
                            set: { store.explorerSearchQuery = $0 }
                        )
                    ).frame(width: 170)
                }

                // Main chart/list + live Detail Panel
                HStack(alignment: .top, spacing: 14) {
                    SpaceCard {
                        if currentNodes.isEmpty {
                            Text(lang == .ar ? "لا توجد مجلدات مقاسة هنا بعد." : "No scanned folders here yet.").font(.callout).foregroundStyle(.secondary)
                        } else if mode == .treemap {
                            TreemapView(
                                nodes: currentNodes.map { redactedNode($0, priv: priv) },
                                unitSystem: sys,
                                selectedID: selectedNode?.id,
                                onSelect: { n in
                                    withAnimation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion)) {
                                        store.selectedExplorerNodeID = n.id
                                    }
                                },
                                onDrillIn: { n in
                                    if let real = currentNodes.first(where: { $0.id == n.id }), !real.children.isEmpty {
                                        withAnimation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion)) {
                                            store.explorerStack.append(real)
                                            store.selectedExplorerNodeID = nil
                                        }
                                    }
                                }
                            )
                            .frame(height: 340)
                        } else if mode == .sunburst {
                            SunburstView(
                                nodes: currentNodes.map { redactedNode($0, priv: priv) },
                                unitSystem: sys,
                                centerTitle: lang == .ar ? "الإجمالي" : "Total",
                                selectedID: selectedNode?.id,
                                lang: lang
                            ) { n in
                                withAnimation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion)) {
                                    store.selectedExplorerNodeID = n.id
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(currentNodes) { n in
                                    let isSel = n.id == selectedNode?.id
                                    HStack(spacing: 12) {
                                        Image(systemName: n.isDirectory ? "folder.fill" : "doc.fill").foregroundStyle(n.category.color)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(store.privacy.redactPath(n.name, enabled: priv)).font(.callout.weight(isSel ? .bold : .semibold))
                                            Text(n.permissionRestricted ? (lang == .ar ? "صلاحية محدودة" : "Permission Restricted") : "\(n.fileCount) files • \(n.category.title(lang))")
                                                .font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        if let g = n.growthBytes, g > 0 {
                                            StatusPill(text: "+\(StorageUnits.format(g, system: sys, decimals: 1))", color: SpaceTheme.warning)
                                        }
                                        Text(StorageUnits.format(n.allocatedBytes, system: sys, decimals: 1)).font(.callout.weight(.bold).monospacedDigit())
                                        if !n.children.isEmpty {
                                            Button {
                                                withAnimation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion)) {
                                                    store.explorerStack.append(n)
                                                    store.selectedExplorerNodeID = nil
                                                }
                                            } label: { Image(systemName: "chevron.forward") }.buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.vertical, 8).padding(.horizontal, 6)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(isSel ? SpaceTheme.primary.opacity(0.12) : .clear))
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion)) {
                                            store.selectedExplorerNodeID = n.id
                                        }
                                    }
                                    Divider()
                                }
                            }
                        }
                    }

                    // Details side panel
                    if let sel = selectedNode {
                        SpaceCard(padding: 15) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    Image(systemName: sel.isDirectory ? "folder.fill" : "doc.fill")
                                        .font(.title3).foregroundStyle(sel.category.color)
                                    Text(store.privacy.redactPath(sel.name, enabled: priv))
                                        .font(.headline).lineLimit(2)
                                }
                                StatusPill(text: sel.category.title(lang), color: sel.category.color)
                                if sel.coveragePartial {
                                    StatusPill(text: lang == .ar ? "قياس جزئي" : "Partial Estimate", color: SpaceTheme.warning)
                                }
                                Divider()
                                detailRow(lang == .ar ? "الحجم المخصص" : "Allocated", StorageUnits.format(sel.allocatedBytes, system: sys, decimals: 2))
                                detailRow(lang == .ar ? "الحجم المنطقي" : "Logical", StorageUnits.format(sel.logicalBytes, system: sys, decimals: 2))
                                detailRow(lang == .ar ? "عدد الملفات" : "Files", "\(sel.fileCount)")
                                if let g = sel.growthBytes {
                                    detailRow(lang == .ar ? "النمو" : "Growth", "+\(StorageUnits.format(g, system: sys, decimals: 1))")
                                }
                                Divider()
                                LTRPathText(text: store.privacy.redactPath(sel.path, enabled: priv), font: .caption2.monospaced(), color: .secondary, lineLimit: 2)
                                VStack(spacing: 6) {
                                    if !sel.children.isEmpty {
                                        Button {
                                            withAnimation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion)) {
                                                store.explorerStack.append(sel)
                                                store.selectedExplorerNodeID = nil
                                            }
                                        } label: {
                                            Label(lang == .ar ? "فتح التفاصيل" : "Drill Into Folder", systemImage: "arrow.right.circle.fill")
                                                .frame(maxWidth: .infinity)
                                        }
                                        .buttonStyle(.borderedProminent).tint(SpaceTheme.primary)
                                    }
                                    HStack(spacing: 8) {
                                        Button { store.revealInFinder(sel.path) } label: {
                                            Label("Finder", systemImage: "arrow.up.forward.square")
                                        }
                                        .buttonStyle(.bordered)
                                        .disabled(store.settings.demoMode)
                                        Button { store.copyText(sel.path) } label: {
                                            Label(lang == .ar ? "نسخ" : "Copy", systemImage: "doc.on.doc")
                                        }
                                        .buttonStyle(.bordered)
                                    }
                                    Button {
                                        store.trashSingleItem(path: sel.path, displayName: sel.name, estimatedBytes: sel.allocatedBytes) {
                                            store.selectedExplorerNodeID = nil
                                        }
                                    } label: {
                                        Label(lang == .ar ? "نقل لسلة المهملات" : "Move to Trash", systemImage: "trash")
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(SpaceTheme.critical)
                                    .disabled(store.settings.demoMode || store.isCleaning)
                                }
                            }
                        }
                        .frame(width: 256)
                        .transition(store.shouldReduceMotion ? .identity : .opacity.combined(with: .move(edge: .trailing)))
                    }
                }
            }
            .padding(20)
        }
    }

    private func detailRow(_ label: String, _ val: String) -> some View {
        HStack {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Text(val).font(.caption.monospacedDigit().weight(.semibold))
        }
    }

    private func sortNodes(_ list: [ExplorerNode], by order: ExplorerSortOrder) -> [ExplorerNode] {
        switch order {
        case .size: return list.sorted { $0.allocatedBytes > $1.allocatedBytes }
        case .name: return list.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .growth: return list.sorted { ($0.growthBytes ?? 0) > ($1.growthBytes ?? 0) }
        }
    }

    private func findSelectedNode(id: String?, in current: [ExplorerNode]) -> ExplorerNode? {
        guard let id = id else { return nil }
        if let direct = current.first(where: { $0.id == id }) { return direct }
        for n in current {
            if let ch = n.children.first(where: { $0.id == id }) { return ch }
        }
        return nil
    }

    private func redactedNode(_ n: ExplorerNode, priv: Bool) -> ExplorerNode {
        var c = n
        if priv {
            c.name = store.privacy.redactPath(n.name, enabled: true)
            c.children = n.children.map { redactedNode($0, priv: true) }
        }
        return c
    }
}

// MARK: - 04 Large Files & Duplicates (Mode-Isolated + Cancelable + APFS CoW Honest)

struct LargeFilesDuplicatesView: View {
    @EnvironmentObject var store: AppStore
    @State private var minMB: Double = 100
    @State private var typeFilter: String = "all"

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let priv = store.settings.privacyMode
        let large = (store.currentSnapshot?.largeFiles ?? []).filter {
            Double($0.sizeBytes) >= minMB * 1_048_576 && (typeFilter == "all" || $0.fileType == typeFilter)
        }

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(lang == .ar ? "الملفات الكبيرة والمكررة" : "Large Files & Duplicates").font(.title2.weight(.bold))
                    Spacer()
                    if store.isScanningDuplicates {
                        Button(lang == .ar ? "إلغاء" : "Cancel") { store.cancelScans() }
                            .buttonStyle(.bordered)
                    }
                    Button { store.runDuplicateScan() } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "doc.on.doc")
                                .symbolEffect(.pulse, isActive: store.isScanningDuplicates && !store.shouldReduceMotion)
                            Text(store.isScanningDuplicates ? (lang == .ar ? "جارٍ التجزئة..." : "Hashing...") : (lang == .ar ? "فحص التكرار (SHA-256)" : "Find Duplicates (SHA-256)"))
                        }
                    }.buttonStyle(.borderedProminent).tint(SpaceTheme.primary).disabled(store.isScanningDuplicates)
                }

                // Filters
                HStack(spacing: 10) {
                    SpaceSegmentedControl(
                        options: [(100.0, "> 100 MB"), (500.0, "> 500 MB"), (1024.0, "> 1 GB"), (5120.0, "> 5 GB")],
                        selection: $minMB,
                        reduceMotion: store.shouldReduceMotion
                    )
                    SpaceSegmentedControl(
                        options: [("all", lang == .ar ? "الكل" : "All"), ("video", "Video"), ("archive", "Archive"), ("diskImage", "DMG")],
                        selection: $typeFilter,
                        reduceMotion: store.shouldReduceMotion
                    )
                    Spacer()
                }

                if store.isCleaning {
                    LiveCleaningHUD()
                }

                SpaceCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(lang == .ar ? "الملفات الكبيرة (\(large.count))" : "Large Files (\(large.count))").font(.headline)
                        if large.isEmpty {
                            Text(lang == .ar ? "لا توجد ملفات مطابقة لهذا المرشح. شغّل فحصًا شاملًا لقياس الملفات الكبيرة." : "No matching large files. Run a Full Scan to discover large files.").font(.callout).foregroundStyle(.secondary)
                        }
                        ForEach(large.prefix(12)) { f in
                            HStack {
                                Image(systemName: "doc.fill").foregroundStyle(SpaceTheme.warning)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(store.privacy.redactFile(f.name, enabled: priv)).font(.callout.weight(.semibold))
                                    LTRPathText(text: store.privacy.redactPath(f.path, enabled: priv))
                                }
                                Spacer()
                                StatusPill(text: f.fileType, color: .secondary)
                                Text(StorageUnits.format(f.sizeBytes, system: sys, decimals: 1)).font(.callout.weight(.bold).monospacedDigit())
                                Button { store.revealInFinder(f.path) } label: { Image(systemName: "arrow.up.forward.square").foregroundStyle(SpaceTheme.primary) }
                                    .buttonStyle(.plain)
                                    .disabled(store.settings.demoMode)
                                Button {
                                    store.trashSingleItem(path: f.path, displayName: f.name, estimatedBytes: f.sizeBytes)
                                } label: { Image(systemName: "trash").foregroundStyle(SpaceTheme.critical) }
                                    .buttonStyle(.plain)
                                    .disabled(store.settings.demoMode || store.isCleaning)
                                    .help(lang == .ar ? "نقل لسلة المهملات" : "Move to Trash")
                            }
                            .padding(.vertical, 4)
                            Divider()
                        }
                    }
                }

                SpaceCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(lang == .ar ? "مجموعات التكرار المتطابقة (SHA-256)" : "SHA-256 Duplicate Groups").font(.headline)
                            Spacer()
                            StatusPill(text: lang == .ar ? "تنويه APFS CoW" : "APFS CoW Notice", color: SpaceTheme.cyan)
                        }
                        if store.duplicateGroups.isEmpty {
                            Text(lang == .ar ? "اضغط \"فحص التكرار\" لمسح النطاقات المختارة فقط (تُستبعد المسارات المستبعدة والروابط الصلبة والملفات الحساسة)." : "Click Find Duplicates to scan selected folders (exclusions, hardlinks & sensitive files respected).").font(.callout).foregroundStyle(.secondary)
                        }
                        ForEach(store.duplicateGroups) { g in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("SHA-256: \(g.sha256Prefix)…").font(.caption.monospaced().weight(.bold))
                                    StatusPill(text: "\(g.filePaths.count)x", color: SpaceTheme.warning)
                                    Spacer()
                                    Text(StorageUnits.format(g.apparentReclaimableBytes, system: sys, decimals: 1)).font(.callout.weight(.bold).monospacedDigit())
                                    Button {
                                        store.trashDuplicateExtras(in: g)
                                    } label: {
                                        Label(lang == .ar ? "إزالة المكررات" : "Trash Extras", systemImage: "trash")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(SpaceTheme.critical)
                                    .disabled(store.settings.demoMode || store.isCleaning || g.filePaths.count < 2)
                                }
                                ForEach(g.filePaths, id: \.self) { fp in
                                    LTRPathText(text: "• \(store.privacy.redactPath(fp, enabled: priv))")
                                }
                            }
                            .padding(.vertical, 4)
                            Divider()
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}
