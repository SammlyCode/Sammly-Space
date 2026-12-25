import Charts
import SwiftUI

// MARK: - 05 AI Coding Tools Monitor (Downloadable vs User Data + Honest Installed / Partial Badges)

struct AIToolsView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let tools = store.currentSnapshot?.aiTools ?? []

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(lang == .ar ? "أدوات الذكاء الاصطناعي" : "AI Coding Tools Monitor").font(.title2.weight(.bold))
                    Spacer()
                    StatusPill(text: "\(tools.count) \(lang == .ar ? "مكتشفة" : "detected")", color: SpaceTheme.primary)
                }
                Text(lang == .ar ? "قراءة الأحجام والبيانات الوصفية فقط — لا يتم قراءة المحادثات أو الأسرار أو اعتبار الإعدادات قابلة للحذف." : "Metadata sizes only — separates caches/models from protected settings, history, and projects.")
                    .font(.callout).foregroundStyle(.secondary)
                if tools.isEmpty {
                    SpaceCard(padding: 32) {
                        Text(lang == .ar ? "لم يتم اكتشاف أدوات AI في النطاق الحالي." : "No AI coding tools detected.").foregroundStyle(.secondary)
                    }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(tools) { tool in
                            SpaceCard(padding: 15, fillHeight: true) {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Image(systemName: "sparkles")
                                            .foregroundStyle(Color(red: 0.925, green: 0.282, blue: 0.600))
                                            .symbolEffect(.variableColor.iterative, isActive: tool.isInstalledApp && !store.shouldReduceMotion)
                                        Text(tool.name).font(.headline)
                                        Spacer()
                                        StatusPill(text: tool.isInstalledApp ? (lang == .ar ? "مثبت" : "Installed") : (lang == .ar ? "بيانات فقط" : "Data Only"), color: tool.isInstalledApp ? SpaceTheme.success : .secondary)
                                    }
                                    HStack(spacing: 6) {
                                        Text(StorageUnits.format(tool.totalBytes, system: sys, decimals: 1))
                                            .font(.title2.weight(.bold).monospacedDigit())
                                        if tool.isPartialEstimate {
                                            StatusPill(text: lang == .ar ? "جزئي" : "Partial", color: SpaceTheme.warning)
                                        }
                                    }
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(lang == .ar ? "قابل للتنزيل" : "Downloadable").font(.caption2).foregroundStyle(.secondary)
                                            Text(StorageUnits.format(tool.downloadableBytes, system: sys, decimals: 1)).font(.caption.monospacedDigit().weight(.semibold)).foregroundStyle(SpaceTheme.cyan)
                                        }
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 1) {
                                            Text(lang == .ar ? "بيانات مستخدم" : "User data").font(.caption2).foregroundStyle(.secondary)
                                            Text(StorageUnits.format(tool.userDataBytes, system: sys, decimals: 1)).font(.caption.monospacedDigit().weight(.semibold)).foregroundStyle(SpaceTheme.warning)
                                        }
                                    }
                                    Divider()
                                    if tool.worktreeCount > 0 {
                                        Text("\(tool.worktreeCount) \(lang == .ar ? "بيئة عمل جانبية" : "managed worktrees")").font(.caption).foregroundStyle(SpaceTheme.cyan)
                                    }
                                    ForEach(tool.breakdown.sorted(by: { $0.value > $1.value }).prefix(3), id: \.key) { k, v in
                                        HStack {
                                            Text(k.capitalized).font(.caption2).foregroundStyle(.secondary)
                                            Spacer()
                                            Text(StorageUnits.format(v, system: sys, decimals: 1)).font(.caption2.monospacedDigit())
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}

// MARK: - 06 Projects & Workspace Guard (Grouped by Git Common Dir + Loose-File Preview)

struct ProjectsView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let priv = store.settings.privacyMode
        let allProjects = store.currentSnapshot?.projects ?? []
        let canonical = allProjects.filter { !$0.isLinkedWorktree }
        let linked = allProjects.filter { $0.isLinkedWorktree }
        let wtTotal = canonical.reduce(0) { $0 + $1.worktrees.count }
        let loose = store.currentSnapshot?.looseRootFiles ?? []
        let broken = store.currentSnapshot?.brokenReferences.count ?? 0

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(lang == .ar ? "المشاريع وبيئات العمل" : "Projects & Workspace Guard").font(.title2.weight(.bold))
                    Spacer()
                    StatusPill(text: "\(canonical.count) \(lang == .ar ? "مشروعًا رئيسيًا" : "canonical")", color: SpaceTheme.primary)
                }

                if !store.siblingAlertNames.isEmpty {
                    SpaceCard(padding: 10) {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(SpaceTheme.warning)
                            Text(lang == .ar
                                 ? "تم اكتشاف نسخ عمل شقيقة مرتبطة: \(store.siblingAlertNames.joined(separator: ", "))"
                                 : "Detected sibling linked worktrees: \(store.siblingAlertNames.joined(separator: ", "))")
                                .font(.callout)
                            Spacer()
                        }
                    }
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                    SpaceMetricCard(title: lang == .ar ? "مشاريع رئيسية" : "Canonical Projects", value: "\(canonical.count)", detail: lang == .ar ? "هوية Git مستقلة" : "Distinct Git roots", symbol: "folder.fill", tint: SpaceTheme.primary, reduceMotion: store.shouldReduceMotion, bounceTrigger: store.scanCompletionToken)
                    SpaceMetricCard(title: lang == .ar ? "فروع عمل مرتبطة" : "Linked Worktrees", value: "\(wtTotal + linked.count)", detail: lang == .ar ? "مجمّعة تحت الأصل" : "Grouped under parent", symbol: "arrow.triangle.branch", tint: SpaceTheme.cyan, reduceMotion: store.shouldReduceMotion, bounceTrigger: store.scanCompletionToken)
                    SpaceMetricCard(title: lang == .ar ? "ملفات سائبة بالجذر" : "Loose Root Files", value: "\(loose.count)", detail: lang == .ar ? "معاينة تنظيم فقط" : "Preview suggestions", symbol: "doc.badge.ellipsis", tint: loose.isEmpty ? SpaceTheme.success : SpaceTheme.warning, reduceMotion: store.shouldReduceMotion, bounceTrigger: store.scanCompletionToken, isLivePulse: !loose.isEmpty)
                    SpaceMetricCard(title: lang == .ar ? "روابط تالفة" : "Broken References", value: "\(broken)", detail: lang == .ar ? "فحص محلي" : "Local inspection", symbol: "link", tint: broken == 0 ? SpaceTheme.success : SpaceTheme.critical, reduceMotion: store.shouldReduceMotion, bounceTrigger: store.scanCompletionToken, isLivePulse: broken > 0)
                }

                if canonical.isEmpty {
                    SpaceCard(padding: 30) {
                        HStack {
                            Text(lang == .ar ? "أضف مجلد مشاريعك من الإعدادات لعرض حالة Git وبيئات العمل." : "Add a workspace folder in Settings to inspect local projects.").foregroundStyle(.secondary)
                            Spacer()
                            Button(lang == .ar ? "اختيار مجلد..." : "Add Workspace...") { store.chooseFolderToAdd(asWorkspace: true) }.buttonStyle(.bordered)
                        }
                    }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(canonical) { p in
                            let groupedSiblings = linked.filter { $0.gitCommonDir != nil && $0.gitCommonDir == p.gitCommonDir }
                            SpaceCard(padding: 15, fillHeight: true) {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Image(systemName: p.isGitRepo ? "chevron.left.forwardslash.chevron.right" : "folder.fill").foregroundStyle(SpaceTheme.primary)
                                        Text(store.privacy.redactProject(p.name, enabled: priv)).font(.headline).lineLimit(1)
                                        Spacer()
                                    }
                                    Text(p.techStack).font(.caption).foregroundStyle(.secondary)
                                    if p.isGitRepo {
                                        HStack(spacing: 4) {
                                            Text(lang == .ar ? "الفرع:" : "Branch:").font(.caption).foregroundStyle(.secondary)
                                            LTRPathText(text: store.privacy.redactBranch(p.branch, enabled: priv), font: .caption.monospaced())
                                        }
                                        HStack(spacing: 6) {
                                            if p.modifiedCount == 0 && p.untrackedCount == 0 && p.stagedCount == 0 {
                                                StatusPill(text: lang == .ar ? "شجرة نظيفة محليًا" : "Clean local tree", color: SpaceTheme.success)
                                            } else {
                                                if p.stagedCount > 0 { StatusPill(text: "\(p.stagedCount) \(lang == .ar ? "مجهّز" : "staged")", color: SpaceTheme.primary) }
                                                if p.modifiedCount > 0 { StatusPill(text: "\(p.modifiedCount) \(lang == .ar ? "معدّل" : "modified")", color: SpaceTheme.warning) }
                                                if p.untrackedCount > 0 { StatusPill(text: "\(p.untrackedCount) \(lang == .ar ? "جديد" : "untracked")", color: SpaceTheme.cyan) }
                                            }
                                            if p.hasRemoteTracking == false {
                                                StatusPill(text: lang == .ar ? "بلا تتبّع بعيد" : "No upstream", color: .secondary)
                                            }
                                        }
                                    }
                                    if !groupedSiblings.isEmpty {
                                        Text(lang == .ar ? "نسخ شقيقة مرتبطة: \(groupedSiblings.count)" : "Sibling worktrees: \(groupedSiblings.count)")
                                            .font(.caption2).foregroundStyle(SpaceTheme.cyan)
                                    }
                                    if p.dependencyBytes > 0 || p.buildOutputBytes > 0 {
                                        Text("\(lang == .ar ? "الاعتماديات:" : "Deps:") \(StorageUnits.format(p.dependencyBytes, system: sys, decimals: 1)) • \(lang == .ar ? "البناء:" : "Build:") \(StorageUnits.format(p.buildOutputBytes, system: sys, decimals: 1))")
                                            .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 2)
                                    HStack {
                                        if !p.worktrees.isEmpty {
                                            let wtLabel = lang == .ar ? "بيئة عمل" : (p.worktrees.count == 1 ? "worktree" : "worktrees")
                                            StatusPill(text: "\(p.worktrees.count) \(wtLabel)", color: SpaceTheme.cyan)
                                        }
                                        Spacer()
                                        Button { store.revealInFinder(p.path) } label: { Image(systemName: "arrow.up.forward.square").foregroundStyle(SpaceTheme.primary) }
                                            .buttonStyle(.plain)
                                            .disabled(store.settings.demoMode)
                                        Button { store.copyText(p.path) } label: { Image(systemName: "doc.on.doc").foregroundStyle(.secondary) }.buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                }

                // Preview-only loose root file organization suggestions (never moves files!)
                if !loose.isEmpty {
                    SpaceCard(padding: 14) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(lang == .ar ? "معاينة تنظيم الملفات السائبة (بدون نقل تلقائي)" : "Loose Root File Suggestions (Preview Only)")
                                    .font(.headline)
                                Spacer()
                                StatusPill(text: lang == .ar ? "قراءة فقط" : "Read-only", color: SpaceTheme.cyan)
                            }
                            ForEach(loose.prefix(6), id: \.self) { fp in
                                let sug = ProjectInspector.suggestBucket(for: URL(fileURLWithPath: fp))
                                HStack {
                                    LTRPathText(text: store.privacy.redactFile(sug.name, enabled: priv), font: .callout.monospaced(), color: .primary)
                                    Spacer()
                                    Text("→ \(sug.suggestedBucket)")
                                        .font(.caption.monospaced().weight(.semibold))
                                        .foregroundStyle(SpaceTheme.primary)
                                        .environment(\.layoutDirection, .leftToRight)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}

// MARK: - 07 Development Environments

struct DevelopmentView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let tools = store.currentSnapshot?.devTools ?? []

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                Text(lang == .ar ? "بيئات التطوير" : "Development Tools").font(.title2.weight(.bold))
                Text(lang == .ar ? "نطاق اكتشاف اختياري منفصل عن مجلدات الفحص المختارة." : "Optional read-only toolchain discovery, separate from selected scan folders.")
                    .font(.caption).foregroundStyle(.secondary)
                if tools.isEmpty {
                    SpaceCard(padding: 30) {
                        Text(lang == .ar ? "لا توجد أدوات تطوير مكتشفة بعد." : "No development tools detected yet.").foregroundStyle(.secondary)
                    }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(tools) { t in
                            SpaceCard(padding: 15, fillHeight: true) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(t.name).font(.headline)
                                        Spacer()
                                        StatusPill(text: t.version == "Unknown" ? (lang == .ar ? "غير معروف" : "Unknown") : t.version, color: t.status == "installed" ? SpaceTheme.success : .secondary)
                                    }
                                    Text(t.category).font(.caption).foregroundStyle(.secondary)
                                    if let sz = t.storageBytes {
                                        Text(StorageUnits.format(sz, system: sys, decimals: 1)).font(.callout.weight(.bold).monospacedDigit())
                                    }
                                    LTRPathText(text: store.settings.privacyMode ? "Local path hidden" : t.note, font: .caption2.monospaced())
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}

// MARK: - 08 Local Services Dashboard (Honest Last-Checked, Status Source & "Unknown")

struct ServicesView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let services = store.currentSnapshot?.services ?? []

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(lang == .ar ? "الخدمات المحلية" : "Local Services").font(.title2.weight(.bold))
                    Spacer()
                    StatusPill(text: "\(services.filter(\.running).count) / \(services.count) \(lang == .ar ? "تعمل" : "running")", color: SpaceTheme.success)
                }
                Text(lang == .ar ? "فحص سلبي للقراءة فقط — لا يتم تشغيل أي خدمة لقياس حالتها." : "Passive read-only inspection — no service is ever started to check status.")
                    .font(.caption).foregroundStyle(.secondary)
                if services.isEmpty {
                    SpaceCard(padding: 30) {
                        Text(lang == .ar ? "لم يتم اكتشاف خدمات محلية نشطة." : "No local services detected.").foregroundStyle(.secondary)
                    }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: min(3, max(1, services.count))), spacing: 12) {
                        ForEach(services) { s in
                            let unknownLabel = lang == .ar ? "غير معروف" : "Unknown"
                            let verText = (s.version.isEmpty || s.version == "Unknown") ? unknownLabel : "v\(s.version)"
                            let sourceText = sourceLabel(s.statusSource, lang: lang)
                            SpaceCard(padding: 16, fillHeight: true) {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Image(systemName: "server.rack")
                                            .font(.title3)
                                            .foregroundStyle(s.running ? SpaceTheme.success : .secondary)
                                            .symbolEffect(.pulse, isActive: s.running && !store.shouldReduceMotion)
                                        Text(s.name).font(.headline)
                                        Spacer()
                                        StatusPill(text: s.running ? (lang == .ar ? "يعمل" : "Running") : (lang == .ar ? "متوقف" : "Stopped"), color: s.running ? SpaceTheme.success : .secondary)
                                    }
                                    HStack(spacing: 12) {
                                        Text("\(lang == .ar ? "الإصدار:" : "Version:") \(verText)").font(.caption)
                                        Text("\(lang == .ar ? "التشغيل:" : "Uptime:") \(s.uptime ?? unknownLabel)").font(.caption)
                                    }.foregroundStyle(.secondary)
                                    Divider()
                                    HStack {
                                        if let mem = s.memoryBytes { Text("RAM: \(StorageUnits.format(mem, system: sys, decimals: 0))").font(.caption.monospacedDigit()) }
                                        Spacer()
                                        if let cpu = s.cpuPercent { Text(String(format: "CPU: %.1f%%", cpu)).font(.caption.monospacedDigit()) }
                                    }
                                    if let logB = s.logBytes {
                                        Text("\(lang == .ar ? "حجم اللوج:" : "Log size:") \(StorageUnits.format(logB, system: sys, decimals: 1))")
                                            .font(.caption2.monospacedDigit()).foregroundStyle(logB > 200_000_000 ? SpaceTheme.warning : .secondary)
                                    }
                                    HStack {
                                        Text("\(lang == .ar ? "المصدر:" : "Source:") \(sourceText)").font(.caption2).foregroundStyle(.secondary)
                                        Spacer()
                                        Text(s.checkedAt.formatted(date: .omitted, time: .shortened)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private func sourceLabel(_ raw: String, lang: AppLanguage) -> String {
        switch (raw, lang) {
        case ("process_table", .ar): return "جدول العمليات"
        case ("process_table", _): return "Process table"
        case ("binary_probe", .ar): return "وجود الملف التنفيذي"
        case ("binary_probe", _): return "Binary probe"
        default: return lang == .ar ? "غير معروف" : "Unknown"
        }
    }
}

// MARK: - 09 Smart Cleanup Planner (Auto-Checked Guaranteed Safe Caches vs Unchecked Review Items)

struct CleanupPlannerView: View {
    @EnvironmentObject var store: AppStore
    @State private var targetGB: Double = 20

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let priv = store.settings.privacyMode
        let targetBytes = StorageUnits.majorToBytes(targetGB, system: sys)
        let plan = CleanupPlannerEngine.buildPlan(
            targetBytes: targetBytes,
            candidates: store.currentSnapshot?.cleanupCandidates ?? [],
            protectedPaths: Set(store.settings.protectedPaths),
            ignoredIDs: Set(store.settings.ignoredRecommendationIDs)
        )
        let safeItems = plan.filter { $0.isGuaranteedSafe && !$0.relatedProcessRunning }
        let reviewItems = plan.filter { !($0.isGuaranteedSafe && !$0.relatedProcessRunning) }
        let safeTotal = safeItems.reduce(Int64(0)) { $0 + $1.estimatedBytes }
        let selectedItems = plan.filter { store.selectedCleanupIDs.contains($0.id) }
        let selectedTotal = selectedItems.reduce(Int64(0)) { $0 + $1.estimatedBytes }

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lang == .ar ? "مخطط التنظيف الذكي" : "Plan My Cleanup").font(.title2.weight(.bold))
                        Text(lang == .ar
                             ? "يُعلَّم تلقائيًا على الكاشات الآمنة القابلة لإعادة التوليد فقط. أي عنصر يحتاج مراجعة يبقى غير محدد."
                             : "Only verified regenerable idle caches are auto-checked. Review-required items are never auto-selected.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    SpaceSegmentedControl(
                        options: [(5.0, "5"), (10.0, "10"), (20.0, "20"), (50.0, "50")],
                        selection: $targetGB,
                        reduceMotion: store.shouldReduceMotion
                    )
                    Button { store.exportCleanupPlanCSV(items: plan, redacted: true) } label: {
                        Label(lang == .ar ? "تصدير CSV منقّح" : "Export CSV", systemImage: "square.and.arrow.up")
                    }.buttonStyle(.bordered)
                }

                if store.isCleaning {
                    LiveCleaningHUD()
                }
                if let summary = store.lastCleanSummary, !store.isCleaning {
                    SpaceCard(padding: 11) {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(SpaceTheme.success)
                            Text(summary).font(.callout.weight(.semibold))
                            Spacer()
                            Button { store.lastCleanSummary = nil } label: { Image(systemName: "xmark").font(.caption) }.buttonStyle(.plain)
                        }
                    }
                }

                // Summary & Trash execution bar
                SpaceCard(padding: 14) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(lang == .ar ? "مساحة مضمونة للتنظيف الآن:" : "Guaranteed safe to clean:").font(.callout.weight(.semibold))
                                Text(StorageUnits.format(safeTotal, system: sys, decimals: 1))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(SpaceTheme.success)
                                    .contentTransition(store.shouldReduceMotion ? .identity : .numericText())
                            }
                            Text(lang == .ar
                                 ? "المحدد حاليًا: \(selectedItems.count) عنصر (\(StorageUnits.format(selectedTotal, system: sys, decimals: 1)))"
                                 : "Currently checked: \(selectedItems.count) item(s) (\(StorageUnits.format(selectedTotal, system: sys, decimals: 1)))")
                                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            store.syncDefaultCleanupSelection()
                        } label: {
                            Label(lang == .ar ? "الآمن فقط" : "Safe Only", systemImage: "checkmark.shield")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            store.emptyTrashWithConfirmation()
                        } label: {
                            Label(lang == .ar ? "إفراغ السلة" : "Empty Trash", systemImage: "trash.slash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(store.settings.demoMode || store.isCleaning)

                        Button {
                            store.moveSelectedCleanupItemsToTrash()
                        } label: {
                            Label(lang == .ar ? "Clean Selected" : "Clean Selected", systemImage: "trash")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(SpaceTheme.success)
                        .disabled(store.settings.demoMode || selectedItems.isEmpty || store.isCleaning)
                    }
                }

                // Section 1: Safe / Guaranteed to Clean (Auto-checked!)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.shield.fill").foregroundStyle(SpaceTheme.success)
                        Text(lang == .ar ? "آمن ومضمون للتنظيف (محدد تلقائيًا)" : "Safe & Guaranteed to Clean (Auto-Checked)")
                            .font(.headline)
                        StatusPill(text: "\(safeItems.count)", color: SpaceTheme.success)
                        Spacer()
                    }
                    if safeItems.isEmpty {
                        SpaceCard(padding: 14) {
                            Text(lang == .ar ? "لا توجد كاشات آمنة خاملة بحاجة للتنظيف حاليًا." : "No idle verified regenerable caches detected right now.")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    } else {
                        ForEach(safeItems) { item in
                            cleanupRow(item, lang: lang, sys: sys, priv: priv, isGuaranteed: true)
                        }
                    }
                }

                // Section 2: Review Required (NEVER auto-checked!)
                if !reviewItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(SpaceTheme.warning)
                            Text(lang == .ar ? "يحتاج مراجعة يدوية (غير محدد تلقائيًا)" : "Review Required (Never Auto-Checked)")
                                .font(.headline)
                            StatusPill(text: "\(reviewItems.count)", color: SpaceTheme.warning)
                            Spacer()
                        }
                        ForEach(reviewItems) { item in
                            cleanupRow(item, lang: lang, sys: sys, priv: priv, isGuaranteed: false)
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    private func cleanupRow(_ item: CleanupPlanItem, lang: AppLanguage, sys: UnitSystem, priv: Bool, isGuaranteed: Bool) -> some View {
        let checked = store.selectedCleanupIDs.contains(item.id)
        let reviewed = store.settings.reviewedRecommendationIDs.contains(item.id)
        return SpaceCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Button {
                        store.toggleCleanupSelection(item.id)
                    } label: {
                        Image(systemName: checked ? "checkmark.square.fill" : "square")
                            .font(.title3)
                            .foregroundStyle(checked ? (isGuaranteed ? SpaceTheme.success : SpaceTheme.warning) : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help(checked ? (lang == .ar ? "إلغاء التحديد" : "Uncheck") : (lang == .ar ? "تحديد" : "Check"))

                    Text(priv ? store.privacy.redactPath(item.title, enabled: true) : item.title)
                        .font(.headline)
                    StatusPill(
                        text: isGuaranteed
                            ? (lang == .ar ? "آمن / مضمون" : "Safe / Guaranteed")
                            : (lang == .ar ? "مراجعة مطلوبة" : "Review Required"),
                        color: isGuaranteed ? SpaceTheme.success : SpaceTheme.warning,
                        icon: isGuaranteed ? "checkmark.shield" : "eye"
                    )
                    if item.relatedProcessRunning {
                        StatusPill(text: lang == .ar ? "أداة نشطة" : "Tool Running", color: SpaceTheme.critical, icon: "bolt.fill")
                    }
                    if reviewed {
                        StatusPill(text: lang == .ar ? "تمت المراجعة" : "Reviewed", color: SpaceTheme.primary, icon: "checkmark")
                    }
                    Spacer()
                    Text(StorageUnits.format(item.estimatedBytes, system: sys, decimals: 1))
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(isGuaranteed ? SpaceTheme.success : .primary)
                }
                Text(item.reason).font(.callout).foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    Text("\(lang == .ar ? "القياس:" : "Measured:") \(item.lastMeasured.formatted(date: .abbreviated, time: .shortened))")
                    Text("\(lang == .ar ? "الطريقة:" : "Method:") \(item.officialMethod)")
                }.font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button(reviewed ? (lang == .ar ? "إلغاء المراجعة" : "Unmark") : (lang == .ar ? "تمت المراجعة" : "Mark Reviewed")) {
                        if reviewed { store.settings.reviewedRecommendationIDs.removeAll { $0 == item.id } }
                        else { store.settings.reviewedRecommendationIDs.append(item.id) }
                    }.buttonStyle(.bordered)
                    Button(lang == .ar ? "حماية المسار" : "Protect Path") {
                        if !store.settings.protectedPaths.contains(item.path) {
                            store.settings.protectedPaths.append(item.path)
                            store.selectedCleanupIDs.remove(item.id)
                        }
                    }.buttonStyle(.bordered)
                    Button(lang == .ar ? "تجاهل" : "Ignore") {
                        store.settings.ignoredRecommendationIDs.append(item.id)
                        store.selectedCleanupIDs.remove(item.id)
                    }.buttonStyle(.plain).foregroundStyle(.secondary)
                    Spacer()
                    Button { store.revealInFinder(item.path) } label: { Image(systemName: "arrow.up.forward.square").foregroundStyle(SpaceTheme.primary) }
                        .buttonStyle(.plain)
                        .disabled(store.settings.demoMode)
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(checked && isGuaranteed ? SpaceTheme.success.opacity(0.40) : .clear, lineWidth: 1)
        )
    }
}

// MARK: - 10 History

struct HistoryView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        let lang = store.lang
        let sys = store.settings.unitSystem
        let snaps = store.activeSnapshots.sorted { $0.timestamp > $1.timestamp }

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(lang == .ar ? "سجل القياسات" : "Snapshot History").font(.title2.weight(.bold))
                    Spacer()
                    Button(lang == .ar ? "استيراد سجل JSON..." : "Import History JSON...") {
                        store.importLegacyHistoryJSON()
                    }.buttonStyle(.bordered)
                }
                SpaceCard(padding: 0) {
                    VStack(spacing: 0) {
                        if snaps.isEmpty {
                            Text(lang == .ar ? "لا يوجد سجل قياسات بعد." : "No recorded snapshots yet.")
                                .foregroundStyle(.secondary).padding(24)
                        }
                        ForEach(snaps) { s in
                            HStack(spacing: 12) {
                                Image(systemName: s.isDemo ? "eye.fill" : "clock.fill").foregroundStyle(s.isDemo ? SpaceTheme.cyan : SpaceTheme.primary)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(s.timestamp.formatted(date: .abbreviated, time: .shortened)).font(.callout.weight(.semibold))
                                        StatusPill(text: s.scanKind.label(lang), color: .secondary)
                                    }
                                    Text(s.coverageNote).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                if s.isDemo { StatusPill(text: "Demo", color: SpaceTheme.cyan) }
                                Text(StorageUnits.format(s.accounting.freeUnallocatedBytes, system: sys, decimals: 1))
                                    .font(.callout.weight(.bold).monospacedDigit())
                            }
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            Divider()
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}

// MARK: - 11 Interactive Persisted Settings (All 11 Tabs Actually Wired!)

struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.spaceQARender) private var qa

    var body: some View {
        let lang = store.lang
        let pillBar = HStack(spacing: 5) {
            ForEach(SettingsTab.allCases) { tab in
                let sel = store.selectedSettingsTab == tab
                Button {
                    withAnimation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion)) {
                        store.selectedSettingsTab = tab
                    }
                } label: {
                    Text(tab.title(lang)).font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().fill(sel ? SpaceTheme.primary : Color.secondary.opacity(0.12)))
                        .foregroundStyle(sel ? Color.white : Color.primary)
                        .lineLimit(1)
                }.buttonStyle(.plain)
            }
        }

        SpaceScroll {
            VStack(alignment: .leading, spacing: 14) {
                Text(lang == .ar ? "الإعدادات" : "Settings").font(.title2.weight(.bold))

                if qa {
                    pillBar
                } else {
                    ScrollView(.horizontal, showsIndicators: false) { pillBar }
                }

                SpaceCard {
                    tabContent(store.selectedSettingsTab, lang: lang)
                }

                // Refined Sammly attribution footer card
                SpaceCard(padding: 14) {
                    HStack(spacing: 12) {
                        SammlySpaceLogoMark(size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(ProductInfo.nameEN) v\(ProductInfo.version) — \(ProductInfo.nameAR)").font(.callout.weight(.bold))
                            Text("\(ProductInfo.signature(lang)) • \(lang == .ar ? "محلي بالكامل، بدون تتبع أو حذف تلقائي" : "Local-only, zero telemetry, no auto-delete.")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
            }
            .padding(20)
        }
    }

    @ViewBuilder
    private func tabContent(_ tab: SettingsTab, lang: AppLanguage) -> some View {
        switch tab {
        case .general:
            VStack(alignment: .leading, spacing: 14) {
                controlRow(lang == .ar ? "اللغة" : "Language") {
                    SpaceSegmentedControl(
                        options: AppLanguage.allCases.map { ($0, $0.title(lang)) },
                        selection: Binding(
                            get: { store.settings.language },
                            set: { store.setLanguage($0) }
                        ),
                        reduceMotion: store.shouldReduceMotion,
                        animateSelection: false
                    )
                }
                controlRow(lang == .ar ? "الوحدات" : "Units") {
                    SpaceSegmentedControl(
                        options: UnitSystem.allCases.map { ($0, $0.title(lang)) },
                        selection: $store.settings.unitSystem,
                        reduceMotion: store.shouldReduceMotion
                    )
                }
                controlRow(lang == .ar ? "نمط الاستخدام" : "Persona") {
                    SpaceSegmentedControl(
                        options: UserPersona.allCases.map { ($0, $0.title(lang)) },
                        selection: Binding(
                            get: { store.settings.persona },
                            set: { p in
                                store.settings.persona = p
                                store.settings.developerMode = p.showsDeveloperSections
                            }
                        ),
                        reduceMotion: store.shouldReduceMotion
                    )
                }
                Divider()
                settingToggle(lang == .ar ? "وضع المطورين (أقسام المشاريع والخدمات وAI)" : "Developer Mode (Projects, Services & AI)", on: $store.settings.developerMode)
                settingToggle(lang == .ar ? "وضع التجربة (بيانات صناعية معزولة)" : "Demo Mode (isolated synthetic data)", on: Binding(
                    get: { store.settings.demoMode },
                    set: { store.setDemoMode($0) }
                ))
            }
        case .appearance:
            VStack(alignment: .leading, spacing: 14) {
                controlRow(lang == .ar ? "المظهر" : "Appearance") {
                    SpaceSegmentedControl(
                        options: AppearanceMode.allCases.map { ($0, $0.title(lang)) },
                        selection: $store.settings.appearance,
                        reduceMotion: store.shouldReduceMotion
                    )
                }
                controlRow(lang == .ar ? "عرض شريط القوائم" : "Menu Bar Display") {
                    SpaceSegmentedControl(
                        options: MenuBarDisplayMode.allCases.map { ($0, $0.title(lang)) },
                        selection: $store.settings.menuBarMode,
                        reduceMotion: store.shouldReduceMotion
                    )
                }
                Divider()
                settingToggle(lang == .ar ? "تقليل الحركة (Reduce Motion)" : "Reduce Motion Override", on: $store.settings.reduceMotionOverride)
            }
        case .scanning:
            VStack(alignment: .leading, spacing: 14) {
                if !store.availableVolumes.isEmpty {
                    controlRow(lang == .ar ? "القرص المحدد" : "Selected Volume") {
                        SpaceSegmentedControl(
                            options: store.availableVolumes.prefix(3).map { ($0.path, $0.name) },
                            selection: $store.settings.selectedVolumePath,
                            reduceMotion: store.shouldReduceMotion
                        )
                    }
                    Divider()
                }
                managedPathList(
                    title: lang == .ar ? "مجلدات الفحص المختارة" : "Scan Roots",
                    paths: store.settings.scanRoots,
                    emptyText: lang == .ar ? "لم يتم اختيار مجلدات فحص بعد." : "No scan folders added yet.",
                    addTitle: lang == .ar ? "إضافة مجلد..." : "Add Folder...",
                    onAdd: { store.chooseFolderToAdd(asWorkspace: false) },
                    onRemove: { store.removeScanRoot($0) }
                )
                Divider()
                managedPathList(
                    title: lang == .ar ? "المسارات المستبعدة (تُحترم في كل المحركات)" : "Excluded Paths (enforced across all engines)",
                    paths: store.settings.excludedPaths,
                    emptyText: lang == .ar ? "لا توجد مسارات مستبعدة." : "No excluded paths configured.",
                    addTitle: lang == .ar ? "استبعاد مجلد..." : "Exclude Folder...",
                    onAdd: { store.chooseExcludedFolderToAdd() },
                    onRemove: { store.removeExcludedPath($0) }
                )
            }
        case .workspace:
            VStack(alignment: .leading, spacing: 14) {
                managedPathList(
                    title: lang == .ar ? "مجلدات المشاريع (Workspaces)" : "Workspace Roots",
                    paths: store.settings.workspaceRoots,
                    emptyText: lang == .ar ? "لا توجد مجلدات مشاريع مضافة." : "No workspace roots configured.",
                    addTitle: lang == .ar ? "إضافة مجلد مشاريع..." : "Add Workspace...",
                    onAdd: { store.chooseFolderToAdd(asWorkspace: true) },
                    onRemove: { store.removeWorkspaceRoot($0) }
                )
                Divider()
                settingToggle(lang == .ar ? "تنبيه محلي اختياري عند اكتشاف نسخ عمل شقيقة" : "Optional local alert for sibling linked worktrees", on: $store.settings.watchSiblingCopiesAlert)
            }
        case .developerTools:
            VStack(alignment: .leading, spacing: 14) {
                settingToggle(lang == .ar ? "إظهار أقسام المطورين" : "Show Developer Sections", on: $store.settings.developerMode)
                settingToggle(lang == .ar ? "اكتشاف أدوات التطوير والخدمات (نطاق منفصل)" : "Discover Dev Toolchains & Services (separate scope)", on: $store.settings.includeDevDiscovery)
                Text(lang == .ar ? "لا يتم تشغيل أي خدمة أو قراءة أسرار أو تعديل أي مشروع." : "Read-only inspection only; never starts services or reads secrets.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        case .monitoring:
            VStack(alignment: .leading, spacing: 14) {
                settingToggle(lang == .ar ? "مراقبة خفيفة تلقائية في الخلفية" : "Lightweight Background Check", on: $store.settings.autoLightMonitor)
                controlRow(lang == .ar ? "الفاصل الزمني" : "Check Interval") {
                    SpaceSegmentedControl(
                        options: [(15, "15m"), (30, "30m"), (60, "60m")],
                        selection: $store.settings.monitorIntervalMinutes,
                        reduceMotion: store.shouldReduceMotion
                    )
                }
                settingToggle(lang == .ar ? "الفتح عند تسجيل الدخول" : "Open at Login", on: Binding(get: { store.settings.launchAtLogin }, set: { store.setLaunchAtLogin($0) }))
                Divider()
                HStack {
                    Button(lang == .ar ? "تحديث قراءة شريط القوائم الآن" : "Refresh Capacity Now") {
                        store.refreshMenuBarCapacity()
                    }.buttonStyle(.bordered)
                    if let dt = store.lastMenuBarCheckAt {
                        Text("\(lang == .ar ? "آخر تحقق:" : "Last checked:") \(dt.formatted(date: .omitted, time: .shortened))")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
        case .notifications:
            VStack(alignment: .leading, spacing: 14) {
                settingToggle(lang == .ar ? "تنبيهات انخفاض المساحة (معطلة افتراضيًا)" : "Low-Space Alerts (OFF by default)", on: Binding(get: { store.settings.alertsEnabled }, set: { store.setAlertsEnabled($0) }))
                Divider()
                controlRow(lang == .ar ? "هدف المساحة الذكي" : "Smart Space Goal") {
                    SpaceSegmentedControl(
                        options: [
                            (Double?.none, lang == .ar ? "إيقاف" : "Off"),
                            (Double?(60), "60"),
                            (Double?(80), "80"),
                            (Double?(100), "100"),
                            (Double?(120), "120"),
                        ],
                        selection: $store.settings.smartSpaceGoalGB,
                        reduceMotion: store.shouldReduceMotion
                    )
                }
            }
        case .privacy:
            VStack(alignment: .leading, spacing: 14) {
                settingToggle(lang == .ar ? "وضع الخصوصية على الشاشة (إخفاء الأسماء والمسارات)" : "On-screen Privacy Mode (mask names & paths)", on: $store.settings.privacyMode)
                Divider()
                Text(lang == .ar
                     ? "التصدير القابل للمشاركة منقّح افتراضيًا بقائمة حقول مسموحة حتى لو كان وضع الخصوصية على الشاشة مغلقًا."
                     : "Shareable exports use a strict redacted allowlist by default even when on-screen Privacy Mode is OFF.")
                    .font(.callout).foregroundStyle(.secondary)
                LTRPathText(text: store.appSupportDir.path, font: .caption.monospaced())
            }
        case .history:
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(lang == .ar ? "عدد اللقطات الحقيقية المحفوظة: \(store.realSnapshots.count)" : "Saved real snapshots: \(store.realSnapshots.count)")
                        .font(.callout.weight(.semibold))
                    Spacer()
                }
                HStack(spacing: 10) {
                    Button(lang == .ar ? "استيراد سجل JSON..." : "Import History JSON...") { store.importLegacyHistoryJSON() }.buttonStyle(.bordered)
                    Button(lang == .ar ? "مسح السجل المحلي" : "Clear Local History") { store.clearRealHistory() }.buttonStyle(.bordered)
                    Spacer()
                }
            }
        case .export:
            VStack(alignment: .leading, spacing: 14) {
                Text(lang == .ar ? "التقارير المصدرة افتراضيًا منقّحة وخالية من المسارات والأسماء الحقيقية." : "Default exports are redacted and omit real paths, filenames, and project names.")
                    .font(.callout).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button(lang == .ar ? "تصدير JSON منقّح" : "Export Sanitized JSON") { store.exportSanitizedJSON() }
                        .buttonStyle(.borderedProminent).tint(SpaceTheme.primary)
                    Button(lang == .ar ? "تصدير كامل (بتحذير)" : "Export Full (Unredacted)") { store.exportFullUnredactedJSONWithWarning() }
                        .buttonStyle(.bordered)
                        .disabled(store.settings.demoMode)
                    Spacer()
                }
            }
        case .about:
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 14) {
                    SammlySpaceLogoMark(size: 56)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(ProductInfo.nameEN) — \(ProductInfo.nameAR)").font(.title3.weight(.bold))
                        Text("v\(ProductInfo.version) (Build \(ProductInfo.buildNumber)) • \(ProductInfo.developer)")
                            .font(.callout).foregroundStyle(.secondary)
                        Text(ProductInfo.signature(lang)).font(.callout.weight(.semibold)).foregroundStyle(SpaceTheme.primary)
                    }
                }
                Divider()
                Text(lang == .ar ? "تطبيق macOS أصلي (Swift / SwiftUI / Charts) يعمل محليًا بالكامل بدون Electron أو اتصال خارجي." : "Native macOS app (Swift / SwiftUI / Charts). Local-only, zero Electron, zero cloud calls, zero telemetry.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private func controlRow<C: View>(_ label: String, @ViewBuilder control: () -> C) -> some View {
        HStack {
            Text(label).font(.callout.weight(.medium))
            Spacer()
            control()
        }
    }

    private func settingToggle(_ label: String, on: Binding<Bool>) -> some View {
        Button { on.wrappedValue.toggle() } label: {
            HStack {
                Text(label).font(.callout.weight(.medium))
                Spacer()
                Image(systemName: on.wrappedValue ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(on.wrappedValue ? SpaceTheme.success : .secondary)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func managedPathList(title: String, paths: [String], emptyText: String, addTitle: String, onAdd: @escaping () -> Void, onRemove: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.callout.weight(.semibold))
                Spacer()
                Button(addTitle, action: onAdd).buttonStyle(.bordered)
            }
            if paths.isEmpty {
                Text(emptyText).font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(paths, id: \.self) { p in
                    HStack {
                        Image(systemName: "folder.fill").foregroundStyle(SpaceTheme.primary)
                        LTRPathText(text: store.privacy.redactPath(p, enabled: store.settings.privacyMode), font: .caption.monospaced())
                        Button { onRemove(p) } label: {
                            Image(systemName: "trash").foregroundStyle(.secondary)
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
