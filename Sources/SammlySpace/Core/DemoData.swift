import Foundation

/// 100% synthetic demo dataset — zero personal paths, names, projects, or machine data.
enum DemoData {
    static let demoScopeID = "demo-synthetic-scope"

    static func makeDemoHistory() -> [SpaceSnapshot] {
        let now = Date()
        let cal = Calendar.current
        // 6 realistic snapshots over 30 days showing growth, a big cleanup, and steady usage
        let points: [(daysAgo: Int, freeGB: Double, dataGB: Double, growthFactor: Double)] = [
            (30, 148.0, 315.0, 0.72),
            (21, 126.5, 336.5, 0.80),
            (14, 98.2,  364.8, 0.90),
            (7,  134.0, 329.0, 0.86),
            (1,  118.4, 344.6, 0.96),
            (0,  112.6, 350.4, 1.00),
        ]
        return points.enumerated().map { idx, pt in
            let ts = cal.date(byAdding: .day, value: -pt.daysAgo, to: now) ?? now
            let ceiling: Int64 = 500_000_000_000
            let macOSVol: Int64 = 13_400_000_000
            let preboot: Int64 = 8_900_000_000
            let recovery: Int64 = 1_400_000_000
            let vm: Int64 = 2_100_000_000
            let dataUsed = Int64(pt.dataGB * 1_000_000_000)
            let freeB = Int64(pt.freeGB * 1_000_000_000)
            let overhead = max(0, ceiling - (dataUsed + macOSVol + preboot + recovery + vm + freeB))
            let accounting = APFSAccounting(
                containerReference: "disk0-demo",
                containerCeilingBytes: ceiling,
                selectedVolumeName: "Macintosh HD — Data",
                selectedVolumePath: "/Demo/Macintosh HD",
                selectedVolumeUsedBytes: dataUsed,
                otherVolumes: [
                    APFSVolumeSlice(device: "d1", name: "macOS System", consumedBytes: macOSVol, isSelectedDataVolume: false),
                    APFSVolumeSlice(device: "d2", name: "Preboot", consumedBytes: preboot, isSelectedDataVolume: false),
                    APFSVolumeSlice(device: "d3", name: "Recovery", consumedBytes: recovery, isSelectedDataVolume: false),
                    APFSVolumeSlice(device: "d6", name: "VM Swap", consumedBytes: vm, isSelectedDataVolume: false),
                ],
                containerOverheadBytes: overhead,
                freeUnallocatedBytes: freeB,
                purgeableEstimateBytes: 6_200_000_000,
                isExternal: false,
                source: "demo"
            )
            let gf = pt.growthFactor
            let cats: [String: Int64] = [
                StorageCategory.applications.rawValue: Int64(54_000_000_000 * gf),
                StorageCategory.documents.rawValue: Int64(42_000_000_000 * gf),
                StorageCategory.media.rawValue: Int64(84_000_000_000 * gf),
                StorageCategory.development.rawValue: Int64(68_000_000_000 * gf),
                StorageCategory.aiTools.rawValue: Int64(36_000_000_000 * gf),
                StorageCategory.caches.rawValue: Int64(24_000_000_000 * gf),
                StorageCategory.other.rawValue: Int64(42_400_000_000 * gf),
            ]
            let dirs: [String: Int64] = [
                "/Demo/Projects": Int64(46_000_000_000 * gf),
                "/Demo/Movies": Int64(58_000_000_000 * gf),
                "/Demo/Library/Caches": Int64(24_000_000_000 * gf),
                "/Demo/AI Models": Int64(28_000_000_000 * gf),
                "/Demo/Applications": Int64(54_000_000_000 * gf),
                "/Demo/Documents": Int64(42_000_000_000 * gf),
            ]
            let isLatest = idx == points.count - 1
            return SpaceSnapshot(
                id: "demo-snap-\(idx)",
                timestamp: ts,
                scanScopeID: demoScopeID,
                scanRoots: ["/Demo/Projects", "/Demo/Movies", "/Demo/Documents"],
                deviceDisplayName: "Studio MacBook Pro (Demo)",
                osVersion: "macOS (Demo)",
                accounting: accounting,
                categoryBytes: cats,
                dirSizes: dirs,
                explorerRoots: isLatest ? demoExplorerTree() : [],
                largeFiles: isLatest ? demoLargeFiles() : [],
                aiTools: isLatest ? demoAITools() : [],
                projects: isLatest ? demoProjects() : [],
                looseRootFiles: isLatest ? ["notes-draft.txt"] : [],
                brokenReferences: [],
                devTools: isLatest ? demoDevTools() : [],
                services: isLatest ? demoServices(now: ts) : [],
                cleanupCandidates: isLatest ? demoCleanupItems(now: ts) : [],
                isDemo: true,
                updateActive: false,
                coverageNote: "Synthetic demo dataset for preview and screenshots only.",
                permissionDeniedCount: 0,
                skippedCloudCount: 0,
                scanKind: .full,
                maxDepth: 3,
                fileLimitPerDir: 50_000,
                volumeID: "disk0-demo"
            )
        }
    }

    static func demoExplorerTree() -> [ExplorerNode] {
        let moviesChildren = [
            ExplorerNode(name: "Launch Reel 2026", path: "/Demo/Movies/Launch Reel 2026", logicalBytes: 31_000_000_000, allocatedBytes: 31_000_000_000, category: .media, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 142, growthBytes: 4_200_000_000),
            ExplorerNode(name: "Screen Recordings", path: "/Demo/Movies/Screen Recordings", logicalBytes: 17_000_000_000, allocatedBytes: 17_000_000_000, category: .media, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 38, growthBytes: 1_900_000_000),
            ExplorerNode(name: "Exports", path: "/Demo/Movies/Exports", logicalBytes: 10_000_000_000, allocatedBytes: 10_000_000_000, category: .media, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 24, growthBytes: 600_000_000),
        ]
        let projChildren = [
            ExplorerNode(name: "Atlas Web", path: "/Demo/Projects/Atlas Web", logicalBytes: 18_500_000_000, allocatedBytes: 18_500_000_000, category: .development, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 41200, growthBytes: 2_300_000_000),
            ExplorerNode(name: "Pulse Mobile", path: "/Demo/Projects/Pulse Mobile", logicalBytes: 15_200_000_000, allocatedBytes: 15_200_000_000, category: .development, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 32900, growthBytes: 3_100_000_000),
            ExplorerNode(name: "Nova API", path: "/Demo/Projects/Nova API", logicalBytes: 7_800_000_000, allocatedBytes: 7_800_000_000, category: .development, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 15400, growthBytes: 420_000_000),
            ExplorerNode(name: "Orion CLI", path: "/Demo/Projects/Orion CLI", logicalBytes: 4_500_000_000, allocatedBytes: 4_500_000_000, category: .development, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 8200, growthBytes: 110_000_000),
        ]
        return [
            ExplorerNode(name: "Movies", path: "/Demo/Movies", logicalBytes: 58_000_000_000, allocatedBytes: 58_000_000_000, category: .media, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: moviesChildren, fileCount: 204, growthBytes: 6_700_000_000),
            ExplorerNode(name: "Applications", path: "/Demo/Applications", logicalBytes: 54_000_000_000, allocatedBytes: 54_000_000_000, category: .applications, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 48, growthBytes: 1_200_000_000),
            ExplorerNode(name: "Projects", path: "/Demo/Projects", logicalBytes: 46_000_000_000, allocatedBytes: 46_000_000_000, category: .development, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: projChildren, fileCount: 97700, growthBytes: 5_930_000_000),
            ExplorerNode(name: "Documents", path: "/Demo/Documents", logicalBytes: 42_000_000_000, allocatedBytes: 42_000_000_000, category: .documents, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 6410, growthBytes: 980_000_000),
            ExplorerNode(name: "AI Models", path: "/Demo/AI Models", logicalBytes: 28_000_000_000, allocatedBytes: 28_000_000_000, category: .aiTools, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 16, growthBytes: 4_800_000_000),
            ExplorerNode(name: "Caches", path: "/Demo/Library/Caches", logicalBytes: 24_000_000_000, allocatedBytes: 24_000_000_000, category: .caches, isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 19400, growthBytes: 3_400_000_000),
        ]
    }

    static func demoLargeFiles() -> [LargeFileItem] {
        [
            LargeFileItem(name: "product-keynote-4k-master.mov", path: "/Demo/Movies/Launch Reel 2026/product-keynote-4k-master.mov", sizeBytes: 8_420_000_000, allocatedBytes: 8_420_000_000, fileType: "video", modifiedAt: Date().addingTimeInterval(-86400 * 3), isHardlinkDeduplicated: false),
            LargeFileItem(name: "open-model-7b-q4.gguf", path: "/Demo/AI Models/open-model-7b-q4.gguf", sizeBytes: 4_680_000_000, allocatedBytes: 4_680_000_000, fileType: "other", modifiedAt: Date().addingTimeInterval(-86400 * 9), isHardlinkDeduplicated: false),
            LargeFileItem(name: "design-archive-q3.zip", path: "/Demo/Documents/design-archive-q3.zip", sizeBytes: 3_150_000_000, allocatedBytes: 3_150_000_000, fileType: "archive", modifiedAt: Date().addingTimeInterval(-86400 * 18), isHardlinkDeduplicated: false),
            LargeFileItem(name: "sdk-bundle-preview.dmg", path: "/Demo/Downloads/sdk-bundle-preview.dmg", sizeBytes: 2_210_000_000, allocatedBytes: 2_210_000_000, fileType: "diskImage", modifiedAt: Date().addingTimeInterval(-86400 * 12), isHardlinkDeduplicated: false),
            LargeFileItem(name: "simulator-capture-long.mp4", path: "/Demo/Movies/Screen Recordings/simulator-capture-long.mp4", sizeBytes: 1_480_000_000, allocatedBytes: 1_480_000_000, fileType: "video", modifiedAt: Date().addingTimeInterval(-86400 * 2), isHardlinkDeduplicated: false),
        ]
    }

    static func demoDuplicates() -> [DuplicateGroup] {
        [
            DuplicateGroup(sha256Prefix: "a1b2c3d4e5f6", sizeBytes: 940_000_000, filePaths: ["/Demo/Movies/Exports/demo-cut-final.mp4", "/Demo/Documents/Share/demo-cut-final.mp4", "/Demo/Downloads/demo-cut-final.mp4"], fileType: "video"),
            DuplicateGroup(sha256Prefix: "98f7e6d5c4b3", sizeBytes: 412_000_000, filePaths: ["/Demo/Documents/brand-kit.zip", "/Demo/Downloads/brand-kit.zip"], fileType: "archive"),
            DuplicateGroup(sha256Prefix: "4f5a6b7c8d9e", sizeBytes: 185_000_000, filePaths: ["/Demo/Movies/b-roll-studio.mov", "/Demo/Documents/Backup/b-roll-studio.mov"], fileType: "video"),
        ]
    }

    static func demoAITools() -> [AIToolReport] {
        [
            AIToolReport(id: "ollama", name: "Ollama", installed: true, totalBytes: 14_200_000_000, worktreeCount: 0, managedDirs: ["/Demo/AI Models/ollama"], breakdown: ["models": 14_000_000_000, "caches": 200_000_000], freshness: "Live (Demo)", risk: .requiresVerification, reviewNote: "Downloaded models can be re-pulled anytime.", isInstalledApp: true, downloadableBytes: 14_200_000_000, userDataBytes: 0, isPartialEstimate: false, pathSizes: ["/Demo/AI Models/ollama": 14_200_000_000]),
            AIToolReport(id: "codex", name: "Codex", installed: true, totalBytes: 6_800_000_000, worktreeCount: 5, managedDirs: ["/Demo/.codex/worktrees"], breakdown: ["worktrees": 4_200_000_000, "runtimes": 1_500_000_000, "history": 1_100_000_000], freshness: "Live (Demo)", risk: .requiresVerification, reviewNote: "Check merged worktrees before removing.", isInstalledApp: true, downloadableBytes: 1_500_000_000, userDataBytes: 5_300_000_000, isPartialEstimate: true, pathSizes: ["/Demo/.codex/worktrees": 6_800_000_000]),
            AIToolReport(id: "antigravity", name: "Antigravity", installed: true, totalBytes: 5_400_000_000, worktreeCount: 3, managedDirs: ["/Demo/.gemini/antigravity"], breakdown: ["worktrees": 3_400_000_000, "history": 1_400_000_000, "caches": 600_000_000], freshness: "Live (Demo)", risk: .protected, reviewNote: "Preserve conversation history and artifacts.", isInstalledApp: true, downloadableBytes: 600_000_000, userDataBytes: 4_800_000_000, isPartialEstimate: false, pathSizes: ["/Demo/.gemini/antigravity": 5_400_000_000]),
            AIToolReport(id: "cursor", name: "Cursor", installed: true, totalBytes: 3_100_000_000, worktreeCount: 0, managedDirs: ["/Demo/Library/Application Support/Cursor"], breakdown: ["caches": 2_200_000_000, "runtimes": 900_000_000], freshness: "Live (Demo)", risk: .requiresVerification, reviewNote: "Extension caches rebuild automatically.", isInstalledApp: true, downloadableBytes: 3_100_000_000, userDataBytes: 0, isPartialEstimate: false, pathSizes: ["/Demo/Library/Application Support/Cursor": 3_100_000_000]),
            AIToolReport(id: "vscode", name: "VS Code", installed: true, totalBytes: 2_600_000_000, worktreeCount: 0, managedDirs: ["/Demo/.vscode"], breakdown: ["runtimes": 1_800_000_000, "caches": 800_000_000], freshness: "Live (Demo)", risk: .requiresVerification, reviewNote: "Review unused extensions.", isInstalledApp: true, downloadableBytes: 2_600_000_000, userDataBytes: 0, isPartialEstimate: false, pathSizes: ["/Demo/.vscode": 2_600_000_000]),
            AIToolReport(id: "lmstudio", name: "LM Studio", installed: false, totalBytes: 4_100_000_000, worktreeCount: 0, managedDirs: ["/Demo/.lmstudio"], breakdown: ["runtimes": 2_900_000_000, "models": 1_200_000_000], freshness: "Live (Demo)", risk: .requiresVerification, reviewNote: "Check active backends before removing.", isInstalledApp: false, downloadableBytes: 4_100_000_000, userDataBytes: 0, isPartialEstimate: false, pathSizes: ["/Demo/.lmstudio": 4_100_000_000]),
        ]
    }

    static func demoProjects() -> [ProjectReport] {
        [
            ProjectReport(name: "Atlas Web", path: "/Demo/Projects/Atlas Web", isGitRepo: true, isLinkedWorktree: false, techStack: "TypeScript • Next.js", branch: "main", modifiedCount: 2, untrackedCount: 1, stagedCount: 0, worktrees: [WorktreeSummary(name: "feat-pricing", path: "/Demo/Worktrees/atlas-pricing", branch: "feat/pricing", isDetached: false, isPrunable: false)], repoBytes: 620_000_000, dependencyBytes: 2_400_000_000, buildOutputBytes: 1_100_000_000, lastActivity: Date().addingTimeInterval(-3600 * 5)),
            ProjectReport(name: "Pulse Mobile", path: "/Demo/Projects/Pulse Mobile", isGitRepo: true, isLinkedWorktree: false, techStack: "Swift • React Native", branch: "develop", modifiedCount: 0, untrackedCount: 0, stagedCount: 0, worktrees: [WorktreeSummary(name: "ui-polish", path: "/Demo/Worktrees/pulse-ui", branch: "fix/ui-polish", isDetached: false, isPrunable: false)], repoBytes: 980_000_000, dependencyBytes: 3_600_000_000, buildOutputBytes: 2_900_000_000, lastActivity: Date().addingTimeInterval(-86400)),
            ProjectReport(name: "Nova API", path: "/Demo/Projects/Nova API", isGitRepo: true, isLinkedWorktree: false, techStack: "Go • PostgreSQL", branch: "main", modifiedCount: 0, untrackedCount: 0, stagedCount: 1, worktrees: [], repoBytes: 340_000_000, dependencyBytes: 420_000_000, buildOutputBytes: 180_000_000, lastActivity: Date().addingTimeInterval(-86400 * 3)),
            ProjectReport(name: "Canvas Studio", path: "/Demo/Projects/Canvas Studio", isGitRepo: true, isLinkedWorktree: false, techStack: "Rust • WebAssembly", branch: "feat/renderer", modifiedCount: 4, untrackedCount: 0, stagedCount: 0, worktrees: [], repoBytes: 510_000_000, dependencyBytes: 1_200_000_000, buildOutputBytes: 3_400_000_000, lastActivity: Date().addingTimeInterval(-3600 * 14)),
            ProjectReport(name: "Orion CLI", path: "/Demo/Projects/Orion CLI", isGitRepo: true, isLinkedWorktree: false, techStack: "Python", branch: "main", modifiedCount: 0, untrackedCount: 0, stagedCount: 0, worktrees: [], repoBytes: 120_000_000, dependencyBytes: 280_000_000, buildOutputBytes: 60_000_000, lastActivity: Date().addingTimeInterval(-86400 * 7)),
            ProjectReport(name: "Lumen Design System", path: "/Demo/Projects/Lumen Design System", isGitRepo: true, isLinkedWorktree: false, techStack: "TypeScript • Astro", branch: "main", modifiedCount: 0, untrackedCount: 2, stagedCount: 0, worktrees: [], repoBytes: 290_000_000, dependencyBytes: 880_000_000, buildOutputBytes: 240_000_000, lastActivity: Date().addingTimeInterval(-86400 * 2)),
        ]
    }

    static func demoDevTools() -> [DevToolReport] {
        [
            DevToolReport(id: "git", name: "Git", status: "installed", version: "2.49.0", storageBytes: nil, note: "System command-line tools", category: "Core"),
            DevToolReport(id: "node", name: "Node.js", status: "installed", version: "v22.14.0", storageBytes: 240_000_000, note: "JavaScript runtime", category: "Runtime"),
            DevToolReport(id: "swift", name: "Swift", status: "installed", version: "6.2", storageBytes: nil, note: "Native macOS toolchain", category: "Toolchain"),
            DevToolReport(id: "docker", name: "Docker", status: "stopped", version: "27.5.1", storageBytes: 6_400_000_000, note: "Local containers", category: "Containers"),
            DevToolReport(id: "python", name: "Python", status: "installed", version: "3.13.1", storageBytes: 180_000_000, note: "Homebrew installation", category: "Runtime"),
            DevToolReport(id: "flutter", name: "Flutter", status: "installed", version: "3.29.0", storageBytes: 3_600_000_000, note: "Cross-platform SDK", category: "Mobile"),
        ]
    }

    static func demoServices(now: Date) -> [ServiceReport] {
        [
            ServiceReport(id: "postgres", name: "PostgreSQL", detected: true, running: true, version: "17.2", uptime: "4d 6h", cpuPercent: 0.4, memoryBytes: 184_000_000, logBytes: 420_000, logPath: "/Demo/var/log/postgresql.log", checkedAt: now, statusSource: "process_table"),
            ServiceReport(id: "redis", name: "Redis", detected: true, running: true, version: "Unknown", uptime: "4d 6h", cpuPercent: 0.1, memoryBytes: 28_000_000, logBytes: 85_000, logPath: "/Demo/var/log/redis.log", checkedAt: now, statusSource: "process_table"),
            ServiceReport(id: "nginx", name: "Nginx", detected: true, running: false, version: "Unknown", uptime: nil, cpuPercent: nil, memoryBytes: nil, logBytes: 12_000_000, logPath: "/Demo/var/log/nginx.log", checkedAt: now, statusSource: "binary_probe"),
        ]
    }

    static func demoCleanupItems(now: Date) -> [CleanupPlanItem] {
        [
            CleanupPlanItem(id: "c1", title: "Gradle / npm / uv Regenerable Caches", path: "/Demo/Library/Caches/packages", estimatedBytes: 8_200_000_000, category: "Caches", risk: .lowRiskReview, reason: "Verified regenerable build & package caches. Related tools are idle.", reproducibility: "100% regenerable", dependencies: "Internet connection on reinstall", officialMethod: "Move to Trash or use each package manager's cache clean command.", recoveryNote: "No source files, lockfiles, or user data affected.", lastMeasured: now, isGuaranteedSafe: true, relatedProcessRunning: false),
            CleanupPlanItem(id: "c2", title: "Old Screen Recording Exports", path: "/Demo/Movies/Exports", estimatedBytes: 6_400_000_000, category: "Media", risk: .requiresVerification, reason: "Large video files older than 30 days.", reproducibility: "Not reproducible if originals are deleted", dependencies: "Verify deliverables are backed up", officialMethod: "Review in Finder and archive or remove manually.", recoveryNote: "Keep approved masters.", lastMeasured: now),
            CleanupPlanItem(id: "c3", title: "Idle Local AI Model (7B)", path: "/Demo/AI Models/open-model-7b-q4.gguf", estimatedBytes: 4_680_000_000, category: "AI Tools", risk: .requiresVerification, reason: "Public model weights downloadable from the model registry — review before removing.", reproducibility: "Downloadable", dependencies: "Local AI runtime", officialMethod: "Remove through your AI runtime CLI.", recoveryNote: "Re-download anytime.", lastMeasured: now),
            CleanupPlanItem(id: "c4", title: "Xcode DerivedData Cache", path: "/Demo/Library/Developer/Xcode/DerivedData", estimatedBytes: 2_900_000_000, category: "Caches", risk: .lowRiskReview, reason: "Compiled build intermediates that Xcode regenerates automatically.", reproducibility: "100% regenerable", dependencies: "Xcode is idle", officialMethod: "Move to Trash or clean build folder in Xcode.", recoveryNote: "Next build will take slightly longer.", lastMeasured: now, isGuaranteedSafe: true, relatedProcessRunning: false),
            CleanupPlanItem(id: "c5", title: "Active Project Documents", path: "/Demo/Documents", estimatedBytes: 42_000_000_000, category: "Documents", risk: .protected, reason: "User documents are always protected.", reproducibility: "Unique user data", dependencies: "Protected", officialMethod: "Protected — never suggested for deletion.", recoveryNote: "Do not delete.", lastMeasured: now),
        ]
    }

    static func demoInstalledApps() -> [InstalledAppReport] {
        [
            InstalledAppReport(
                name: "Figma Studio",
                bundleID: "com.example.figma",
                version: "124.2.0",
                bundlePath: "/Demo/Applications/Figma Studio.app",
                appSizeBytes: 620_000_000,
                leftovers: [
                    AppLeftoverItem(path: "/Demo/Library/Application Support/Figma", kind: "Application Support", sizeBytes: 1_240_000_000),
                    AppLeftoverItem(path: "/Demo/Library/Caches/com.example.figma", kind: "Cache", sizeBytes: 480_000_000),
                    AppLeftoverItem(path: "/Demo/Library/Preferences/com.example.figma.plist", kind: "Preferences", sizeBytes: 24_000),
                ],
                isRunning: false,
                isUserApp: true
            ),
            InstalledAppReport(
                name: "Video Cutter Pro",
                bundleID: "com.example.videocutter",
                version: "3.8.1",
                bundlePath: "/Demo/Applications/Video Cutter Pro.app",
                appSizeBytes: 1_180_000_000,
                leftovers: [
                    AppLeftoverItem(path: "/Demo/Library/Caches/com.example.videocutter", kind: "Cache", sizeBytes: 860_000_000),
                    AppLeftoverItem(path: "/Demo/Library/Containers/com.example.videocutter", kind: "Container", sizeBytes: 340_000_000),
                ],
                isRunning: false,
                isUserApp: true
            ),
            InstalledAppReport(
                name: "Chat Hub",
                bundleID: "com.example.chathub",
                version: "5.2.0",
                bundlePath: "/Demo/Applications/Chat Hub.app",
                appSizeBytes: 410_000_000,
                leftovers: [
                    AppLeftoverItem(path: "/Demo/Library/Application Support/ChatHub", kind: "Application Support", sizeBytes: 290_000_000),
                ],
                isRunning: true,
                isUserApp: true
            ),
        ]
    }

    static func demoStartupItems() -> [StartupItemReport] {
        [
            StartupItemReport(label: "com.example.updater", plistPath: "/Demo/Library/LaunchAgents/com.example.updater.plist", executable: "/Demo/bin/updater --check", scope: "user", isEnabled: true, isLoaded: true, runAtLoad: true, keepAlive: false),
            StartupItemReport(label: "com.example.cloudsync", plistPath: "/Demo/Library/LaunchAgents/com.example.cloudsync.plist", executable: "/Demo/Applications/CloudSync.app/Contents/MacOS/CloudSync", scope: "user", isEnabled: true, isLoaded: true, runAtLoad: true, keepAlive: true),
            StartupItemReport(label: "com.example.telemetry.disabled", plistPath: "/Demo/Library/LaunchAgents/com.example.telemetry.plist.disabled", executable: "/Demo/bin/telemetry", scope: "user", isEnabled: false, isLoaded: false, runAtLoad: false, keepAlive: false),
        ]
    }
}
