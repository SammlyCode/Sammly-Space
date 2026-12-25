import AppKit
import Combine
import Foundation
import ServiceManagement
import SwiftUI
import UserNotifications

// MARK: - Privacy Redactor (Deterministic Session Aliases)

final class PrivacyRedactor {
    private var projectAliases: [String: String] = [:]
    private var folderAliases: [String: String] = [:]
    private var fileAliases: [String: String] = [:]
    private var branchAliases: [String: String] = [:]

    func reset() {
        projectAliases.removeAll()
        folderAliases.removeAll()
        fileAliases.removeAll()
        branchAliases.removeAll()
    }

    func redactPath(_ raw: String, enabled: Bool) -> String {
        guard enabled else { return raw }
        let key = ScanPolicy.normalizePath(raw)
        if let existing = folderAliases[key] { return existing }
        let alias = String(format: "Folder %02d", folderAliases.count + 1)
        folderAliases[key] = alias
        return alias
    }

    func redactProject(_ raw: String, enabled: Bool) -> String {
        guard enabled else { return raw }
        if let existing = projectAliases[raw] { return existing }
        let alias = String(format: "Project %02d", projectAliases.count + 1)
        projectAliases[raw] = alias
        return alias
    }

    func redactBranch(_ raw: String, enabled: Bool) -> String {
        guard enabled else { return raw }
        if raw == "-" || raw == "main" || raw == "master" { return raw }
        if let existing = branchAliases[raw] { return existing }
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        let idx = branchAliases.count
        let alias = "Branch \(letters[idx % letters.count])"
        branchAliases[raw] = alias
        return alias
    }

    func redactDevice(_ raw: String, enabled: Bool) -> String {
        enabled ? "Mac" : raw
    }

    func redactFile(_ raw: String, enabled: Bool) -> String {
        guard enabled else { return raw }
        let ext = URL(fileURLWithPath: raw).pathExtension
        if let existing = fileAliases[raw] { return existing }
        let base = String(format: "File %02d", fileAliases.count + 1)
        let alias = ext.isEmpty ? base : "\(base).\(ext)"
        fileAliases[raw] = alias
        return alias
    }
}

// MARK: - Demo Mode Action Prompt

enum DemoScanActionKind: Equatable {
    case quickScan
    case fullScan
    case analyzeFolder
}

// MARK: - Application Store (Strictly Isolated Real vs Demo Sessions, Allowlist Exports)

@MainActor
final class AppStore: ObservableObject {
    @Published var settings: AppSettings {
        didSet {
            guard !suppressSave else { return }
            saveSettings()
            if oldValue.demoMode != settings.demoMode {
                handleModeSwitch(toDemo: settings.demoMode)
            }
            if oldValue.autoLightMonitor != settings.autoLightMonitor ||
                oldValue.monitorIntervalMinutes != settings.monitorIntervalMinutes {
                configureMonitorTimer()
            }
        }
    }
    @Published var selectedSection: NavSection = .overview
    @Published var selectedSettingsTab: SettingsTab = .general
    @Published var realSnapshots: [SpaceSnapshot] = []
    @Published var demoSnapshots: [SpaceSnapshot] = DemoData.makeDemoHistory()
    @Published var availableVolumes: [VolumeChoice] = []

    // Strictly isolated UI session state per mode!
    @Published var realSession = ModeSessionState()
    @Published var demoSession = ModeSessionState(duplicateGroups: DemoData.demoDuplicates())

    // Independent lightweight Menu Bar & live APFS capacity refresh state (never masquerades as a folder scan!)
    @Published var liveVolumeAccounting: APFSAccounting? = nil
    @Published var lastMenuBarCheckAt: Date? = nil
    @Published var menuBarFreeBytes: Int64? = nil
    @Published var menuBarUsedFraction: Double? = nil

    @Published var isScanning: Bool = false
    @Published var isScanningDuplicates: Bool = false
    @Published var scanStage: String = ""
    @Published var liveScannedFiles: Int = 0
    @Published var liveScannedBytes: Int64 = 0
    @Published var liveCurrentFolder: String = ""
    @Published var scanJustCompleted: Bool = false
    @Published var scanCompletionToken: Int = 0
    @Published var statusToast: String? = nil
    @Published var errorBanner: String? = nil
    @Published var demoModeScanPrompt: DemoScanActionKind? = nil
    @Published var windowVisible: Bool = true
    @Published var siblingAlertNames: [String] = []
    @Published var dismissedFDABanner: Bool = false
    @Published var selectedCleanupIDs: Set<String> = []
    // v5.0.0 CleanMyMac-class execution & management state
    @Published var isCleaning: Bool = false
    @Published var cleanProgress: Double = 0
    @Published var cleanStage: String = ""
    @Published var lastCleanSummary: String? = nil
    @Published var installedApps: [InstalledAppReport] = []
    @Published var isScanningApps: Bool = false
    @Published var startupItems: [StartupItemReport] = []
    @Published var isScanningStartup: Bool = false

    let privacy = PrivacyRedactor()
    private let fm = FileManager.default
    private var scanToken: ScanToken?
    private var dupToken: ScanToken?
    private var monitorTimer: Timer?
    private var lastAlertLevel: HealthLevel?
    private var supportDirOverride: URL?
    private var suppressSave = false
    private(set) var sessionEpoch: UInt64 = 0

    var appSupportDir: URL {
        if let o = supportDirOverride { return o }
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Sammly Space", isDirectory: true)
    }

    init(supportDirOverride: URL? = nil, skipAutoLoad: Bool = false) {
        self.supportDirOverride = supportDirOverride
        self.suppressSave = true
        self.settings = AppSettings()
        self.suppressSave = false
        if !skipAutoLoad {
            try? fm.createDirectory(at: appSupportDir, withIntermediateDirectories: true)
            loadSettingsWithV2Migration()
            loadRealSnapshots()
            syncDefaultCleanupSelection()
            refreshVolumes()
            configureMonitorTimer()
            if !settings.demoMode {
                refreshLiveVolumeAccounting()
            }
        }
    }

    var activeCleanupCandidates: [CleanupPlanItem] {
        currentSnapshot?.cleanupCandidates ?? []
    }

    var guaranteedSafeCleanupItems: [CleanupPlanItem] {
        let prot = Set(settings.protectedPaths.map(ScanPolicy.normalizePath).filter { !$0.isEmpty })
        let ign = Set(settings.ignoredRecommendationIDs)
        return activeCleanupCandidates.filter { item in
            guard item.isGuaranteedSafe && !item.relatedProcessRunning && !item.isHistorical && item.risk == .lowRiskReview && !ign.contains(item.id) else { return false }
            let p = ScanPolicy.normalizePath(item.path)
            guard !p.isEmpty else { return false }
            return !prot.contains { pr in ScanPolicy.isPath(p, insideOrEqual: pr) || ScanPolicy.isPath(pr, strictlyInside: p) }
        }
    }

    var guaranteedSafeCleanupBytes: Int64 {
        guaranteedSafeCleanupItems.reduce(0) { $0 + $1.estimatedBytes }
    }

    func syncDefaultCleanupSelection() {
        selectedCleanupIDs = CleanupPlannerEngine.defaultSelectedIDs(
            from: activeCleanupCandidates,
            protectedPaths: Set(settings.protectedPaths),
            ignoredIDs: Set(settings.ignoredRecommendationIDs)
        )
    }

    func toggleCleanupSelection(_ id: String) {
        if selectedCleanupIDs.contains(id) {
            selectedCleanupIDs.remove(id)
        } else {
            selectedCleanupIDs.insert(id)
        }
    }

    /// Moves ONLY explicitly checked, non-protected items to macOS Trash after explicit NSAlert confirmation,
    /// with live progress bar and real before/after free-space measurement.
    func moveSelectedCleanupItemsToTrash() {
        guard !settings.demoMode else {
            statusToast = lang == .ar ? "التنفيذ معطّل في الوضع التجريبي." : "Cleanup execution is disabled in Demo Mode."
            return
        }
        guard !isCleaning else { return }
        let prot = Set(settings.protectedPaths.map(ScanPolicy.normalizePath).filter { !$0.isEmpty })
        let targets = activeCleanupCandidates.filter { item in
            guard selectedCleanupIDs.contains(item.id), !item.isHistorical else { return false }
            let p = ScanPolicy.normalizePath(item.path)
            guard !p.isEmpty, fm.fileExists(atPath: p) else { return false }
            return SafeDeletionEngine.validateDeletable(path: p, protectedPaths: prot).allowed
        }
        guard !targets.isEmpty else {
            statusToast = lang == .ar ? "لم يتم تحديد أي عناصر صالحة للنقل." : "No valid items selected."
            return
        }
        let totalBytes = targets.reduce(Int64(0)) { $0 + $1.estimatedBytes }
        let formattedTotal = StorageUnits.format(totalBytes, system: settings.unitSystem, decimals: 1)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = lang == .ar
            ? "تنظيف \(targets.count) عناصر (\(formattedTotal)) ونقلها لسلة المهملات؟"
            : "Clean \(targets.count) item(s) (\(formattedTotal)) to Trash?"
        let names = targets.prefix(8).map { "• \($0.title)\n  \($0.path)" }.joined(separator: "\n")
        alert.informativeText = lang == .ar
            ? "\(names)\n\nسيتم نقل العناصر المحددة فقط إلى سلة المهملات (قابلة للاسترجاع) وقياس المساحة المحرّرة فورًا."
            : "\(names)\n\nOnly the checked items will be moved to macOS Trash (recoverable), followed by live free-space verification."
        alert.addButton(withTitle: lang == .ar ? "إلغاء" : "Cancel")
        alert.addButton(withTitle: lang == .ar ? "Clean Selected (Trash)" : "Clean Selected")
        guard alert.runModal() == .alertSecondButtonReturn else { return }

        executeTrashJob(
            paths: targets.map(\.path),
            estimatedBytes: totalBytes,
            label: lang == .ar ? "جارٍ تنظيف الكاشات المحددة..." : "Cleaning selected items...",
            onCompleted: { movedSet in
                let movedIDs = Set(targets.filter { movedSet.contains(ScanPolicy.normalizePath($0.path)) }.map(\.id))
                self.selectedCleanupIDs.subtract(movedIDs)
                if !movedIDs.isEmpty {
                    if let idx = self.realSnapshots.indices.last {
                        self.realSnapshots[idx].cleanupCandidates.removeAll { movedIDs.contains($0.id) }
                        self.persistRealSnapshots()
                    }
                    if var oneShot = self.realSession.oneShotSnapshot {
                        oneShot.cleanupCandidates.removeAll { movedIDs.contains($0.id) }
                        self.realSession.oneShotSnapshot = oneShot
                    }
                }
            }
        )
    }

    /// Moves a single user-selected file or folder (from Storage Explorer / Large Files) to macOS Trash after explicit confirmation.
    func trashSingleItem(path rawPath: String, displayName: String, estimatedBytes: Int64 = 0, onSuccess: (() -> Void)? = nil) {
        guard !settings.demoMode else {
            statusToast = lang == .ar ? "الحذف معطّل في الوضع التجريبي." : "Deletion is disabled in Demo Mode."
            return
        }
        let norm = ScanPolicy.normalizePath(rawPath)
        let check = SafeDeletionEngine.validateDeletable(path: norm, protectedPaths: Set(settings.protectedPaths))
        guard check.allowed else {
            errorBanner = lang == .ar ? "هذا المسار محمي ولا يمكن حذفه: \(check.reason)" : "Protected path blocked: \(check.reason)"
            return
        }
        let szLabel = estimatedBytes > 0 ? " (\(StorageUnits.format(estimatedBytes, system: settings.unitSystem, decimals: 1)))" : ""
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = lang == .ar
            ? "نقل «\(displayName)»\(szLabel) إلى سلة المهملات؟"
            : "Move \"\(displayName)\"\(szLabel) to Trash?"
        alert.informativeText = lang == .ar
            ? "\(norm)\n\nيمكنك استرجاع الملف أو المجلد لاحقًا من سلة المهملات."
            : "\(norm)\n\nYou can restore this item later from macOS Trash."
        alert.addButton(withTitle: lang == .ar ? "إلغاء" : "Cancel")
        alert.addButton(withTitle: lang == .ar ? "نقل لسلة المهملات" : "Move to Trash")
        guard alert.runModal() == .alertSecondButtonReturn else { return }

        executeTrashJob(
            paths: [norm],
            estimatedBytes: estimatedBytes,
            label: lang == .ar ? "جارٍ النقل إلى سلة المهملات..." : "Moving item to Trash...",
            onCompleted: { movedSet in
                if movedSet.contains(norm) {
                    if let idx = self.realSnapshots.indices.last {
                        self.realSnapshots[idx].largeFiles.removeAll { ScanPolicy.normalizePath($0.path) == norm }
                        self.persistRealSnapshots()
                    }
                    onSuccess?()
                }
            }
        )
    }

    /// Keeps the first copy of a SHA-256 duplicate group and moves all extra copies to macOS Trash after explicit confirmation.
    func trashDuplicateExtras(in group: DuplicateGroup) {
        guard !settings.demoMode, group.filePaths.count > 1 else { return }
        let kept = group.filePaths[0]
        let extras = Array(group.filePaths.dropFirst())
        let reclaimText = StorageUnits.format(group.apparentReclaimableBytes, system: settings.unitSystem, decimals: 1)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = lang == .ar
            ? "نقل \(extras.count) نسخة مكررة (~\(reclaimText)) إلى سلة المهملات؟"
            : "Move \(extras.count) duplicate copy(ies) (~\(reclaimText)) to Trash?"
        alert.informativeText = lang == .ar
            ? "سيتم الاحتفاظ بهذه النسخة:\n• \(kept)\n\nونقل النسخ الأخرى لسلة المهملات."
            : "Keeping:\n• \(kept)\n\nMoving the extra duplicate copies to macOS Trash."
        alert.addButton(withTitle: lang == .ar ? "إلغاء" : "Cancel")
        alert.addButton(withTitle: lang == .ar ? "نقل المكررات للـ Trash" : "Trash Duplicates")
        guard alert.runModal() == .alertSecondButtonReturn else { return }

        executeTrashJob(
            paths: extras,
            estimatedBytes: group.apparentReclaimableBytes,
            label: lang == .ar ? "جارٍ نقل النسخ المكررة..." : "Moving duplicate copies to Trash...",
            onCompleted: { movedSet in
                if let gIdx = self.realSession.duplicateGroups.firstIndex(where: { $0.id == group.id }) {
                    let remaining = self.realSession.duplicateGroups[gIdx].filePaths.filter { !movedSet.contains(ScanPolicy.normalizePath($0)) }
                    if remaining.count <= 1 {
                        self.realSession.duplicateGroups.remove(at: gIdx)
                    } else {
                        self.realSession.duplicateGroups[gIdx].filePaths = remaining
                    }
                }
            }
        )
    }

    /// Separate explicit Empty Trash action with permanent-deletion warning.
    func emptyTrashWithConfirmation() {
        guard !settings.demoMode else {
            statusToast = lang == .ar ? "معطّل في الوضع التجريبي." : "Disabled in Demo Mode."
            return
        }
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = lang == .ar ? "إفراغ سلة المهملات نهائيًا؟" : "Empty macOS Trash Permanently?"
        alert.informativeText = lang == .ar
            ? "سيتم حذف محتويات سلة المهملات نهائيًا ولا يمكن التراجع عن هذا الإجراء."
            : "Items currently in your Trash will be permanently removed. This cannot be undone."
        alert.addButton(withTitle: lang == .ar ? "إلغاء" : "Cancel")
        alert.addButton(withTitle: lang == .ar ? "إفراغ السلة نهائيًا" : "Empty Trash")
        guard alert.runModal() == .alertSecondButtonReturn else { return }

        let volPath = settings.selectedVolumePath
        let beforeFree = VolumeAccountingEngine.quickCapacity(volumePath: volPath)?.freeBytes ?? 0
        isCleaning = true
        cleanProgress = 0.25
        cleanStage = lang == .ar ? "جارٍ إفراغ سلة المهملات..." : "Emptying macOS Trash..."
        Task.detached(priority: .userInitiated) {
            let res = SafeDeletionEngine.emptyUserTrash()
            let afterFree = VolumeAccountingEngine.quickCapacity(volumePath: volPath)?.freeBytes ?? beforeFree
            let freed = max(0, afterFree - beforeFree)
            await MainActor.run {
                self.cleanProgress = 1.0
                self.isCleaning = false
                self.cleanStage = ""
                let freedStr = StorageUnits.format(freed, system: self.settings.unitSystem, decimals: 1)
                self.lastCleanSummary = self.lang == .ar
                    ? "تم إفراغ \(res.removedCount) عنصر من السلة • تم تحرير \(freedStr) فعليًا."
                    : "Emptied \(res.removedCount) item(s) • Freed \(freedStr)."
                self.statusToast = self.lastCleanSummary
                self.refreshLiveVolumeAccounting()
            }
        }
    }

    private func executeTrashJob(
        paths: [String],
        estimatedBytes: Int64,
        label: String,
        onCompleted: @escaping (Set<String>) -> Void
    ) {
        let protected = Set(settings.protectedPaths)
        let volPath = settings.selectedVolumePath
        let beforeFree = VolumeAccountingEngine.quickCapacity(volumePath: volPath)?.freeBytes ?? 0

        isCleaning = true
        cleanProgress = 0.05
        cleanStage = label
        errorBanner = nil

        Task.detached(priority: .userInitiated) {
            let outcome = SafeDeletionEngine.trashPaths(paths, protectedPaths: protected) { idx, total, path in
                let prog = total > 0 ? Double(idx) / Double(total) : 1.0
                let name = URL(fileURLWithPath: path).lastPathComponent
                Task { @MainActor in
                    self.cleanProgress = prog
                    self.cleanStage = "\(label) (\(name))"
                }
            }
            let afterFree = VolumeAccountingEngine.quickCapacity(volumePath: volPath)?.freeBytes ?? beforeFree
            let actualDelta = max(0, afterFree - beforeFree)
            let movedSet = Set(outcome.movedPaths.map(ScanPolicy.normalizePath))

            await MainActor.run {
                self.cleanProgress = 1.0
                self.isCleaning = false
                self.cleanStage = ""
                onCompleted(movedSet)
                self.refreshLiveVolumeAccounting()

                let estText = StorageUnits.format(estimatedBytes, system: self.settings.unitSystem, decimals: 1)
                let deltaText = StorageUnits.format(actualDelta, system: self.settings.unitSystem, decimals: 1)
                if outcome.movedPaths.isEmpty && (!outcome.blockedPaths.isEmpty || !outcome.failedPaths.isEmpty) {
                    self.errorBanner = self.lang == .ar
                        ? "تعذّر نقل العناصر: \(outcome.blockedPaths.count) محمي، \(outcome.failedPaths.count) فشل."
                        : "Nothing moved: \(outcome.blockedPaths.count) protected, \(outcome.failedPaths.count) failed."
                } else {
                    let msg = self.lang == .ar
                        ? "تم نقل \(outcome.movedPaths.count) عنصر لسلة المهملات (\(estText) — التغير الفعلي: +\(deltaText)). أفرغ السلة لتحرير المساحة نهائيًا."
                        : "Moved \(outcome.movedPaths.count) item(s) to Trash (\(estText) — free delta: +\(deltaText)). Empty Trash to reclaim permanently."
                    self.lastCleanSummary = msg
                    self.statusToast = msg
                }
            }
        }
    }

    // MARK: - Smart One-Click Clean (Overview)

    func triggerSmartOneClickClean() {
        if settings.demoMode {
            selectedSection = .cleanupPlanner
            return
        }
        syncDefaultCleanupSelection()
        if guaranteedSafeCleanupItems.isEmpty {
            runScan(fullDepth: false)
        } else {
            selectedSection = .cleanupPlanner
            moveSelectedCleanupItemsToTrash()
        }
    }

    // MARK: - App Uninstaller (v5.0.0)

    func scanInstalledApps() {
        if settings.demoMode {
            installedApps = DemoData.demoInstalledApps()
            return
        }
        guard !isScanningApps else { return }
        isScanningApps = true
        Task.detached(priority: .userInitiated) {
            let found = AppUninstallerDetector.scanInstalledApps()
            await MainActor.run {
                self.installedApps = found
                self.isScanningApps = false
            }
        }
    }

    func uninstallApp(_ app: InstalledAppReport, includeLeftovers: Bool) {
        guard !settings.demoMode else {
            statusToast = lang == .ar ? "الإزالة معطّلة في الوضع التجريبي." : "Uninstall is disabled in Demo Mode."
            return
        }
        if app.isRunning {
            errorBanner = lang == .ar
                ? "أغلق «\(app.name)» أولًا قبل نقله إلى سلة المهملات."
                : "Quit \"\(app.name)\" first before uninstalling."
            return
        }
        var targets = [app.bundlePath]
        if includeLeftovers {
            targets.append(contentsOf: app.leftovers.map(\.path))
        }
        let total = includeLeftovers ? app.totalSizeBytes : app.appSizeBytes
        let szText = StorageUnits.format(total, system: settings.unitSystem, decimals: 1)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = lang == .ar
            ? "إزالة «\(app.name)»\(includeLeftovers ? " وبقاياه" : "") (\(szText))؟"
            : "Uninstall \"\(app.name)\"\(includeLeftovers ? " & leftovers" : "") (\(szText))?"
        alert.informativeText = lang == .ar
            ? "سيتم نقل \(targets.count) عنصر إلى سلة المهملات (قابل للاسترجاع)."
            : "Moving \(targets.count) item(s) to macOS Trash (recoverable)."
        alert.addButton(withTitle: lang == .ar ? "إلغاء" : "Cancel")
        alert.addButton(withTitle: lang == .ar ? "نقل لسلة المهملات" : "Move to Trash")
        guard alert.runModal() == .alertSecondButtonReturn else { return }

        executeTrashJob(
            paths: targets,
            estimatedBytes: total,
            label: lang == .ar ? "جارٍ إزالة \(app.name) وبقاياه..." : "Removing \(app.name) & leftovers...",
            onCompleted: { movedSet in
                if movedSet.contains(ScanPolicy.normalizePath(app.bundlePath)) {
                    self.installedApps.removeAll { $0.id == app.id }
                }
            }
        )
    }

    // MARK: - Startup & Background Items (v5.0.0)

    func scanStartupItems() {
        if settings.demoMode {
            startupItems = DemoData.demoStartupItems()
            return
        }
        guard !isScanningStartup else { return }
        isScanningStartup = true
        Task.detached(priority: .utility) {
            let found = StartupItemsDetector.scan()
            await MainActor.run {
                self.startupItems = found
                self.isScanningStartup = false
            }
        }
    }

    func toggleStartupItem(_ item: StartupItemReport) {
        guard !settings.demoMode else { return }
        switch StartupItemsDetector.toggleUserAgent(item) {
        case .success:
            statusToast = item.isEnabled
                ? (lang == .ar ? "تم تعطيل \(item.label)." : "Disabled \(item.label).")
                : (lang == .ar ? "تم تفعيل \(item.label)." : "Enabled \(item.label).")
            scanStartupItems()
        case .failure(let err):
            errorBanner = err.localizedDescription
        }
    }

    func trashStartupItem(_ item: StartupItemReport) {
        guard item.scope == "user" else { return }
        trashSingleItem(path: item.plistPath, displayName: item.label) {
            self.scanStartupItems()
        }
    }
    var explorerStack: [ExplorerNode] {
        get { settings.demoMode ? demoSession.explorerStack : realSession.explorerStack }
        set {
            if settings.demoMode { demoSession.explorerStack = newValue }
            else { realSession.explorerStack = newValue }
        }
    }

    var selectedExplorerNodeID: String? {
        get { settings.demoMode ? demoSession.selectedExplorerNodeID : realSession.selectedExplorerNodeID }
        set {
            if settings.demoMode { demoSession.selectedExplorerNodeID = newValue }
            else { realSession.selectedExplorerNodeID = newValue }
        }
    }

    var explorerSearchQuery: String {
        get { settings.demoMode ? demoSession.explorerSearchQuery : realSession.explorerSearchQuery }
        set {
            if settings.demoMode { demoSession.explorerSearchQuery = newValue }
            else { realSession.explorerSearchQuery = newValue }
        }
    }

    var explorerSortOrder: ExplorerSortOrder {
        get { settings.demoMode ? demoSession.explorerSortOrder : realSession.explorerSortOrder }
        set {
            if settings.demoMode { demoSession.explorerSortOrder = newValue }
            else { realSession.explorerSortOrder = newValue }
        }
    }

    var duplicateGroups: [DuplicateGroup] {
        get { settings.demoMode ? demoSession.duplicateGroups : realSession.duplicateGroups }
        set {
            if settings.demoMode { demoSession.duplicateGroups = newValue }
            else { realSession.duplicateGroups = newValue }
        }
    }

    var activeSnapshots: [SpaceSnapshot] {
        settings.demoMode ? demoSnapshots : realSnapshots
    }

    var currentSnapshot: SpaceSnapshot? {
        if !settings.demoMode, let oneShot = realSession.oneShotSnapshot {
            return oneShot
        }
        return activeSnapshots.sorted { $0.timestamp < $1.timestamp }.last
    }

    var lastFullSnapshot: SpaceSnapshot? {
        activeSnapshots.filter { $0.scanKind == .full }.sorted { $0.timestamp < $1.timestamp }.last
    }

    var lang: AppLanguage { settings.language.resolved }
    var effectiveLanguage: AppLanguage { settings.language.resolved }

    /// Switches language asynchronously with animations disabled to prevent
    /// re-entrant AppKit constraint crashes when flipping RTL <-> LTR.
    func setLanguage(_ newLanguage: AppLanguage) {
        guard settings.language != newLanguage else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) {
                self.settings.language = newLanguage
            }
        }
    }
    var shouldReduceMotion: Bool {
        settings.reduceMotionOverride || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    var activeFreeBytes: Int64? {
        if settings.demoMode { return currentSnapshot?.accounting.freeUnallocatedBytes }
        return menuBarFreeBytes ?? liveVolumeAccounting?.freeUnallocatedBytes ?? currentSnapshot?.accounting.freeUnallocatedBytes
    }

    var activeAccounting: APFSAccounting? {
        if settings.demoMode { return currentSnapshot?.accounting }
        return currentSnapshot?.accounting ?? liveVolumeAccounting
    }

    var currentHealth: HealthLevel {
        guard let free = activeFreeBytes else { return .monitor }
        return settings.thresholds.classify(freeBytes: free, system: settings.unitSystem)
    }

    var menuBarLabelText: String {
        switch settings.menuBarMode {
        case .hidden, .iconOnly: return ""
        case .iconAndFree:
            guard let free = activeFreeBytes else { return "" }
            return StorageUnits.format(free, system: settings.unitSystem, decimals: 1)
        case .iconAndPct:
            if settings.demoMode, let acc = currentSnapshot?.accounting {
                return "\(acc.selectedUsedPercentOfContainer)%"
            }
            if let frac = menuBarUsedFraction {
                return "\(Int((frac * 100.0).rounded()))%"
            }
            guard let acc = activeAccounting else { return "" }
            return "\(acc.selectedUsedPercentOfContainer)%"
        }
    }

    // MARK: - Explicit Mode Switching (Cancels active work, bumps sessionEpoch, isolates state!)

    func setDemoMode(_ enabled: Bool) {
        if settings.demoMode == enabled { return }
        settings.demoMode = enabled
    }

    func switchToRealModeAndScan(fullDepth: Bool = false) {
        demoModeScanPrompt = nil
        if settings.demoMode {
            setDemoMode(false)
        }
        runScan(fullDepth: fullDepth)
    }

    func switchToRealModeAndAnalyzeFolder(preselectedURL: URL? = nil) {
        demoModeScanPrompt = nil
        if settings.demoMode {
            setDemoMode(false)
        }
        analyzeSingleFolderOneShot(preselectedURL: preselectedURL)
    }

    private func handleModeSwitch(toDemo: Bool) {
        sessionEpoch &+= 1
        cancelScans(quiet: true)
        statusToast = nil
        errorBanner = nil
        demoModeScanPrompt = nil
        realSession.resetTransient()
        demoSession.resetTransient()
        if toDemo {
            demoSession.duplicateGroups = DemoData.demoDuplicates()
            installedApps = DemoData.demoInstalledApps()
            startupItems = DemoData.demoStartupItems()
        } else {
            installedApps = []
            startupItems = []
            refreshLiveVolumeAccounting()
        }
        syncDefaultCleanupSelection()
        configureMonitorTimer()
    }

    // MARK: - Persistence & Safe V2 Migration

    private var settingsURL: URL { appSupportDir.appendingPathComponent("settings.json") }
    private var snapshotsURL: URL { appSupportDir.appendingPathComponent("snapshots.json") }

    private func loadSettingsWithV2Migration() {
        suppressSave = true
        defer { suppressSave = false }
        if let data = try? Data(contentsOf: settingsURL),
           var decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            // Always launch in Real Mode; Demo Mode is opt-in per session (or via --render-demo-qa).
            decoded.demoMode = false
            // Populate sensible default roots when empty so first Quick Scan returns rich real data.
            if decoded.scanRoots.isEmpty {
                decoded.scanRoots = AppSettings.defaultScanRoots()
            }
            if decoded.workspaceRoots.isEmpty {
                decoded.workspaceRoots = AppSettings.defaultWorkspaceRoots()
            }
            settings = decoded
            return
        }
        let ud = UserDefaults.standard
        var migrated = AppSettings()
        // Always default fresh installs to system language (follows Locale.preferredLanguages).
        migrated.language = .system
        migrated.scanRoots = AppSettings.defaultScanRoots()
        migrated.workspaceRoots = AppSettings.defaultWorkspaceRoots()
        if let a = ud.string(forKey: "sm.appearance") {
            migrated.appearance = AppearanceMode(rawValue: a) ?? .system
        }
        if let u = ud.string(forKey: "sm.unit") {
            migrated.unitSystem = (u == "gb") ? .decimal : .binary
        }
        migrated.demoMode = false
        migrated.reduceMotionOverride = ud.bool(forKey: "sm.reduceMotion")
        migrated.launchAtLogin = false
        migrated.alertsEnabled = false
        migrated.autoLightMonitor = false
        migrated.onboardingCompleted = false
        settings = migrated
    }

    func saveSettings() {
        // Never persist demoMode = true across app restarts so users always land in Real Mode.
        var toSave = settings
        toSave.demoMode = false
        guard let data = try? JSONEncoder().encode(toSave) else { return }
        atomicWrite(data: data, to: settingsURL)
    }

    private func loadRealSnapshots() {
        guard let data = try? Data(contentsOf: snapshotsURL),
              let decoded = try? JSONDecoder().decode([SpaceSnapshot].self, from: data) else {
            realSnapshots = []
            return
        }
        realSnapshots = Array(decoded.filter { !$0.isDemo }.suffix(settings.historyRetention))
    }

    private func persistRealSnapshots() {
        let trimmed = Array(realSnapshots.filter { !$0.isDemo }.suffix(settings.historyRetention))
        realSnapshots = trimmed
        guard let data = try? JSONEncoder().encode(trimmed) else { return }
        atomicWrite(data: data, to: snapshotsURL)
    }

    func clearRealHistory() {
        realSnapshots = []
        realSession.oneShotSnapshot = nil
        realSession.resetTransient()
        try? fm.removeItem(at: snapshotsURL)
        statusToast = lang == .ar ? "تم مسح السجل المحلي." : "Local history cleared."
    }

    private func atomicWrite(data: Data, to url: URL) {
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    func refreshVolumes() {
        availableVolumes = VolumeAccountingEngine.availableVolumes()
    }

    /// Lightweight real APFS volume reading on launch or mode switch (never saves a fake snapshot to history).
    func refreshLiveVolumeAccounting() {
        guard !settings.demoMode else { return }
        let volPath = settings.selectedVolumePath
        let epoch = sessionEpoch
        // Immediate fast statfs update so Menu Bar & Overview numbers appear right away
        if let cap = VolumeAccountingEngine.quickCapacity(volumePath: volPath) {
            self.menuBarFreeBytes = cap.freeBytes
            self.menuBarUsedFraction = cap.usedFraction
            self.lastMenuBarCheckAt = Date()
        }
        Task.detached(priority: .userInitiated) {
            let acc = VolumeAccountingEngine.inspect(volumePath: volPath)
            await MainActor.run {
                guard self.sessionEpoch == epoch, !self.settings.demoMode else { return }
                guard acc.containerCeilingBytes > 0 else { return }
                self.liveVolumeAccounting = acc
                self.menuBarFreeBytes = acc.freeUnallocatedBytes
                self.menuBarUsedFraction = acc.usedFractionOfContainer
                self.lastMenuBarCheckAt = Date()
            }
        }
    }

    /// Independent lightweight capacity refresh for Menu Bar (never writes a fake folder snapshot).
    func refreshMenuBarCapacity() {
        guard !settings.demoMode else { return }
        let volPath = settings.selectedVolumePath
        let epoch = sessionEpoch
        Task.detached(priority: .utility) {
            guard let cap = VolumeAccountingEngine.quickCapacity(volumePath: volPath) else { return }
            await MainActor.run {
                guard self.sessionEpoch == epoch, !self.settings.demoMode else { return }
                self.menuBarFreeBytes = cap.freeBytes
                self.menuBarUsedFraction = cap.usedFraction
                self.lastMenuBarCheckAt = Date()
                self.maybeAlert(freeBytes: cap.freeBytes)
            }
        }
    }

    // MARK: - Folder & Exclusion Management

    func chooseFolderToAdd(asWorkspace: Bool) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = lang == .ar ? "اختيار مجلد" : "Select Folder"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let norm = ScanPolicy.normalizePath(url.path)
        if asWorkspace {
            if !settings.workspaceRoots.contains(norm) { settings.workspaceRoots.append(norm) }
        } else {
            if !settings.scanRoots.contains(norm) { settings.scanRoots.append(norm) }
        }
    }

    func chooseExcludedFolderToAdd() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = lang == .ar ? "استبعاد مجلد" : "Exclude Folder"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        addExcludedPath(url.path)
    }

    func removeScanRoot(_ path: String) {
        settings.scanRoots.removeAll { ScanPolicy.normalizePath($0) == ScanPolicy.normalizePath(path) }
    }

    func removeWorkspaceRoot(_ path: String) {
        settings.workspaceRoots.removeAll { ScanPolicy.normalizePath($0) == ScanPolicy.normalizePath(path) }
    }

    func addExcludedPath(_ path: String) {
        let norm = ScanPolicy.normalizePath(path)
        if !settings.excludedPaths.contains(norm) { settings.excludedPaths.append(norm) }
    }

    func removeExcludedPath(_ path: String) {
        settings.excludedPaths.removeAll { ScanPolicy.normalizePath($0) == ScanPolicy.normalizePath(path) }
    }

    func toggleIgnoreGrowthPath(_ path: String) {
        let norm = ScanPolicy.normalizePath(path)
        if settings.ignoredGrowthPaths.contains(norm) {
            settings.ignoredGrowthPaths.removeAll { $0 == norm }
        } else {
            settings.ignoredGrowthPaths.append(norm)
        }
    }

    /// Analyze Folder: cancel starts ZERO scan; selection runs one-shot scan on THAT folder ONLY (does NOT mutate scanRoots!).
    func analyzeSingleFolderOneShot(preselectedURL: URL? = nil) {
        let chosen: URL
        if let p = preselectedURL {
            chosen = p
        } else {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.allowsMultipleSelection = false
            panel.prompt = lang == .ar ? "تحليل هذا المجلد" : "Analyze Folder"
            guard panel.runModal() == .OK, let url = panel.url else {
                // Cancelled: start ZERO scan!
                return
            }
            chosen = url
        }
        if settings.demoMode {
            statusToast = nil
            demoModeScanPrompt = .analyzeFolder
            return
        }
        let target = ScanPolicy.normalizePath(chosen.path)
        executeScan(
            kind: .singleFolder,
            roots: [URL(fileURLWithPath: target)],
            persistToHistory: false,
            isOneShot: true
        )
    }

    func importLegacyHistoryJSON() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            if let imported = try? JSONDecoder().decode([SpaceSnapshot].self, from: data) {
                let valid = imported.filter { !$0.isDemo }
                realSnapshots.append(contentsOf: valid)
                persistRealSnapshots()
                statusToast = lang == .ar ? "تم استيراد \(valid.count) لقطة." : "Imported \(valid.count) snapshots."
            } else {
                errorBanner = lang == .ar ? "تنسيق الملف غير مدعوم." : "Unsupported snapshot JSON format."
            }
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    // MARK: - Native Pure-Swift Scanning (Session-Epoch Guarded, Policy-Unified, Depth/Limit Bounded)

    func runScan(fullDepth: Bool) {
        if settings.demoMode {
            statusToast = nil
            demoModeScanPrompt = fullDepth ? .fullScan : .quickScan
            return
        }
        demoModeScanPrompt = nil
        dismissedFDABanner = false
        let configuredRoots = settings.scanRoots.map { ScanPolicy.normalizePath($0) }.filter { fm.fileExists(atPath: $0) }
        let effectiveRoots = configuredRoots.isEmpty ? AppSettings.defaultScanRoots() : configuredRoots
        if settings.scanRoots.isEmpty && !effectiveRoots.isEmpty {
            settings.scanRoots = effectiveRoots
        }
        let roots = effectiveRoots.map { URL(fileURLWithPath: $0) }
        realSession.oneShotSnapshot = nil
        executeScan(
            kind: fullDepth ? .full : .quick,
            roots: roots,
            persistToHistory: true,
            isOneShot: false
        )
    }

    func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    private func executeScan(kind: ScanKind, roots: [URL], persistToHistory: Bool, isOneShot: Bool) {
        guard !isScanning else { return }
        errorBanner = nil
        statusToast = nil
        scanJustCompleted = false
        liveScannedFiles = 0
        liveScannedBytes = 0
        liveCurrentFolder = roots.first?.lastPathComponent ?? (lang == .ar ? "حاوية APFS" : "APFS Container")
        isScanning = true
        scanStage = lang == .ar ? "جارٍ قراءة سعة القرص وAPFS..." : "Reading volume & APFS accounting..."

        let scanStartedAt = CFAbsoluteTimeGetCurrent()
        let token = ScanToken()
        scanToken = token
        let epoch = sessionEpoch

        let volumePath = settings.selectedVolumePath
        let rawWS = settings.workspaceRoots.map { ScanPolicy.normalizePath($0) }.filter { fm.fileExists(atPath: $0) }
        let effectiveWS = rawWS.isEmpty ? AppSettings.defaultWorkspaceRoots() : rawWS
        let wsRoots = effectiveWS.map { URL(fileURLWithPath: $0) }
        let excludedList = settings.excludedPaths.map(ScanPolicy.normalizePath).sorted()
        let policy = ScanPolicy(excludedPaths: Set(excludedList))
        let largeMin = settings.largeFileThresholdBytes
        let devMode = settings.developerMode && settings.includeDevDiscovery && !isOneShot
        let maxDepth = (kind == .full) ? 3 : 2
        let fileLimit = settings.fileLimitPerDir
        let watchSiblings = settings.watchSiblingCopiesAlert
        let normalizedRootPaths = roots.map { ScanPolicy.normalizePath($0.path) }.sorted()
        let scopeID = StableID.of((normalizedRootPaths + [volumePath, kind.rawValue] + excludedList).joined(separator: "|"), length: 16)

        Task.detached(priority: .userInitiated) {
            let accounting = VolumeAccountingEngine.inspect(volumePath: volumePath)
            guard !token.isCancelled else {
                await MainActor.run {
                    if self.sessionEpoch == epoch { self.finishScan(cancelled: true) }
                }
                return
            }
            await MainActor.run {
                if self.sessionEpoch == epoch {
                    self.scanStage = self.lang == .ar ? "جارٍ فحص المجلدات المختارة..." : "Scanning selected folders..."
                }
            }

            let scanRes = NativeScannerEngine.scanMultipleRoots(
                roots: roots,
                maxDepth: maxDepth,
                fileLimitPerDir: fileLimit,
                policy: policy,
                token: token,
                onProgress: { update in
                    Task { @MainActor in
                        guard self.sessionEpoch == epoch, self.isScanning else { return }
                        self.liveScannedFiles = update.filesScanned
                        self.liveScannedBytes = update.bytesScanned
                        self.liveCurrentFolder = update.currentFolder
                    }
                }
            )
            let largeFiles = DuplicateAndLargeFileEngine.scanLargeFiles(
                roots: roots,
                minBytes: largeMin,
                policy: policy,
                timeoutSeconds: (kind == .full) ? 45 : 18,
                token: token
            )

            await MainActor.run {
                if self.sessionEpoch == epoch {
                    self.scanStage = self.lang == .ar ? "جارٍ اكتشاف أدوات التطوير والذكاء الاصطناعي..." : "Detecting dev & AI tools..."
                }
            }

            let aiTools = devMode ? AIToolsDetector.detectAll(policy: policy, fileLimitPerDir: 8_000, token: token) : []
            let projRes = devMode
                ? ProjectInspector.scanWorkspaceRoots(wsRoots, policy: policy, token: token)
                : (projects: [ProjectReport](), loose: [String](), broken: [String](), looseSuggestions: [LooseFileSuggestion]())
            let devTools = devMode ? DevToolsDetector.detectAll() : []
            let services = devMode ? LocalServicesDetector.detectAll() : []

            // Dynamic cleanup candidates using STABLE IDs (no hashValue!)
            // 1. Verified 100% safe regenerable caches (auto-checked ONLY when related process is idle!)
            var candidates: [CleanupPlanItem] = SafeCacheDetector.detectAll(policy: policy, token: token)
            let now = Date()
            // 2. AI tool caches/models (always Review Required — NEVER auto-checked!)
            for tool in aiTools where tool.downloadableBytes > 50_000_000 {
                candidates.append(CleanupPlanItem(
                    id: "ai-\(StableID.of(tool.id, length: 12))",
                    title: "\(tool.name) caches / models",
                    path: tool.managedDirs.first ?? "",
                    estimatedBytes: tool.downloadableBytes,
                    category: "AI Tools",
                    risk: .requiresVerification,
                    reason: tool.reviewNote,
                    reproducibility: "Caches/weights may be re-downloadable; settings & history are excluded from this estimate.",
                    dependencies: tool.name,
                    officialMethod: "Manage through \(tool.name) settings or CLI.",
                    recoveryNote: "User data (\(tool.userDataBytes) B) is protected and NOT included.",
                    lastMeasured: now
                ))
            }
            for lf in largeFiles.prefix(8) {
                candidates.append(CleanupPlanItem(
                    id: "lf-\(StableID.of(lf.path, length: 12))",
                    title: lf.name,
                    path: lf.path,
                    estimatedBytes: lf.allocatedBytes,
                    category: lf.fileType.capitalized,
                    risk: .requiresVerification,
                    reason: "Large file discovered in your selected scan folder.",
                    reproducibility: "Unknown — verify before removing",
                    dependencies: "Manual review required",
                    officialMethod: "Reveal in Finder and review manually.",
                    recoveryNote: "Original file; not recoverable once deleted.",
                    lastMeasured: now
                ))
            }

            guard !token.isCancelled else {
                await MainActor.run {
                    if self.sessionEpoch == epoch { self.finishScan(cancelled: true) }
                }
                return
            }

            let osVer = ProcessInfo.processInfo.operatingSystemVersionString
            let devName = Host.current().localizedName ?? "Mac"
            let coverageText: String
            if roots.isEmpty {
                coverageText = "Volume accounting measured. Select folders to analyze detailed categories."
            } else if scanRes.coveragePartial {
                coverageText = "Partial coverage: \(roots.count) folder(s), \(scanRes.permissionDeniedCount) restricted, \(scanRes.errorsCount) read error(s)."
            } else {
                coverageText = "Measured \(roots.count) user-selected folder(s); \(scanRes.totalUniqueFiles) unique files; iCloud placeholders skipped."
            }

            let snap = SpaceSnapshot(
                id: "snap-\(UUID().uuidString.prefix(8))",
                timestamp: now,
                scanScopeID: scopeID,
                scanRoots: normalizedRootPaths,
                deviceDisplayName: devName,
                osVersion: osVer,
                accounting: accounting,
                categoryBytes: scanRes.categoryBytes,
                dirSizes: scanRes.dirSizes,
                explorerRoots: scanRes.roots,
                largeFiles: largeFiles,
                aiTools: aiTools,
                projects: projRes.projects,
                looseRootFiles: projRes.loose,
                brokenReferences: projRes.broken,
                devTools: devTools,
                services: services,
                cleanupCandidates: candidates,
                isDemo: false,
                updateActive: Self.detectOSUpdateActive(),
                coverageNote: coverageText,
                permissionDeniedCount: scanRes.permissionDeniedCount,
                skippedCloudCount: scanRes.skippedCloudCount,
                scanKind: kind,
                maxDepth: maxDepth,
                fileLimitPerDir: fileLimit,
                volumeID: accounting.containerReference,
                workspaceRoots: wsRoots.map { ScanPolicy.normalizePath($0.path) }.sorted(),
                excludedPaths: excludedList,
                isOneShotFolderScan: isOneShot,
                coveragePartial: scanRes.coveragePartial,
                errorsCount: scanRes.errorsCount
            )

            let detectedSiblings = watchSiblings ? ProjectInspector.detectSiblingCopies(in: projRes.projects) : []

            guard !token.isCancelled else {
                await MainActor.run {
                    if self.sessionEpoch == epoch { self.finishScan(cancelled: true) }
                }
                return
            }

            // Ensure a crisp minimum visual scan sweep (~480ms) so fast scans feel responsive and clear.
            let elapsed = CFAbsoluteTimeGetCurrent() - scanStartedAt
            if elapsed < 0.48 {
                let remainingNs = UInt64((0.48 - elapsed) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: remainingNs)
            }

            await MainActor.run {
                guard self.sessionEpoch == epoch, !self.settings.demoMode else { return }
                self.liveScannedFiles = max(self.liveScannedFiles, scanRes.totalUniqueFiles)
                self.liveScannedBytes = max(self.liveScannedBytes, scanRes.totalAllocatedBytes)
                self.liveCurrentFolder = ""
                if isOneShot {
                    self.realSession.oneShotSnapshot = snap
                } else if persistToHistory {
                    self.realSnapshots.append(snap)
                    self.persistRealSnapshots()
                    self.realSession.lastScanID = snap.id
                }
                self.realSession.explorerStack = []
                self.realSession.selectedExplorerNodeID = nil
                self.liveVolumeAccounting = snap.accounting
                self.menuBarFreeBytes = snap.accounting.freeUnallocatedBytes
                self.menuBarUsedFraction = snap.accounting.usedFractionOfContainer
                self.lastMenuBarCheckAt = now
                if !detectedSiblings.isEmpty {
                    self.siblingAlertNames = detectedSiblings.map(\.name)
                } else {
                    self.siblingAlertNames = []
                }
                self.maybeAlert(freeBytes: snap.accounting.freeUnallocatedBytes)
                self.syncDefaultCleanupSelection()
                self.finishScan(cancelled: false)
            }
        }
    }

    func runDuplicateScan(rootsOverride: [URL]? = nil, policyOverride: ScanPolicy? = nil, minBytes: Int64 = 5 * 1_048_576, onFileOpenForHash: ((URL) -> Void)? = nil) {
        if settings.demoMode {
            demoSession.duplicateGroups = DemoData.demoDuplicates()
            return
        }
        guard !isScanningDuplicates else { return }
        let roots = rootsOverride ?? settings.scanRoots.map { URL(fileURLWithPath: ScanPolicy.normalizePath($0)) }
        guard !roots.isEmpty else {
            errorBanner = lang == .ar ? "اختر مجلدات للفحص أولًا من الإعدادات." : "Add scan folders in Settings first."
            return
        }
        let policy = policyOverride ?? ScanPolicy(excludedPaths: Set(settings.excludedPaths))
        let epoch = sessionEpoch
        isScanningDuplicates = true
        let token = ScanToken()
        dupToken = token
        Task.detached(priority: .utility) {
            let outcome = DuplicateAndLargeFileEngine.findDuplicatesDetailed(
                roots: roots,
                minBytes: minBytes,
                policy: policy,
                timeoutSeconds: 90,
                token: token,
                onFileOpenForHash: onFileOpenForHash
            )
            await MainActor.run {
                // Strictly ignore stale async results if Demo Mode was toggled mid-scan!
                guard self.sessionEpoch == epoch, !self.settings.demoMode else { return }
                self.realSession.duplicateGroups = outcome.groups
                self.isScanningDuplicates = false
                if outcome.timedOut {
                    self.statusToast = self.lang == .ar ? "انتهت مهلة فحص التكرار — النتائج جزئية." : "Duplicate scan timed out — partial results shown."
                }
            }
        }
    }

    func cancelScans(quiet: Bool = false) {
        scanToken?.cancel()
        dupToken?.cancel()
        isScanningDuplicates = false
        if isScanning && quiet {
            isScanning = false
            scanStage = ""
            scanToken = nil
        }
    }

    private func finishScan(cancelled: Bool) {
        isScanning = false
        scanStage = ""
        scanToken = nil
        if cancelled {
            scanJustCompleted = false
            statusToast = lang == .ar ? "تم إلغاء الفحص." : "Scan cancelled."
        } else {
            scanJustCompleted = true
            scanCompletionToken &+= 1
            statusToast = lang == .ar ? "اكتمل الفحص بنجاح." : "Scan completed."
            let epoch = sessionEpoch
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_350_000_000)
                if self.sessionEpoch == epoch && !self.isScanning {
                    self.scanJustCompleted = false
                }
            }
        }
    }

    private nonisolated static func detectOSUpdateActive() -> Bool {
        let out = VolumeAccountingEngine.runCommandData("/bin/ps", ["-axo", "comm"], timeout: 4.0)
            .flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return out.contains("StreamingUnzipService") || out.contains("InstallAssistant") || out.contains("osinstallersetupd")
    }

    // MARK: - Optional Monitoring, Login, Alerts (ALL OFF by default)

    func configureMonitorTimer() {
        monitorTimer?.invalidate()
        monitorTimer = nil
        guard settings.autoLightMonitor, !settings.demoMode else { return }
        let interval = Double(max(10, settings.monitorIntervalMinutes) * 60)
        monitorTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, self.settings.autoLightMonitor, !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
                self.refreshMenuBarCapacity()
            }
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            settings.launchAtLogin = (SMAppService.mainApp.status == .enabled)
        } catch {
            settings.launchAtLogin = (SMAppService.mainApp.status == .enabled)
            errorBanner = error.localizedDescription
        }
    }

    func setAlertsEnabled(_ enabled: Bool) {
        if enabled {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
                Task { @MainActor in self.settings.alertsEnabled = granted }
            }
        } else {
            settings.alertsEnabled = false
        }
    }

    private func maybeAlert(freeBytes: Int64) {
        guard settings.alertsEnabled else { return }
        let lvl = settings.thresholds.classify(freeBytes: freeBytes, system: settings.unitSystem)
        guard (lvl == .warning || lvl == .critical), lvl != lastAlertLevel else { return }
        lastAlertLevel = lvl
        let c = UNMutableNotificationContent()
        c.title = ProductInfo.displayName(lang)
        c.body = StorageUnits.format(freeBytes, system: settings.unitSystem)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "sammly.space.\(lvl.rawValue)", content: c, trigger: nil))
    }

    // MARK: - Safe Actions (Demo Mode NEVER reveals or copies real host files!)

    func revealInFinder(_ path: String) {
        guard !settings.demoMode else {
            statusToast = lang == .ar ? "غير متاح في الوضع التجريبي." : "Disabled in Demo Mode."
            return
        }
        let url = URL(fileURLWithPath: path)
        guard fm.fileExists(atPath: url.path) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func copyText(_ raw: String, isPath: Bool = true) {
        let val = (settings.privacyMode && isPath) ? privacy.redactPath(raw, enabled: true) : raw
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(val, forType: .string)
        statusToast = lang == .ar ? "تم النسخ." : "Copied."
    }

    // MARK: - Strict Allowlist Export (Redacted by DEFAULT even when on-screen privacyMode == false!)

    static func buildSanitizedExportReport(snapshot snap: SpaceSnapshot, redactor: PrivacyRedactor = PrivacyRedactor()) -> SanitizedExportReport {
        func mapFolder(_ n: ExplorerNode) -> SanitizedExportReport.FolderDTO {
            SanitizedExportReport.FolderDTO(
                alias: redactor.redactPath(n.path, enabled: true),
                category: n.category.rawValue,
                allocatedBytes: n.allocatedBytes,
                logicalBytes: n.logicalBytes,
                fileCount: n.fileCount,
                permissionRestricted: n.permissionRestricted,
                coveragePartial: n.coveragePartial,
                children: n.children.map(mapFolder)
            )
        }
        let acc = snap.accounting
        return SanitizedExportReport(
            schemaVersion: ProductInfo.version,
            redacted: true,
            exportedAt: Date(),
            appVersion: ProductInfo.version,
            isDemo: snap.isDemo,
            scanKind: snap.scanKind.rawValue,
            osFamily: "macOS",
            deviceLabel: "Mac",
            scopeAlias: "Scope-\(StableID.of(snap.scanScopeID, length: 8))",
            accounting: .init(
                containerCeilingBytes: acc.containerCeilingBytes,
                selectedVolumeUsedBytes: acc.selectedVolumeUsedBytes,
                otherVolumesTotalBytes: acc.otherVolumesTotalBytes,
                containerOverheadBytes: acc.containerOverheadBytes,
                freeUnallocatedBytes: acc.freeUnallocatedBytes,
                purgeableEstimateBytes: acc.purgeableEstimateBytes,
                isExternal: acc.isExternal,
                source: acc.source
            ),
            categories: snap.categoryBytes,
            folders: snap.explorerRoots.map(mapFolder),
            largeFiles: snap.largeFiles.map { lf in
                .init(
                    alias: redactor.redactFile(lf.path, enabled: true),
                    fileType: lf.fileType,
                    sizeBytes: lf.sizeBytes,
                    allocatedBytes: lf.allocatedBytes
                )
            },
            aiTools: snap.aiTools.map { t in
                .init(
                    tool: t.name,
                    installedApp: t.isInstalledApp,
                    isPartialEstimate: t.isPartialEstimate,
                    totalBytes: t.totalBytes,
                    downloadableBytes: t.downloadableBytes,
                    userDataBytes: t.userDataBytes,
                    worktreeCount: t.worktreeCount,
                    risk: t.risk.rawValue,
                    breakdown: t.breakdown,
                    pathAliases: t.managedDirs.map { redactor.redactPath($0, enabled: true) }
                )
            },
            projects: snap.projects.map { p in
                .init(
                    alias: redactor.redactProject(p.name, enabled: true),
                    techStack: p.techStack,
                    isGitRepo: p.isGitRepo,
                    isLinkedWorktree: p.isLinkedWorktree,
                    isSiblingCopy: p.isSiblingCopy,
                    branchAlias: redactor.redactBranch(p.branch, enabled: true),
                    modifiedCount: p.modifiedCount,
                    untrackedCount: p.untrackedCount,
                    stagedCount: p.stagedCount,
                    worktreeCount: p.worktrees.count
                )
            },
            services: snap.services.map { s in
                .init(
                    service: s.name,
                    running: s.running,
                    version: s.version,
                    uptime: s.uptime,
                    cpuPercent: s.cpuPercent,
                    memoryBytes: s.memoryBytes,
                    logBytes: s.logBytes,
                    statusSource: s.statusSource
                )
            },
            cleanupItems: snap.cleanupCandidates.enumerated().map { idx, item in
                .init(
                    id: item.id,
                    label: String(format: "Item %02d", idx + 1),
                    pathAlias: redactor.redactPath(item.path, enabled: true),
                    estimatedBytes: item.estimatedBytes,
                    category: item.category,
                    risk: item.risk.rawValue,
                    isHistorical: item.isHistorical
                )
            },
            coveragePartial: snap.coveragePartial,
            permissionDeniedCount: snap.permissionDeniedCount,
            skippedCloudCount: snap.skippedCloudCount,
            updateActive: snap.updateActive
        )
    }

    static func buildSanitizedExportJSONData(snapshot: SpaceSnapshot, redactor: PrivacyRedactor = PrivacyRedactor()) throws -> Data {
        let dto = buildSanitizedExportReport(snapshot: snapshot, redactor: redactor)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        return try enc.encode(dto)
    }

    static func buildSanitizedExportCSV(items: [CleanupPlanItem], redacted: Bool = true, redactor: PrivacyRedactor = PrivacyRedactor()) -> String {
        var lines = ["id,title,path,estimated_bytes,risk,category,is_historical"]
        for (idx, i) in items.enumerated() {
            let label = redacted ? String(format: "Item %02d", idx + 1) : i.title
            let p = redacted ? redactor.redactPath(i.path, enabled: true) : i.path
            lines.append([
                csvCell(i.id),
                csvCell(label),
                csvCell(p),
                "\(i.estimatedBytes)",
                csvCell(i.risk.rawValue),
                csvCell(i.category),
                i.isHistorical ? "true" : "false",
            ].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    @discardableResult
    func writeExportData(_ data: Data, to dest: URL) -> Result<URL, Error> {
        do {
            try data.write(to: dest, options: .atomic)
            errorBanner = nil
            statusToast = lang == .ar ? "تم التصدير بنجاح." : "Exported successfully."
            return .success(dest)
        } catch {
            statusToast = nil
            errorBanner = lang == .ar ? "تعذّر حفظ الملف: \(error.localizedDescription)" : "Failed to save export: \(error.localizedDescription)"
            return .failure(error)
        }
    }

    func exportSanitizedJSON() {
        guard let snap = currentSnapshot else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "sammly-space-sanitized-report.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let dest = panel.url else { return }
        do {
            let data = try Self.buildSanitizedExportJSONData(snapshot: snap)
            _ = writeExportData(data, to: dest)
        } catch {
            statusToast = nil
            errorBanner = error.localizedDescription
        }
    }

    func exportFullUnredactedJSONWithWarning() {
        guard let snap = currentSnapshot, !settings.demoMode else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = lang == .ar ? "تصدير تقرير كامل غير منقّح؟" : "Export Full Unredacted Report?"
        alert.informativeText = lang == .ar
            ? "سيحتوي هذا الملف على المسارات وأسماء المشاريع والملفات الحقيقية. لا تشاركه علنًا."
            : "This file contains real file paths, project names, and filenames. Do NOT share it publicly."
        alert.addButton(withTitle: lang == .ar ? "إلغاء" : "Cancel")
        alert.addButton(withTitle: lang == .ar ? "تصدير غير منقّح" : "Export Unredacted")
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "sammly-space-FULL-PRIVATE.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let dest = panel.url else { return }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        do {
            let data = try enc.encode(snap)
            _ = writeExportData(data, to: dest)
        } catch {
            statusToast = nil
            errorBanner = error.localizedDescription
        }
    }

    func exportCleanupPlanCSV(items: [CleanupPlanItem], redacted: Bool = true) {
        if !redacted {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = lang == .ar ? "تصدير خطة غير منقّحة؟" : "Export Unredacted Cleanup Plan?"
            alert.informativeText = lang == .ar
                ? "سيتضمن الملف أسماء الملفات والمسارات الحقيقية."
                : "This CSV will contain real titles and file paths."
            alert.addButton(withTitle: lang == .ar ? "إلغاء" : "Cancel")
            alert.addButton(withTitle: lang == .ar ? "تصدير" : "Export")
            guard alert.runModal() == .alertSecondButtonReturn else { return }
        }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = redacted ? "sammly-space-cleanup-sanitized.csv" : "sammly-space-cleanup-PRIVATE.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        guard panel.runModal() == .OK, let dest = panel.url else { return }
        let csv = Self.buildSanitizedExportCSV(items: items, redacted: redacted)
        if let data = csv.data(using: .utf8) {
            _ = writeExportData(data, to: dest)
        }
    }

    static func csvCell(_ raw: String) -> String {
        var s = raw
        if let f = s.first, "=+-@\t\r".contains(f) { s = "'" + s }
        return "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
