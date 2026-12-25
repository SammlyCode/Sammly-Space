import Darwin
import Foundation

@main
struct SammlySpaceTests {
    static var passed = 0

    static func check(_ cond: Bool, _ label: String) {
        if !cond {
            fputs("FAIL: \(label)\n", stderr)
            exit(1)
        }
        passed += 1
        print("PASS: \(label)")
    }

    @MainActor
    static func main() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("sammly-space-5.0.0-test-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        // 1. Unit formatting (binary vs decimal exact)
        check(StorageUnits.format(1_073_741_824, system: .binary, decimals: 2) == "1.00 GiB", "Binary 1 GiB exact")
        check(StorageUnits.format(1_000_000_000, system: .decimal, decimals: 2) == "1.00 GB", "Decimal 1 GB exact")
        check(StorageUnits.format(5 * 1_048_576, system: .binary, decimals: 1) == "5.0 MiB", "Binary 5 MiB exact")
        check(StorageUnits.format(5 * 1_000_000, system: .decimal, decimals: 1) == "5.0 MB", "Decimal 5 MB exact")

        // 2. APFS Accounting reconciliation
        let demo = DemoData.makeDemoHistory().last!
        let acc = demo.accounting
        check(acc.accountedTotalBytes == acc.containerCeilingBytes, "APFS accounting sums to exact container ceiling")

        // 3. Health thresholds
        let th = ThresholdConfig()
        check(th.classify(freeBytes: 120_000_000_000, system: .decimal) == .excellent, "120 GB -> excellent")
        check(th.classify(freeBytes: 85_000_000_000, system: .decimal) == .healthy, "85 GB -> healthy")
        check(th.classify(freeBytes: 60_000_000_000, system: .decimal) == .monitor, "60 GB -> monitor")
        check(th.classify(freeBytes: 35_000_000_000, system: .decimal) == .warning, "35 GB -> warning")
        check(th.classify(freeBytes: 15_000_000_000, system: .decimal) == .critical, "15 GB -> critical")

        // 4. [REGRESSION] StableID deterministic (no hashValue)
        check(StableID.of("/tmp/example-item", length: 12) == StableID.of("/tmp/example-item", length: 12), "StableID deterministic across calls")
        check(StableID.of("/tmp/a") != StableID.of("/tmp/b"), "StableID differentiates inputs")

        // 5. [REGRESSION] Component-boundary ScanPolicy & CleanupPlanner (App vs Apple + parent protection + overlap dedup!)
        check(ScanPolicy.isPath("/tmp/App/sub", insideOrEqual: "/tmp/App"), "Component boundary matches child")
        check(!ScanPolicy.isPath("/tmp/Apple/sub", insideOrEqual: "/tmp/App"), "Component boundary rejects /tmp/App matching /tmp/Apple")

        let appleItem = CleanupPlanItem(id: "apple1", title: "Apple", path: "/tmp/Apple/data", estimatedBytes: 500, category: "Caches", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date())
        let planApple = CleanupPlannerEngine.buildPlan(targetBytes: 1000, candidates: [appleItem], protectedPaths: Set(["/tmp/App"]), ignoredIDs: [])
        check(planApple.count == 1 && planApple[0].id == "apple1", "REGRESSION: /tmp/App protection does NOT falsely block /tmp/Apple")

        let parentItem = CleanupPlanItem(id: "par1", title: "Parent", path: "/tmp/Parent", estimatedBytes: 5000, category: "Caches", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date())
        let planParent = CleanupPlannerEngine.buildPlan(targetBytes: 10000, candidates: [parentItem], protectedPaths: Set(["/tmp/Parent/KeepMe"]), ignoredIDs: [])
        check(planParent.isEmpty, "REGRESSION: Parent folder containing a protected child is protected")

        let childItem = CleanupPlanItem(id: "ch1", title: "Child", path: "/tmp/CacheRoot/Sub", estimatedBytes: 3000, category: "Caches", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date())
        let rootCacheItem = CleanupPlanItem(id: "rt1", title: "Root", path: "/tmp/CacheRoot", estimatedBytes: 4000, category: "Caches", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date())
        let planOverlap = CleanupPlannerEngine.buildPlan(targetBytes: 10000, candidates: [rootCacheItem, childItem], protectedPaths: [], ignoredIDs: [])
        check(planOverlap.count == 1 && planOverlap[0].id == "rt1", "REGRESSION: CleanupPlanner prevents parent/child double counting")

        let histItem = CleanupPlanItem(id: "h1", title: "Old", path: "/tmp/Old", estimatedBytes: 9000, category: "Caches", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date(), isHistorical: true)
        let planHist = CleanupPlannerEngine.buildPlan(targetBytes: 10000, candidates: [histItem], protectedPaths: [], ignoredIDs: [])
        check(planHist.isEmpty, "REGRESSION: Historical recommendations excluded from active cleanup plan totals")

        // 6. [REGRESSION] Strict DiffEngine compatibility (volume, roots, exclusions, scanKind, maxDepth, fileLimit)
        let hist = DemoData.makeDemoHistory()
        let diff = DiffEngine.compare(current: hist.last!, history: hist, period: .last30d)
        check(diff.comparable && !diff.growingDirs.isEmpty && diff.elapsedSeconds != nil && !diff.largestChanges.isEmpty, "DiffEngine detects growth, elapsed span & largestChanges over 30d")
        var badKind = hist.first!; badKind.scanKind = .quick
        check(!DiffEngine.compare(current: hist.last!, history: [badKind], period: .previous).comparable, "REGRESSION: DiffEngine refuses Quick vs Full mismatch")
        var badDepth = hist.first!; badDepth.maxDepth = 1
        check(!DiffEngine.compare(current: hist.last!, history: [badDepth], period: .previous).comparable, "REGRESSION: DiffEngine refuses maxDepth mismatch")
        var badExcl = hist.first!; badExcl.excludedPaths = ["/Demo/Excluded"]
        check(!DiffEngine.compare(current: hist.last!, history: [badExcl], period: .previous).comparable, "REGRESSION: DiffEngine refuses excludedPaths mismatch")
        var badVol = hist.first!; badVol.volumeID = "other-vol"
        check(!DiffEngine.compare(current: hist.last!, history: [badVol], period: .previous).comparable, "REGRESSION: DiffEngine refuses volumeID mismatch")

        // 7. ForecastEngine
        let fcShort = ForecastEngine.forecast(history: Array(hist.prefix(2)), warningThresholdBytes: 30_000_000_000)
        check(!fcShort.hasEnoughHistory, "ForecastEngine reports insufficient history for < 3 scans")
        let fcFull = ForecastEngine.forecast(history: hist, warningThresholdBytes: 30_000_000_000)
        check(fcFull.hasEnoughHistory && fcFull.avgDailyGrowthBytes != nil, "ForecastEngine computes median daily slope")

        // 8. [REGRESSION] Privacy Export allowlist JSON + CSV final bytes check (Arabic, commas, quotes, formulas, unwritable dest!)
        let secretToken = "SYNTH_SECRET_مشروع_سري_42"
        let secretPath = "/Users/synth/\(secretToken)/ملف, \"مهم\""
        var syntheticSnap = demo
        syntheticSnap.deviceDisplayName = "DEV_\(secretToken)"
        syntheticSnap.scanScopeID = secretPath
        syntheticSnap.scanRoots = [secretPath]
        syntheticSnap.explorerRoots = [
            ExplorerNode(name: secretToken, path: secretPath, logicalBytes: 1000, allocatedBytes: 1000, category: .documents, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 1, growthBytes: nil)
        ]
        syntheticSnap.largeFiles = [
            LargeFileItem(name: "=CMD('\(secretToken)')", path: "\(secretPath)/big.zip", sizeBytes: 5000, allocatedBytes: 5000, fileType: "archive", modifiedAt: Date(), isHardlinkDeduplicated: false)
        ]
        syntheticSnap.aiTools = [
            AIToolReport(id: "codex", name: "Codex", installed: true, totalBytes: 900, worktreeCount: 1, managedDirs: ["\(secretPath)/.codex"], breakdown: ["caches": 900], freshness: "Live", risk: .requiresVerification, reviewNote: secretToken, isInstalledApp: true, downloadableBytes: 900, userDataBytes: 0, isPartialEstimate: false, pathSizes: ["\(secretPath)/.codex": 900])
        ]
        syntheticSnap.projects = [
            ProjectReport(name: "مشروع_\(secretToken)", path: secretPath, isGitRepo: true, isLinkedWorktree: false, techStack: "Swift", branch: "feat/\(secretToken)", modifiedCount: 1, untrackedCount: 0, stagedCount: 0, worktrees: [], repoBytes: 0, dependencyBytes: 0, buildOutputBytes: 0, lastActivity: Date())
        ]
        syntheticSnap.cleanupCandidates = [
            CleanupPlanItem(id: "c-synth", title: "=SUM(1,2) \(secretToken)", path: secretPath, estimatedBytes: 5000, category: "Caches", risk: .lowRiskReview, reason: secretToken, reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date())
        ]

        let exportedData = try AppStore.buildSanitizedExportJSONData(snapshot: syntheticSnap)
        let exportedStr = String(data: exportedData, encoding: .utf8) ?? ""
        check(!exportedStr.contains(secretToken) && !exportedStr.contains("/Users/synth/"), "REGRESSION: Sanitized JSON export bytes contain ZERO unredacted Arabic/Latin names or paths even when on-screen Privacy Mode is OFF")
        let decodedExport = try JSONDecoder.iso.decode(SanitizedExportReport.self, from: exportedData)
        check(decodedExport.redacted == true && decodedExport.deviceLabel == "Mac", "REGRESSION: Decoded SanitizedExportReport confirms redacted=true and allowlist schema")
        check(decodedExport.projects.first?.alias == "Project 01" && decodedExport.projects.first?.branchAlias == "Branch A", "REGRESSION: Project and branch names consistently masked")

        let csvStr = AppStore.buildSanitizedExportCSV(items: syntheticSnap.cleanupCandidates, redacted: true)
        check(!csvStr.contains(secretToken) && !csvStr.contains("/Users/synth/"), "REGRESSION: Sanitized CSV masks title AND path by default")
        check(AppStore.csvCell("=CMD(\"x,y\")") == "\"'=CMD(\"\"x,y\"\")\"", "CSV neutralizes formulas and escapes quotes/commas")
        check(AppStore.csvCell("ملف, \"عربي\"") == "\"ملف, \"\"عربي\"\"\"", "CSV properly quotes Arabic text with commas & quotes")

        // Unwritable destination test -> MUST set errorBanner and NOT statusToast!
        let isoStore = AppStore(supportDirOverride: tmp.appendingPathComponent("AppSupport"), skipAutoLoad: false)
        let badDest = URL(fileURLWithPath: "/nonexistent-readonly-dir-\(UUID().uuidString)/out.json")
        let writeRes = isoStore.writeExportData(exportedData, to: badDest)
        if case .failure = writeRes {
            check(isoStore.statusToast == nil && isoStore.errorBanner != nil, "REGRESSION: Export write failure shows error and NEVER success toast")
        } else {
            check(false, "Expected unwritable destination to fail")
        }

        // 9. [REGRESSION] Demo Mode isolation during slow/nested state transitions
        let realRoot = ExplorerNode(name: "RealPrivateProject", path: "/tmp/RealPrivateProject", logicalBytes: 500, allocatedBytes: 500, category: .development, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 1, growthBytes: nil)
        isoStore.explorerStack = [realRoot]
        isoStore.explorerSearchQuery = "RealSecret"
        isoStore.duplicateGroups = [DuplicateGroup(sha256Prefix: "deadbeef1234", sizeBytes: 100, filePaths: ["/tmp/RealPrivateProject/x.bin"], fileType: "other")]
        let epochBefore = isoStore.sessionEpoch
        isoStore.setDemoMode(true)
        check(isoStore.sessionEpoch > epochBefore, "REGRESSION: Switching to Demo Mode bumps sessionEpoch to invalidate stale tasks")
        check(isoStore.explorerStack.isEmpty && isoStore.explorerSearchQuery.isEmpty, "REGRESSION: Switching to Demo Mode clears nested explorerStack & search query")
        check(!isoStore.duplicateGroups.contains { $0.filePaths.contains { $0.contains("RealPrivateProject") } }, "REGRESSION: Real duplicate groups never leak into Demo Mode")
        isoStore.setDemoMode(false)
        check(isoStore.realSnapshots.isEmpty && isoStore.duplicateGroups.contains { $0.sha256Prefix == "deadbeef1234" }, "REGRESSION: Returning to Real Mode restores real state with zero Demo snapshot leakage")

        // 10. [REGRESSION] Deterministic acceptance test: 10 GiB child = 10 NOT 20; + 2 GiB direct file + child as extra root = 12!
        // Uses sparse files (ftruncate) so real allocated/logical math runs in < 5 ms with tiny actual disk footprint.
        let treeRoot = tmp.appendingPathComponent("OverlapRoot")
        let childDir = treeRoot.appendingPathComponent("ChildDir")
        try fm.createDirectory(at: childDir, withIntermediateDirectories: true)
        let tenGiB: Int64 = 10 * 1_073_741_824
        let twoGiB: Int64 = 2 * 1_073_741_824
        try createSparseFile(at: childDir.appendingPathComponent("ten.bin"), size: tenGiB)
        let scan1 = NativeScannerEngine.scanMultipleRoots(roots: [treeRoot], maxDepth: 2)
        let catSum1 = scan1.categoryBytes.values.reduce(0, +)
        check(scan1.totalLogicalBytes == tenGiB, "ACCEPTANCE: 10 GiB child logical sum is 10 GiB, NOT 20 GiB")
        check(scan1.totalAllocatedBytes == catSum1, "ACCEPTANCE: Sum of categoryBytes exactly equals deduplicated totalAllocatedBytes")

        try createSparseFile(at: treeRoot.appendingPathComponent("two.bin"), size: twoGiB)
        // Pass BOTH parent root AND child directory as overlapping roots!
        let scan2 = NativeScannerEngine.scanMultipleRoots(roots: [treeRoot, childDir], maxDepth: 2)
        let catSum2 = scan2.categoryBytes.values.reduce(0, +)
        check(scan2.totalLogicalBytes == (tenGiB + twoGiB), "ACCEPTANCE: +2 GiB direct file + overlapping child root stays exact 12 GiB")
        check(scan2.totalAllocatedBytes == catSum2 && scan2.totalUniqueFiles == 2, "ACCEPTANCE: Overlapping roots count every physical file exactly once")

        // 11. [REGRESSION] Unified exclusion policy with fileReadCounter proof (zero opens inside ExcludedDir!)
        let exclBase = tmp.appendingPathComponent("ExclBase")
        let inclDir = exclBase.appendingPathComponent("Included")
        let exclDir = exclBase.appendingPathComponent("ExcludedDir")
        try fm.createDirectory(at: inclDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: exclDir, withIntermediateDirectories: true)
        let dupPayload = Data(repeating: 0x42, count: 128 * 1024)
        let copyA = inclDir.appendingPathComponent("copy_a.bin")
        let copyB = exclDir.appendingPathComponent("copy_b.bin")
        let copyC = inclDir.appendingPathComponent("copy_c.bin")
        try dupPayload.write(to: copyA)
        try dupPayload.write(to: copyB) // Same size & bytes, NON-sensitive name, inside ExcludedDir!
        try dupPayload.write(to: copyC)
        let exclPolicy = ScanPolicy(excludedPaths: Set([exclDir.path]))
        var openedPaths: [String] = []
        let dupOutcome = DuplicateAndLargeFileEngine.findDuplicatesDetailed(
            roots: [exclBase],
            minBytes: 1024,
            policy: exclPolicy,
            onFileOpenForHash: { openedPaths.append($0.path) }
        )
        check(!openedPaths.contains { $0.contains("ExcludedDir") }, "REGRESSION: Excluded file was NEVER opened for hashing (read counter = 0)")
        check(dupOutcome.groups.count == 1 && dupOutcome.groups[0].filePaths.count == 2, "REGRESSION: Only non-excluded copies matched")

        // Excluded directory passed directly as root must also be skipped!
        var directRootOpens: [String] = []
        let directExclRes = DuplicateAndLargeFileEngine.findDuplicatesDetailed(
            roots: [exclDir],
            minBytes: 1024,
            policy: exclPolicy,
            onFileOpenForHash: { directRootOpens.append($0.path) }
        )
        check(directRootOpens.isEmpty && directExclRes.groups.isEmpty, "REGRESSION: Exclusion honored even when excluded folder is passed directly as root")

        // 12. Hardlinks & broken symlinks & strict sha256 size mismatch
        let hlDir = tmp.appendingPathComponent("HL")
        try fm.createDirectory(at: hlDir, withIntermediateDirectories: true)
        let payload = Data(repeating: 0xAB, count: 65536)
        let fA = hlDir.appendingPathComponent("a.bin")
        let fB = hlDir.appendingPathComponent("b.bin")
        let fHL = hlDir.appendingPathComponent("a-hardlink.bin")
        let fSym = hlDir.appendingPathComponent("broken-link")
        try payload.write(to: fA)
        try payload.write(to: fB)
        try fm.linkItem(at: fA, to: fHL)
        try fm.createSymbolicLink(atPath: fSym.path, withDestinationPath: "/nonexistent/target")
        let hlScan = NativeScannerEngine.scanDirectory(rootURL: hlDir, maxDepth: 2)
        check(hlScan.fileCount == 2 && hlScan.logicalBytes == Int64(payload.count * 2), "Scanner deduplicates hardlinks and skips broken symlinks")
        let hlDups = DuplicateAndLargeFileEngine.findDuplicates(roots: [hlDir], minBytes: 1024)
        check(hlDups.count == 1 && hlDups[0].filePaths.count == 2, "Duplicate engine verifies SHA-256 and excludes hardlink copy")
        let partialHash = DuplicateAndLargeFileEngine.sha256HexStrict(url: fA, expectedSize: Int64(payload.count + 100), token: ScanToken(), deadline: Date().addingTimeInterval(5))
        check(partialHash == nil, "REGRESSION: Partial/size-mismatched read returns nil instead of false match")

        // 13. Missing dir handled gracefully as restricted + partial coverage
        let missing = NativeScannerEngine.scanDirectory(rootURL: URL(fileURLWithPath: "/nonexistent/sammly-xyz"), maxDepth: 1)
        check(missing.permissionRestricted && missing.coveragePartial && missing.allocatedBytes == 0, "Missing dir marked restricted & partial coverage")

        // 14. Clean first launch & persisted Settings round-trip across relaunch
        let freshDir = tmp.appendingPathComponent("FreshSupport")
        let fresh = AppStore(supportDirOverride: freshDir, skipAutoLoad: false)
        check(!fresh.settings.onboardingCompleted, "Fresh install starts at onboarding")
        check(fresh.realSnapshots.isEmpty, "Fresh install has zero fake real snapshots")
        check(!fresh.settings.alertsEnabled && !fresh.settings.autoLightMonitor && !fresh.settings.launchAtLogin && !fresh.settings.watchSiblingCopiesAlert, "All optional automation & alerts default OFF")
        fresh.settings.language = .ar
        fresh.settings.appearance = .dark
        fresh.settings.unitSystem = .decimal
        fresh.settings.persona = .everyday
        fresh.settings.developerMode = false
        fresh.settings.smartSpaceGoalGB = 100
        let reloaded = AppStore(supportDirOverride: freshDir, skipAutoLoad: false)
        check(reloaded.settings.language == .ar && reloaded.settings.appearance == .dark && reloaded.settings.unitSystem == .decimal && reloaded.settings.persona == .everyday && !reloaded.settings.developerMode && reloaded.settings.smartSpaceGoalGB == 100, "REGRESSION: Settings persist cleanly across app relaunch")

        // 15. Lightweight quick capacity check (no subprocess)
        let qCap = VolumeAccountingEngine.quickCapacity(volumePath: "/System/Volumes/Data")
        check(qCap != nil && qCap!.totalBytes > 0, "Lightweight quickCapacity returns valid volume stats")

        // 16. Sensitive path guard
        check(NativeScannerEngine.isSensitivePath(URL(fileURLWithPath: "/x/.env")), "Sensitive .env flagged")
        check(NativeScannerEngine.isSensitivePath(URL(fileURLWithPath: "/x/example-recovery-codes.txt")), "Sensitive recovery file flagged")

        // 17. [v5.0.0] Stable release metadata check
        check(ProductInfo.version == "5.0.0" && ProductInfo.buildNumber == "500" && !ProductInfo.version.lowercased().contains("beta"), "Stable release metadata is 5.0.0 (Build 500) with no beta tag")

        // 23. [v5.0.0] SafeDeletionEngine: blocks system/home/top-level/protected paths & trashes synthetic file cleanly
        let fakeHome = tmp.appendingPathComponent("FakeHome")
        try fm.createDirectory(at: fakeHome.appendingPathComponent("Documents"), withIntermediateDirectories: true)
        check(!SafeDeletionEngine.validateDeletable(path: "/", protectedPaths: [], home: fakeHome).allowed, "SafeDeletion blocks /")
        check(!SafeDeletionEngine.validateDeletable(path: "/System/Library", protectedPaths: [], home: fakeHome).allowed, "SafeDeletion blocks /System/Library")
        check(!SafeDeletionEngine.validateDeletable(path: fakeHome.path, protectedPaths: [], home: fakeHome).allowed, "SafeDeletion blocks user home dir")
        check(!SafeDeletionEngine.validateDeletable(path: fakeHome.appendingPathComponent("Documents").path, protectedPaths: [], home: fakeHome).allowed, "SafeDeletion blocks top-level Documents folder")
        check(!SafeDeletionEngine.validateDeletable(path: "/Applications/Sammly Space.app", protectedPaths: [], home: fakeHome).allowed, "SafeDeletion blocks Sammly Space itself")
        check(!SafeDeletionEngine.validateDeletable(path: "/tmp/KeepDir/sub", protectedPaths: Set(["/tmp/KeepDir"]), home: fakeHome).allowed, "SafeDeletion blocks child of protected path")
        check(!SafeDeletionEngine.validateDeletable(path: "/tmp/KeepDir", protectedPaths: Set(["/tmp/KeepDir/Important"]), home: fakeHome).allowed, "SafeDeletion blocks parent containing protected child")
        check(SafeDeletionEngine.validateDeletable(path: "/tmp/KeepDir2/file.tmp", protectedPaths: Set(["/tmp/KeepDir"]), home: fakeHome).allowed, "SafeDeletion allows component-boundary sibling /tmp/KeepDir2")

        let disposable = tmp.appendingPathComponent("disposable-cache-file.bin")
        try Data(repeating: 0x55, count: 4096).write(to: disposable)
        let trashRes = SafeDeletionEngine.trashPaths([disposable.path, "/System/Library"], protectedPaths: [], home: fakeHome)
        check(trashRes.movedPaths.count == 1 && !fm.fileExists(atPath: disposable.path), "SafeDeletion moves synthetic disposable file to macOS Trash")
        check(trashRes.blockedPaths.contains("/System/Library"), "SafeDeletion blocks /System/Library during batch trash")

        // 24. [v5.0.0] AppUninstallerDetector leftover discovery on synthetic Library tree
        let synthLib = tmp.appendingPathComponent("SynthLib")
        let appSupportDir = synthLib.appendingPathComponent("Application Support/DemoWidget")
        let cacheDir = synthLib.appendingPathComponent("Caches/com.synth.demowidget")
        let prefFile = synthLib.appendingPathComponent("Preferences/com.synth.demowidget.plist")
        try fm.createDirectory(at: appSupportDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: prefFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 1, count: 8192).write(to: appSupportDir.appendingPathComponent("data.bin"))
        try Data(repeating: 2, count: 4096).write(to: cacheDir.appendingPathComponent("cache.bin"))
        try Data(repeating: 3, count: 512).write(to: prefFile)
        let leftovers = AppUninstallerDetector.findLeftovers(appName: "DemoWidget", bundleID: "com.synth.demowidget", libraryDir: synthLib)
        check(leftovers.count == 3 && leftovers.reduce(0, { $0 + $1.sizeBytes }) > 0, "AppUninstallerDetector discovers Application Support, Caches, and Preferences leftovers with exact sizes")

        // 25. [v5.0.0] StartupItemsDetector plist parsing on synthetic LaunchAgents
        let synthAgents = tmp.appendingPathComponent("SynthAgents")
        try fm.createDirectory(at: synthAgents, withIntermediateDirectories: true)
        let agentPlist: [String: Any] = ["Label": "com.synth.helper", "ProgramArguments": ["/usr/bin/true"], "RunAtLoad": true, "KeepAlive": false]
        let agentData = try PropertyListSerialization.data(fromPropertyList: agentPlist, format: .xml, options: 0)
        try agentData.write(to: synthAgents.appendingPathComponent("com.synth.helper.plist"))
        try agentData.write(to: synthAgents.appendingPathComponent("com.synth.paused.plist.disabled"))
        let parsedAgents = StartupItemsDetector.readDirectory(synthAgents, scope: "user", loadedLabels: Set(["com.synth.helper"]))
        check(parsedAgents.count == 2 && parsedAgents.contains(where: { $0.isEnabled && $0.isLoaded && $0.runAtLoad }) && parsedAgents.contains(where: { !$0.isEnabled && !$0.isLoaded }), "StartupItemsDetector parses enabled/loaded & disabled LaunchAgents plists accurately")

        // 22. [v4.0.3] Cleanup Planner auto-checks ONLY guaranteed-safe idle caches, NEVER review/running/protected items
        let safeIdle = CleanupPlanItem(id: "safe-idle", title: "Gradle Cache", path: "/tmp/safe-gradle", estimatedBytes: 1_000, category: "Caches", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date(), isHistorical: false, isGuaranteedSafe: true, relatedProcessRunning: false)
        let safeBusy = CleanupPlanItem(id: "safe-busy", title: "npm Cache", path: "/tmp/safe-npm", estimatedBytes: 2_000, category: "Caches", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date(), isHistorical: false, isGuaranteedSafe: true, relatedProcessRunning: true)
        let safeProtected = CleanupPlanItem(id: "safe-prot", title: "Protected Cache", path: "/tmp/ProtDir/cache", estimatedBytes: 3_000, category: "Caches", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date(), isHistorical: false, isGuaranteedSafe: true, relatedProcessRunning: false)
        let reviewLarge = CleanupPlanItem(id: "rev-large", title: "Big Movie.mp4", path: "/tmp/big.mp4", estimatedBytes: 9_000, category: "Media", risk: .requiresVerification, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date(), isHistorical: false, isGuaranteedSafe: false, relatedProcessRunning: false)
        let reviewAI = CleanupPlanItem(id: "rev-ai", title: "AI Model", path: "/tmp/model.gguf", estimatedBytes: 8_000, category: "AI Tools", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date(), isHistorical: false, isGuaranteedSafe: false, relatedProcessRunning: false)
        let safeHist = CleanupPlanItem(id: "safe-hist", title: "Old Cache", path: "/tmp/old-cache", estimatedBytes: 4_000, category: "Caches", risk: .lowRiskReview, reason: "", reproducibility: "", dependencies: "", officialMethod: "", recoveryNote: "", lastMeasured: Date(), isHistorical: true, isGuaranteedSafe: true, relatedProcessRunning: false)
        let autoIDs = CleanupPlannerEngine.defaultSelectedIDs(
            from: [safeIdle, safeBusy, safeProtected, reviewLarge, reviewAI, safeHist],
            protectedPaths: Set(["/tmp/ProtDir"]),
            ignoredIDs: []
        )
        check(autoIDs == Set(["safe-idle"]), "REGRESSION v4.0.3: Cleanup Planner auto-checks ONLY idle guaranteed-safe unprotected caches")
        check(!autoIDs.contains("rev-large") && !autoIDs.contains("rev-ai") && !autoIDs.contains("safe-busy") && !autoIDs.contains("safe-prot") && !autoIDs.contains("safe-hist"), "REGRESSION v4.0.3: Review, running-tool, protected, and historical items are NEVER auto-checked")

        // 21. [v4.0.2] Default scan roots & live APFS System volumes reconciliation
        let defRoots = AppSettings.defaultScanRoots()
        check(!defRoots.isEmpty, "Default scanRoots populates existing user folders automatically")
        let liveAPFS = VolumeAccountingEngine.inspect(volumePath: "/System/Volumes/Data")
        check(liveAPFS.source == "live_apfs" && liveAPFS.otherVolumesTotalBytes > 0 && liveAPFS.accountedTotalBytes == liveAPFS.containerCeilingBytes, "Live APFS inspection reads CapacityInUse and reconciles System/Preboot/VM volumes (> 0 B)")

        // 20. [v4.0.1] Default language follows system Locale.preferredLanguages (English fallback for unsupported)
        let freshLang = AppStore(supportDirOverride: tmp.appendingPathComponent("FreshLangSupport"), skipAutoLoad: false)
        check(freshLang.settings.language == .system, "Fresh install defaults saved language setting to AppLanguage.system")
        check(AppLanguage.resolveSystemLanguage(preferredLanguages: ["en-EG", "ar-EG"]) == .en, "System language en-EG resolves to English")
        check(AppLanguage.resolveSystemLanguage(preferredLanguages: ["ar-EG", "en-US"]) == .ar, "System language ar-EG resolves to Arabic")
        check(AppLanguage.resolveSystemLanguage(preferredLanguages: ["fr-FR", "ar-EG"]) == .en, "Unsupported system language falls back to English")
        check(AppLanguage.resolveSystemLanguage(preferredLanguages: []) == .en, "Empty preferredLanguages falls back to English")

        // 18. [v4.0.0] Real Mode default & never persisting demoMode=true across relaunch
        let modeDir = tmp.appendingPathComponent("ModeSupport")
        try fm.createDirectory(at: modeDir, withIntermediateDirectories: true)
        var legacyDemoSettings = AppSettings()
        legacyDemoSettings.onboardingCompleted = true
        legacyDemoSettings.demoMode = true
        let legacyData = try JSONEncoder().encode(legacyDemoSettings)
        try legacyData.write(to: modeDir.appendingPathComponent("settings.json"))

        let relaunched = AppStore(supportDirOverride: modeDir, skipAutoLoad: false)
        check(relaunched.settings.demoMode == false, "REGRESSION v4.0.0: Fresh/relaunched app ALWAYS starts in Real Mode (demoMode == false), even if old settings.json had demoMode == true")
        relaunched.setDemoMode(true)
        let savedJSON = try Data(contentsOf: modeDir.appendingPathComponent("settings.json"))
        let savedDecoded = try JSONDecoder().decode(AppSettings.self, from: savedJSON)
        check(savedDecoded.demoMode == false, "REGRESSION v4.0.0: Saving settings never persists demoMode == true across restarts")

        // 19. [v4.0.0] Demo Mode scan prompt & one-click switch to Real Mode & Scan
        relaunched.runScan(fullDepth: false)
        check(relaunched.demoModeScanPrompt == .quickScan, "Clicking Quick Scan in Demo Mode raises actionable switch prompt banner")
        relaunched.analyzeSingleFolderOneShot(preselectedURL: tmp)
        check(relaunched.demoModeScanPrompt == .analyzeFolder, "Clicking Analyze Folder in Demo Mode raises actionable switch prompt banner")
        relaunched.switchToRealModeAndScan(fullDepth: false)
        check(!relaunched.settings.demoMode && relaunched.demoModeScanPrompt == nil && relaunched.isScanning, "Switch to Real Mode & Scan exits Demo Mode, clears prompt, and launches real scan")
        relaunched.cancelScans(quiet: true)

        print("ALL \(passed) SAMMLY SPACE 5.0.0 TESTS PASSED")
    }

    static func createSparseFile(at url: URL, size: Int64) throws {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        let fh = try FileHandle(forWritingTo: url)
        defer { try? fh.close() }
        if ftruncate(fh.fileDescriptor, off_t(size)) != 0 {
            throw NSError(domain: "sparse", code: Int(errno))
        }
    }
}

private extension JSONDecoder {
    static var iso: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}
