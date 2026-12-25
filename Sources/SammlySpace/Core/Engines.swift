import CryptoKit
import Darwin
import Foundation

// MARK: - APFS Accounting Engine (Lightweight capacity check + Async Pipe-Draining plist query)

enum VolumeAccountingEngine {
    static func availableVolumes() -> [VolumeChoice] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
            .volumeIsRemovableKey,
            .volumeIsInternalKey,
            .volumeIsLocalKey,
        ]
        guard let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) else {
            return []
        }
        return urls.compactMap { url in
            guard let vals = try? url.resourceValues(forKeys: Set(keys)),
                  vals.volumeIsLocal ?? true else {
                return nil
            }
            let name = vals.volumeName ?? url.lastPathComponent
            let total = Int64(vals.volumeTotalCapacity ?? 0)
            let avail = Int64(vals.volumeAvailableCapacityForImportantUsage ?? Int64(vals.volumeAvailableCapacity ?? 0))
            let isInternal = vals.volumeIsInternal ?? (url.path == "/" || url.path == "/System/Volumes/Data")
            return VolumeChoice(
                name: name,
                path: url.path,
                totalBytes: total,
                availableBytes: max(0, avail),
                isExternal: !isInternal,
                isRemovable: vals.volumeIsRemovable ?? false
            )
        }
    }

    /// Ultra-lightweight capacity refresh (no subprocesses, no directory traversal). Safe for Menu Bar timer.
    static func quickCapacity(volumePath: String) -> (totalBytes: Int64, freeBytes: Int64, usedFraction: Double)? {
        let resolvedPath = (volumePath == "/") ? "/System/Volumes/Data" : volumePath
        var fs = statfs()
        guard statfs(resolvedPath, &fs) == 0 else { return nil }
        let bs = Int64(fs.f_bsize)
        let total = Int64(fs.f_blocks) &* bs
        let avail = Int64(fs.f_bavail) &* bs
        guard total > 0 else { return nil }
        let used = max(0, total - avail)
        return (total, avail, min(1.0, max(0.0, Double(used) / Double(total))))
    }

    static func inspect(volumePath: String) -> APFSAccounting {
        let targetURL = URL(fileURLWithPath: volumePath)
        let resolvedPath = (volumePath == "/") ? "/System/Volumes/Data" : volumePath

        // Resolve exact BSD device identifier via statfs (e.g. "/dev/disk3s5" -> "disk3s5")
        // because modern macOS `diskutil apfs list -plist` omits `MountPoint` and uses `CapacityInUse`.
        var targetBSDName: String? = nil
        var statBuf = statfs()
        if statfs(resolvedPath, &statBuf) == 0 {
            let mntFrom = String(cString: withUnsafePointer(to: &statBuf.f_mntfromname) {
                $0.withMemoryRebound(to: CChar.self, capacity: 1024) { $0 }
            })
            let last = URL(fileURLWithPath: mntFrom).lastPathComponent
            if !last.isEmpty { targetBSDName = last }
        }

        if let plistData = runCommandData("/usr/sbin/diskutil", ["apfs", "list", "-plist"], timeout: 8.0),
           let obj = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any],
           let containers = obj["Containers"] as? [[String: Any]] {
            // Find exact container match first (DeviceIdentifier or MountPoint), then fallback to Data role for boot volume.
            var matchedContainer: [String: Any]? = nil
            for c in containers {
                guard let vols = c["Volumes"] as? [[String: Any]] else { continue }
                let matchesExact = vols.contains { v in
                    let mp = v["MountPoint"] as? String ?? ""
                    let dev = v["DeviceIdentifier"] as? String ?? ""
                    if !mp.isEmpty && (mp == resolvedPath || mp == volumePath) { return true }
                    if let targetDev = targetBSDName, !dev.isEmpty && dev == targetDev { return true }
                    return false
                }
                if matchesExact {
                    matchedContainer = c
                    break
                }
            }
            if matchedContainer == nil && (volumePath == "/" || resolvedPath == "/System/Volumes/Data") {
                matchedContainer = containers
                    .filter { c in
                        let vols = (c["Volumes"] as? [[String: Any]]) ?? []
                        return vols.contains { v in
                            ((v["Roles"] as? [String]) ?? []).contains("Data")
                        }
                    }
                    .max { a, b in
                        ((a["CapacityCeiling"] as? NSNumber)?.int64Value ?? 0) < ((b["CapacityCeiling"] as? NSNumber)?.int64Value ?? 0)
                    }
            }

            if let c = matchedContainer,
               let vols = c["Volumes"] as? [[String: Any]],
               let ceiling = (c["CapacityCeiling"] as? NSNumber)?.int64Value,
               let free = (c["CapacityFree"] as? NSNumber)?.int64Value {
                var selectedUsed: Int64 = 0
                var selectedName = targetURL.lastPathComponent
                var others: [APFSVolumeSlice] = []
                for v in vols {
                    let consumed = (v["CapacityInUse"] as? NSNumber)?.int64Value
                        ?? (v["CapacityConsumed"] as? NSNumber)?.int64Value
                        ?? 0
                    let name = v["Name"] as? String ?? "Volume"
                    let dev = v["DeviceIdentifier"] as? String ?? name
                    let mp = v["MountPoint"] as? String ?? ""
                    let roles = (v["Roles"] as? [String]) ?? []
                    let isSel: Bool = {
                        if let targetDev = targetBSDName, !dev.isEmpty && dev == targetDev { return true }
                        if !mp.isEmpty && (mp == resolvedPath || mp == volumePath) { return true }
                        if targetBSDName == nil && roles.contains("Data") && (volumePath == "/" || resolvedPath == "/System/Volumes/Data") { return true }
                        return false
                    }()
                    if isSel {
                        selectedUsed = consumed
                        selectedName = name
                    } else {
                        others.append(APFSVolumeSlice(device: dev, name: name, consumedBytes: consumed, isSelectedDataVolume: false))
                    }
                }
                let sumVols = selectedUsed + others.reduce(0) { $0 + $1.consumedBytes }
                let overhead = max(0, (ceiling - free) - sumVols)
                let vals = try? targetURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey, .volumeIsInternalKey])
                let importantFree = vals?.volumeAvailableCapacityForImportantUsage ?? Int64(vals?.volumeAvailableCapacity ?? 0)
                let purgeable = importantFree > free ? (importantFree - free) : nil
                return APFSAccounting(
                    containerReference: c["ContainerReference"] as? String ?? "apfs",
                    containerCeilingBytes: ceiling,
                    selectedVolumeName: selectedName,
                    selectedVolumePath: resolvedPath,
                    selectedVolumeUsedBytes: selectedUsed,
                    otherVolumes: others.sorted { $0.consumedBytes > $1.consumedBytes },
                    containerOverheadBytes: overhead,
                    freeUnallocatedBytes: free,
                    purgeableEstimateBytes: purgeable,
                    isExternal: !(vals?.volumeIsInternal ?? true),
                    source: "live_apfs"
                )
            }
        }

        // Fallback via statfs (non-APFS / external FAT/exFAT drives)
        var fs = statfs()
        if statfs(targetURL.path, &fs) == 0 {
            let bs = Int64(fs.f_bsize)
            let total = Int64(fs.f_blocks) &* bs
            let avail = Int64(fs.f_bavail) &* bs
            let used = max(0, total - Int64(fs.f_bfree) &* bs)
            return APFSAccounting(
                containerReference: String(cString: withUnsafePointer(to: &fs.f_mntfromname) {
                    $0.withMemoryRebound(to: CChar.self, capacity: 1024) { $0 }
                }),
                containerCeilingBytes: total,
                selectedVolumeName: targetURL.lastPathComponent.isEmpty ? "Disk" : targetURL.lastPathComponent,
                selectedVolumePath: targetURL.path,
                selectedVolumeUsedBytes: used,
                otherVolumes: [],
                containerOverheadBytes: max(0, total - used - avail),
                freeUnallocatedBytes: avail,
                purgeableEstimateBytes: nil,
                isExternal: !(volumePath == "/" || volumePath == "/System/Volumes/Data"),
                source: "live_statfs"
            )
        }

        return APFSAccounting(
            containerReference: "unavailable",
            containerCeilingBytes: 0,
            selectedVolumeName: targetURL.lastPathComponent,
            selectedVolumePath: volumePath,
            selectedVolumeUsedBytes: 0,
            otherVolumes: [],
            containerOverheadBytes: 0,
            freeUnallocatedBytes: 0,
            purgeableEstimateBytes: nil,
            isExternal: false,
            source: "unavailable"
        )
    }

    /// Runs a subprocess while draining stdout & stderr concurrently off the caller's MainActor (prevents pipe deadlocks).
    static func runCommandData(_ exe: String, _ args: [String], cwd: String? = nil, timeout: Double = 8.0, mergeStderr: Bool = false) -> Data? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        if let cwd = cwd { p.currentDirectoryURL = URL(fileURLWithPath: cwd) }
        let outPipe = Pipe()
        let errPipe = Pipe()
        p.standardOutput = outPipe
        p.standardError = errPipe

        let outBuf = DataBox()
        let errBuf = DataBox()
        let ioGroup = DispatchGroup()
        let done = DispatchSemaphore(value: 0)

        p.terminationHandler = { _ in done.signal() }
        do {
            try p.run()
        } catch {
            return nil
        }

        ioGroup.enter()
        DispatchQueue.global(qos: .utility).async {
            outBuf.data = outPipe.fileHandleForReading.readDataToEndOfFile()
            ioGroup.leave()
        }
        ioGroup.enter()
        DispatchQueue.global(qos: .utility).async {
            errBuf.data = errPipe.fileHandleForReading.readDataToEndOfFile()
            ioGroup.leave()
        }

        if done.wait(timeout: .now() + timeout) == .timedOut {
            p.terminate()
            _ = done.wait(timeout: .now() + 1.0)
            return nil
        }
        _ = ioGroup.wait(timeout: .now() + 2.0)

        if mergeStderr {
            var merged = outBuf.data
            if !errBuf.data.isEmpty {
                merged.append(Data([0x0A]))
                merged.append(errBuf.data)
            }
            return merged
        }
        return outBuf.data
    }

    private final class DataBox: @unchecked Sendable {
        var data = Data()
    }
}

// MARK: - Cooperative Cancellation Token

final class ScanToken: @unchecked Sendable {
    private let lock = NSLock()
    private var _cancelled = false
    func cancel() { lock.lock(); _cancelled = true; lock.unlock() }
    var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return _cancelled }
}

// MARK: - Canonical File Identity (dev + inode deduplication across overlapping roots & hardlinks)

enum FileIdentityHelper {
    static func canonicalFileID(for url: URL) -> String? {
        var st = stat()
        guard lstat(url.path, &st) == 0 else { return nil }
        return "\(st.st_dev):\(st.st_ino)"
    }
}

// MARK: - Native Swift Directory Scanner (Single-Counted, Policy-Unified, Depth & Limit Bounded)

struct MultiRootScanResult: Equatable {
    var roots: [ExplorerNode]
    var categoryBytes: [String: Int64]
    var dirSizes: [String: Int64]
    var totalLogicalBytes: Int64
    var totalAllocatedBytes: Int64
    var totalUniqueFiles: Int
    var permissionDeniedCount: Int
    var skippedCloudCount: Int
    var errorsCount: Int
    var coveragePartial: Bool
}

struct ScanProgressUpdate: Sendable {
    var filesScanned: Int
    var bytesScanned: Int64
    var currentFolder: String
    var stage: String
}

enum NativeScannerEngine {
    static func isSensitivePath(_ url: URL) -> Bool {
        ScanPolicy().isSensitive(url)
    }

    static func classifyCategory(for url: URL) -> StorageCategory {
        let p = url.path.lowercased()
        if p.contains("/applications") || p.hasSuffix(".app") { return .applications }
        if p.contains("/caches") || p.contains("/.cache") || p.contains("deriveddata") { return .caches }
        if p.contains("/.ollama") || p.contains("/.lmstudio") || p.contains("/.codex") || p.contains("/.gemini") || p.contains("/.claude") || p.contains("ai model") { return .aiTools }
        if p.contains("node_modules") || p.contains("/.gradle") || p.contains("/android") || p.contains("/flutter") || p.contains("/developer") || p.contains("/projects") { return .development }
        if p.contains("/movies") || p.contains("/pictures") || p.contains("/music") || p.contains("/photos") { return .media }
        if p.contains("/documents") || p.contains("/desktop") || p.contains("/downloads") { return .documents }
        return .other
    }

    /// Scans one or more roots while counting every unique physical file `(st_dev, st_ino)` EXACTLY ONCE
    /// across overlapping roots and hardlinks. Categories are accumulated strictly from deduplicated files!
    static func scanMultipleRoots(
        roots: [URL],
        maxDepth: Int = 2,
        fileLimitPerDir: Int = 50_000,
        policy: ScanPolicy = ScanPolicy(),
        token: ScanToken = ScanToken(),
        onProgress: ((ScanProgressUpdate) -> Void)? = nil
    ) -> MultiRootScanResult {
        var seenFileIDs = Set<String>()
        var categoryTotals: [String: Int64] = [:]
        var dirSizes: [String: Int64] = [:]
        var totalLogical: Int64 = 0
        var totalAllocated: Int64 = 0
        var totalFiles = 0
        var permErrors = 0
        var skippedCloud = 0
        var ioErrors = 0
        var partial = false
        var rootNodes: [ExplorerNode] = []
        var lastEmitTime: CFAbsoluteTime = 0
        var activeFolder: String = ""

        func emitProgress(folder: String? = nil, force: Bool = false) {
            if let f = folder { activeFolder = f }
            guard let cb = onProgress else { return }
            let now = CFAbsoluteTimeGetCurrent()
            if !force && (now - lastEmitTime) < 0.065 { return }
            lastEmitTime = now
            cb(ScanProgressUpdate(
                filesScanned: totalFiles,
                bytesScanned: totalAllocated,
                currentFolder: activeFolder,
                stage: "scanning"
            ))
        }

        // Sort roots shallowest-first so canonical parent trees claim overlapping child files cleanly
        let normalizedRoots = roots
            .map { URL(fileURLWithPath: ScanPolicy.normalizePath($0.path)) }
            .reduce(into: [URL]()) { acc, u in
                if !acc.contains(where: { $0.path == u.path }) { acc.append(u) }
            }
            .sorted { $0.path.count < $1.path.count }

        let keys: Set<URLResourceKey> = [
            .isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey,
            .fileSizeKey, .totalFileAllocatedSizeKey,
            .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey,
        ]

        func recordUniqueFile(_ url: URL, vals: URLResourceValues) -> (logical: Int64, alloc: Int64, counted: Bool) {
            if policy.isExcluded(url.path) || policy.isInsideGitInternals(url.path) || policy.isSensitive(url) {
                return (0, 0, false)
            }
            if let fid = FileIdentityHelper.canonicalFileID(for: url) {
                if seenFileIDs.contains(fid) {
                    return (0, 0, false)
                }
                seenFileIDs.insert(fid)
            }
            let l = Int64(vals.fileSize ?? 0)
            let a = Int64(vals.totalFileAllocatedSize ?? Int(l))
            let cat = classifyCategory(for: url)
            categoryTotals[cat.rawValue, default: 0] += a
            totalLogical += l
            totalAllocated += a
            totalFiles += 1
            if totalFiles % 25 == 0 {
                emitProgress()
            }
            return (l, a, true)
        }

        func fastSum(_ url: URL, allowedRoot: String) -> (logical: Int64, alloc: Int64, count: Int, restricted: Bool, hitLimit: Bool) {
            if token.isCancelled || policy.isExcluded(url.path) || policy.isInsideGitInternals(url.path) {
                return (0, 0, 0, false, false)
            }
            let fm = FileManager.default
            guard let en = fm.enumerator(
                at: url,
                includingPropertiesForKeys: Array(keys),
                options: [],
                errorHandler: { _, _ in
                    ioErrors += 1
                    partial = true
                    return true
                }
            ) else {
                permErrors += 1
                partial = true
                return (0, 0, 0, true, false)
            }
            var lSum: Int64 = 0, aSum: Int64 = 0, count = 0, scannedEntries = 0, hitLimit = false
            var shouldBreak = false
            while !shouldBreak {
                autoreleasepool {
                    guard let f = en.nextObject() as? URL else {
                        shouldBreak = true
                        return
                    }
                    if token.isCancelled { partial = true; shouldBreak = true; return }
                    if policy.isExcluded(f.path) || policy.isInsideGitInternals(f.path) {
                        en.skipDescendants()
                        return
                    }
                    scannedEntries += 1
                    if fileLimitPerDir > 0 && scannedEntries > fileLimitPerDir {
                        hitLimit = true
                        partial = true
                        en.skipDescendants()
                        shouldBreak = true
                        return
                    }
                    guard let v = try? f.resourceValues(forKeys: keys) else {
                        ioErrors += 1
                        partial = true
                        return
                    }
                    if v.isSymbolicLink == true {
                        if policy.skipSymlinks || ScanPolicy.symlinkEscapesRoot(linkURL: f, allowedRoot: allowedRoot) {
                            en.skipDescendants()
                            return
                        }
                        return
                    }
                    if policy.skipCloudPlaceholders && v.isUbiquitousItem == true && v.ubiquitousItemDownloadingStatus == .notDownloaded {
                        skippedCloud += 1
                        return
                    }
                    if v.isRegularFile == true {
                        let rec = recordUniqueFile(f, vals: v)
                        if rec.counted {
                            lSum += rec.logical
                            aSum += rec.alloc
                            count += 1
                            if count % 40 == 0 {
                                emitProgress(folder: f.deletingLastPathComponent().path)
                            }
                        }
                    }
                }
            }
            return (lSum, aSum, count, false, hitLimit)
        }

        func walk(_ url: URL, depth: Int, allowedRoot: String) -> ExplorerNode {
            let normPath = ScanPolicy.normalizePath(url.path)
            emitProgress(folder: normPath)
            if token.isCancelled {
                partial = true
                return ExplorerNode(name: url.lastPathComponent, path: normPath, logicalBytes: 0, allocatedBytes: 0, category: classifyCategory(for: url), isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 0, growthBytes: nil, coveragePartial: true)
            }
            if policy.isExcluded(normPath) || policy.isInsideGitInternals(normPath) {
                return ExplorerNode(name: url.lastPathComponent, path: normPath, logicalBytes: 0, allocatedBytes: 0, category: classifyCategory(for: url), isDirectory: true, permissionRestricted: false, skippedCloudPlaceholders: 0, children: [], fileCount: 0, growthBytes: nil, coveragePartial: false)
            }

            let fm = FileManager.default
            guard let items = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: Array(keys), options: []) else {
                permErrors += 1
                partial = true
                return ExplorerNode(name: url.lastPathComponent.isEmpty ? normPath : url.lastPathComponent, path: normPath, logicalBytes: 0, allocatedBytes: 0, category: classifyCategory(for: url), isDirectory: true, permissionRestricted: true, skippedCloudPlaceholders: 0, children: [], fileCount: 0, growthBytes: nil, coveragePartial: true)
            }

            var logicalSum: Int64 = 0
            var allocSum: Int64 = 0
            var fileCount = 0
            var nodePartial = false
            var childNodes: [ExplorerNode] = []
            let preCloud = skippedCloud

            for item in items {
                if token.isCancelled { nodePartial = true; partial = true; break }
                if policy.isExcluded(item.path) || policy.isInsideGitInternals(item.path) { continue }
                guard let vals = try? item.resourceValues(forKeys: keys) else {
                    permErrors += 1
                    nodePartial = true
                    partial = true
                    continue
                }
                if vals.isSymbolicLink == true { continue }
                if policy.skipCloudPlaceholders && vals.isUbiquitousItem == true && vals.ubiquitousItemDownloadingStatus == .notDownloaded {
                    skippedCloud += 1
                    continue
                }
                if vals.isDirectory == true {
                    if depth < maxDepth {
                        let sub = walk(item, depth: depth + 1, allowedRoot: allowedRoot)
                        logicalSum += sub.logicalBytes
                        allocSum += sub.allocatedBytes
                        fileCount += sub.fileCount
                        if sub.coveragePartial { nodePartial = true }
                        childNodes.append(sub)
                    } else {
                        let sub = fastSum(item, allowedRoot: allowedRoot)
                        logicalSum += sub.logical
                        allocSum += sub.alloc
                        fileCount += sub.count
                        if sub.hitLimit || sub.restricted { nodePartial = true }
                        childNodes.append(ExplorerNode(
                            name: item.lastPathComponent,
                            path: ScanPolicy.normalizePath(item.path),
                            logicalBytes: sub.logical,
                            allocatedBytes: sub.alloc,
                            category: classifyCategory(for: item),
                            isDirectory: true,
                            permissionRestricted: sub.restricted,
                            skippedCloudPlaceholders: 0,
                            children: [],
                            fileCount: sub.count,
                            growthBytes: nil,
                            coveragePartial: sub.hitLimit || sub.restricted
                        ))
                    }
                } else if vals.isRegularFile == true {
                    let rec = recordUniqueFile(item, vals: vals)
                    if rec.counted {
                        logicalSum += rec.logical
                        allocSum += rec.alloc
                        fileCount += 1
                        // Include direct files inside the explorer root so detail view & treemap show them too
                        childNodes.append(ExplorerNode(
                            name: item.lastPathComponent,
                            path: ScanPolicy.normalizePath(item.path),
                            logicalBytes: rec.logical,
                            allocatedBytes: rec.alloc,
                            category: classifyCategory(for: item),
                            isDirectory: false,
                            permissionRestricted: false,
                            skippedCloudPlaceholders: 0,
                            children: [],
                            fileCount: 1,
                            growthBytes: nil,
                            coveragePartial: false
                        ))
                    }
                }
            }

            childNodes.sort { $0.allocatedBytes > $1.allocatedBytes }
            let resultNode = ExplorerNode(
                name: url.lastPathComponent.isEmpty ? normPath : url.lastPathComponent,
                path: normPath,
                logicalBytes: logicalSum,
                allocatedBytes: allocSum,
                category: classifyCategory(for: url),
                isDirectory: true,
                permissionRestricted: false,
                skippedCloudPlaceholders: skippedCloud - preCloud,
                children: Array(childNodes.prefix(120)),
                fileCount: fileCount,
                growthBytes: nil,
                coveragePartial: nodePartial
            )
            dirSizes[normPath] = max(dirSizes[normPath] ?? 0, allocSum)
            for ch in resultNode.children where ch.isDirectory {
                dirSizes[ch.path] = max(dirSizes[ch.path] ?? 0, ch.allocatedBytes)
            }
            return resultNode
        }

        for root in normalizedRoots {
            if token.isCancelled { partial = true; break }
            if policy.isExcluded(root.path) { continue }
            let node = walk(root, depth: 0, allowedRoot: root.path)
            rootNodes.append(node)
        }

        return MultiRootScanResult(
            roots: rootNodes,
            categoryBytes: categoryTotals,
            dirSizes: dirSizes,
            totalLogicalBytes: totalLogical,
            totalAllocatedBytes: totalAllocated,
            totalUniqueFiles: totalFiles,
            permissionDeniedCount: permErrors,
            skippedCloudCount: skippedCloud,
            errorsCount: ioErrors,
            coveragePartial: partial || permErrors > 0 || ioErrors > 0
        )
    }

    static func scanDirectory(
        rootURL: URL,
        maxDepth: Int = 2,
        excludedPaths: Set<String> = [],
        fileLimitPerDir: Int = 50_000,
        token: ScanToken = ScanToken()
    ) -> ExplorerNode {
        let policy = ScanPolicy(excludedPaths: excludedPaths)
        let res = scanMultipleRoots(roots: [rootURL], maxDepth: maxDepth, fileLimitPerDir: fileLimitPerDir, policy: policy, token: token)
        return res.roots.first ?? ExplorerNode(
            name: rootURL.lastPathComponent,
            path: ScanPolicy.normalizePath(rootURL.path),
            logicalBytes: 0,
            allocatedBytes: 0,
            category: classifyCategory(for: rootURL),
            isDirectory: true,
            permissionRestricted: false,
            skippedCloudPlaceholders: 0,
            children: [],
            fileCount: 0,
            growthBytes: nil,
            coveragePartial: res.coveragePartial
        )
    }
}

// MARK: - Large File & SHA-256 Duplicate Engine (Policy-Unified, Timeout-Bounded, Verified Complete Reads)

enum DuplicateAndLargeFileEngine {
    static func classifyFileType(_ url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "mp4", "mov", "mkv", "avi", "webm", "m4v": return "video"
        case "zip", "tar", "gz", "tgz", "7z", "rar", "bz2", "xz": return "archive"
        case "pkg", "mpkg", "app": return "installer"
        case "dmg", "iso", "img": return "diskImage"
        case "apk", "aab", "ipa", "jar", "dylib", "a", "wasm": return "devArtifact"
        default: return "other"
        }
    }

    static func scanLargeFiles(
        roots: [URL],
        minBytes: Int64,
        policy: ScanPolicy = ScanPolicy(),
        timeoutSeconds: Double = 60.0,
        token: ScanToken = ScanToken()
    ) -> [LargeFileItem] {
        let deadline = Date().addingTimeInterval(timeoutSeconds)
        var seenFileIDs = Set<String>()
        var results: [LargeFileItem] = []
        let keys: [URLResourceKey] = [
            .isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey,
            .fileSizeKey, .totalFileAllocatedSizeKey, .contentModificationDateKey,
            .linkCountKey, .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey,
        ]

        for root in roots {
            if token.isCancelled || Date() >= deadline { break }
            let normRoot = ScanPolicy.normalizePath(root.path)
            if policy.isExcluded(normRoot) || policy.isInsideGitInternals(normRoot) { continue }
            guard let en = FileManager.default.enumerator(
                at: URL(fileURLWithPath: normRoot),
                includingPropertiesForKeys: keys,
                options: []
            ) else { continue }
            var shouldBreak = false
            while !shouldBreak {
                autoreleasepool {
                    guard let url = en.nextObject() as? URL else {
                        shouldBreak = true
                        return
                    }
                    if token.isCancelled || Date() >= deadline { shouldBreak = true; return }
                    if policy.isExcluded(url.path) || policy.isInsideGitInternals(url.path) || policy.isSensitive(url) {
                        en.skipDescendants()
                        return
                    }
                    guard let vals = try? url.resourceValues(forKeys: Set(keys)) else { return }
                    if vals.isSymbolicLink == true {
                        en.skipDescendants()
                        return
                    }
                    if policy.skipCloudPlaceholders && vals.isUbiquitousItem == true && vals.ubiquitousItemDownloadingStatus == .notDownloaded {
                        return
                    }
                    guard vals.isRegularFile == true else { return }
                    let sz = Int64(vals.fileSize ?? 0)
                    guard sz >= minBytes else { return }
                    var dedup = false
                    if let fid = FileIdentityHelper.canonicalFileID(for: url) {
                        if seenFileIDs.contains(fid) { return }
                        seenFileIDs.insert(fid)
                        dedup = (vals.linkCount ?? 1) > 1
                    }
                    results.append(LargeFileItem(
                        name: url.lastPathComponent,
                        path: ScanPolicy.normalizePath(url.path),
                        sizeBytes: sz,
                        allocatedBytes: Int64(vals.totalFileAllocatedSize ?? Int(sz)),
                        fileType: classifyFileType(url),
                        modifiedAt: vals.contentModificationDate,
                        isHardlinkDeduplicated: dedup
                    ))
                }
            }
        }
        return results.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(150).map { $0 }
    }

    static func findDuplicates(
        roots: [URL],
        minBytes: Int64 = 1_048_576,
        policy: ScanPolicy = ScanPolicy(),
        timeoutSeconds: Double = 90.0,
        token: ScanToken = ScanToken(),
        onFileOpenForHash: ((URL) -> Void)? = nil
    ) -> [DuplicateGroup] {
        findDuplicatesDetailed(
            roots: roots,
            minBytes: minBytes,
            policy: policy,
            timeoutSeconds: timeoutSeconds,
            token: token,
            onFileOpenForHash: onFileOpenForHash
        ).groups
    }

    static func findDuplicatesDetailed(
        roots: [URL],
        minBytes: Int64 = 1_048_576,
        policy: ScanPolicy = ScanPolicy(),
        timeoutSeconds: Double = 90.0,
        token: ScanToken = ScanToken(),
        onFileOpenForHash: ((URL) -> Void)? = nil
    ) -> DuplicateScanOutcome {
        let deadline = Date().addingTimeInterval(timeoutSeconds)
        var bySize: [Int64: [URL]] = [:]
        var seenFileIDs = Set<String>()
        var filesOpened = 0
        var skippedReadErr = 0
        var skippedMod = 0
        var timedOut = false

        let keys: [URLResourceKey] = [
            .isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey,
            .fileSizeKey, .contentModificationDateKey,
            .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey,
        ]

        for root in roots {
            if token.isCancelled { break }
            if Date() >= deadline { timedOut = true; break }
            let normRoot = ScanPolicy.normalizePath(root.path)
            if policy.isExcluded(normRoot) || policy.isInsideGitInternals(normRoot) { continue }
            guard let en = FileManager.default.enumerator(
                at: URL(fileURLWithPath: normRoot),
                includingPropertiesForKeys: keys,
                options: []
            ) else { continue }
            var shouldBreak = false
            while !shouldBreak {
                autoreleasepool {
                    guard let url = en.nextObject() as? URL else {
                        shouldBreak = true
                        return
                    }
                    if token.isCancelled { shouldBreak = true; return }
                    if Date() >= deadline { timedOut = true; shouldBreak = true; return }
                    // Unified policy BEFORE descending or inspecting file contents!
                    if policy.isExcluded(url.path) || policy.isInsideGitInternals(url.path) || policy.isSensitive(url) {
                        en.skipDescendants()
                        return
                    }
                    guard let v = try? url.resourceValues(forKeys: Set(keys)) else { return }
                    if v.isSymbolicLink == true {
                        en.skipDescendants()
                        return
                    }
                    if policy.skipCloudPlaceholders && v.isUbiquitousItem == true && v.ubiquitousItemDownloadingStatus == .notDownloaded {
                        return
                    }
                    guard v.isRegularFile == true else { return }
                    let sz = Int64(v.fileSize ?? 0)
                    guard sz >= minBytes else { return }
                    // Deduplicate overlapping roots & hardlinks by (st_dev, st_ino)
                    if let fid = FileIdentityHelper.canonicalFileID(for: url) {
                        if seenFileIDs.contains(fid) { return }
                        seenFileIDs.insert(fid)
                    }
                    bySize[sz, default: []].append(URL(fileURLWithPath: ScanPolicy.normalizePath(url.path)))
                }
            }
        }

        var groups: [DuplicateGroup] = []
        for (sz, urls) in bySize where urls.count > 1 {
            if token.isCancelled { break }
            if Date() >= deadline { timedOut = true; break }

            // Preliminary 4 KB head comparison (never opens excluded or sensitive files)
            var byPrefix: [Data: [URL]] = [:]
            for u in urls {
                if token.isCancelled { break }
                if Date() >= deadline { timedOut = true; break }
                guard !policy.isExcluded(u.path), !policy.isSensitive(u) else { continue }
                onFileOpenForHash?(u)
                filesOpened += 1
                guard let fh = try? FileHandle(forReadingFrom: u) else {
                    skippedReadErr += 1
                    continue
                }
                do {
                    let head = try fh.read(upToCount: 4096) ?? Data()
                    try? fh.close()
                    let expectedHead = Int(min(sz, 4096))
                    guard head.count == expectedHead else {
                        skippedReadErr += 1
                        continue
                    }
                    byPrefix[head, default: []].append(u)
                } catch {
                    try? fh.close()
                    skippedReadErr += 1
                }
            }

            for (_, cands) in byPrefix where cands.count > 1 {
                if token.isCancelled { break }
                if Date() >= deadline { timedOut = true; break }
                var byHash: [String: [URL]] = [:]
                for u in cands {
                    if token.isCancelled { break }
                    if Date() >= deadline { timedOut = true; break }
                    guard !policy.isExcluded(u.path), !policy.isSensitive(u) else { continue }
                    let preAttrs = try? FileManager.default.attributesOfItem(atPath: u.path)
                    let preMod = preAttrs?[.modificationDate] as? Date
                    let preSize = (preAttrs?[.size] as? NSNumber)?.int64Value
                    guard preSize == sz else {
                        skippedMod += 1
                        continue
                    }
                    onFileOpenForHash?(u)
                    filesOpened += 1
                    guard let digest = sha256HexStrict(url: u, expectedSize: sz, token: token, deadline: deadline) else {
                        skippedReadErr += 1
                        continue
                    }
                    let postAttrs = try? FileManager.default.attributesOfItem(atPath: u.path)
                    let postMod = postAttrs?[.modificationDate] as? Date
                    let postSize = (postAttrs?[.size] as? NSNumber)?.int64Value
                    // Never classify a file modified during hashing as an exact match!
                    if preMod == postMod && postSize == sz {
                        byHash[digest, default: []].append(u)
                    } else {
                        skippedMod += 1
                    }
                }
                for (hash, dupUrls) in byHash where dupUrls.count > 1 {
                    groups.append(DuplicateGroup(
                        sha256Prefix: String(hash.prefix(12)),
                        sizeBytes: sz,
                        filePaths: dupUrls.map(\.path).sorted(),
                        fileType: classifyFileType(dupUrls[0])
                    ))
                }
            }
        }
        return DuplicateScanOutcome(
            groups: groups.sorted { $0.apparentReclaimableBytes > $1.apparentReclaimableBytes },
            filesOpenedForHash: filesOpened,
            skippedReadErrors: skippedReadErr,
            skippedModifiedDuringHash: skippedMod,
            timedOut: timedOut,
            cancelled: token.isCancelled
        )
    }

    /// Reads the entire file verifying exact byte count == expectedSize and zero read errors.
    /// Partial reads, cancellations, timeouts, or I/O errors return `nil`.
    static func sha256HexStrict(url: URL, expectedSize: Int64, token: ScanToken, deadline: Date) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        var hasher = SHA256()
        var totalRead: Int64 = 0
        while true {
            if token.isCancelled || Date() >= deadline { return nil }
            do {
                guard let chunk = try fh.read(upToCount: 1_048_576), !chunk.isEmpty else {
                    break
                }
                totalRead += Int64(chunk.count)
                hasher.update(data: chunk)
            } catch {
                return nil
            }
        }
        guard totalRead == expectedSize else { return nil }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Strict History Diff ("Where Did My Space Go?") & Forecasting

enum DiffEngine {
    static func isCompatible(baseline: SpaceSnapshot, current: SpaceSnapshot) -> Bool {
        guard baseline.id != current.id else { return false }
        guard baseline.isDemo == current.isDemo else { return false }
        guard baseline.volumeID == current.volumeID else { return false }
        guard baseline.scanKind == current.scanKind else { return false }
        guard baseline.maxDepth == current.maxDepth else { return false }
        guard baseline.fileLimitPerDir == current.fileLimitPerDir else { return false }
        let baseRoots = Set(baseline.scanRoots.map(ScanPolicy.normalizePath))
        let currRoots = Set(current.scanRoots.map(ScanPolicy.normalizePath))
        guard baseRoots == currRoots else { return false }
        let baseExcl = Set(baseline.excludedPaths.map(ScanPolicy.normalizePath))
        let currExcl = Set(current.excludedPaths.map(ScanPolicy.normalizePath))
        return baseExcl == currExcl
    }

    static func compare(current: SpaceSnapshot, history: [SpaceSnapshot], period: ComparisonPeriod) -> SpaceDiffResult {
        let compatible = history.filter { isCompatible(baseline: $0, current: current) }
            .sorted { $0.timestamp < $1.timestamp }
        guard !compatible.isEmpty else {
            return SpaceDiffResult(
                comparable: false,
                reason: "No compatible snapshot matches this volume, roots, exclusions, scan kind, depth, and file limit yet.",
                baselineDate: nil,
                currentDate: current.timestamp,
                baselineScanKind: nil,
                currentScanKind: current.scanKind,
                elapsedSeconds: nil,
                netFreeDeltaBytes: 0,
                growingDirs: [],
                shrunkOrRemovedDirs: [],
                newDirs: [],
                missingDirs: [],
                notMeasuredDirs: [],
                newLargeFiles: [],
                largestChanges: [],
                confidence: "none"
            )
        }

        let targetDate: Date
        switch period {
        case .previous: targetDate = compatible.last!.timestamp
        case .last24h: targetDate = current.timestamp.addingTimeInterval(-86_400)
        case .last7d: targetDate = current.timestamp.addingTimeInterval(-86_400 * 7)
        case .last30d: targetDate = current.timestamp.addingTimeInterval(-86_400 * 30)
        }
        let baseline = compatible.min { abs($0.timestamp.timeIntervalSince(targetDate)) < abs($1.timestamp.timeIntervalSince(targetDate)) } ?? compatible.last!
        let elapsed = current.timestamp.timeIntervalSince(baseline.timestamp)
        let netFreeDelta = current.accounting.freeUnallocatedBytes - baseline.accounting.freeUnallocatedBytes

        let baseKeys = Set(baseline.dirSizes.keys)
        let currKeys = Set(current.dirSizes.keys)
        let sharedKeys = baseKeys.intersection(currKeys)

        var growing: [DirGrowthEntry] = []
        var shrunk: [DirGrowthEntry] = []
        var newDirs: [DirGrowthEntry] = []
        var missingDirs: [DirGrowthEntry] = []
        var notMeasured: [String] = []
        var largestChanges: [LargestChangeItem] = []

        for k in sharedKeys {
            let prev = baseline.dirSizes[k] ?? 0
            let curr = current.dirSizes[k] ?? 0
            let entry = DirGrowthEntry(path: k, name: URL(fileURLWithPath: k).lastPathComponent, previousBytes: prev, currentBytes: curr)
            if entry.deltaBytes > 0 {
                growing.append(entry)
                largestChanges.append(LargestChangeItem(path: k, name: entry.name, kind: "grew", previousBytes: prev, currentBytes: curr, deltaBytes: entry.deltaBytes, reason: "Folder grew since baseline scan."))
            } else if entry.deltaBytes < 0 {
                shrunk.append(entry)
                largestChanges.append(LargestChangeItem(path: k, name: entry.name, kind: "shrunk", previousBytes: prev, currentBytes: curr, deltaBytes: entry.deltaBytes, reason: "Folder shrank since baseline scan."))
            }
        }
        for k in currKeys.subtracting(baseKeys) {
            let curr = current.dirSizes[k] ?? 0
            let entry = DirGrowthEntry(path: k, name: URL(fileURLWithPath: k).lastPathComponent, previousBytes: 0, currentBytes: curr)
            newDirs.append(entry)
            largestChanges.append(LargestChangeItem(path: k, name: entry.name, kind: "new", previousBytes: 0, currentBytes: curr, deltaBytes: curr, reason: "Newly observed directory."))
        }
        for k in baseKeys.subtracting(currKeys) {
            let prev = baseline.dirSizes[k] ?? 0
            if current.coveragePartial {
                notMeasured.append(k)
                largestChanges.append(LargestChangeItem(path: k, name: URL(fileURLWithPath: k).lastPathComponent, kind: "notMeasured", previousBytes: prev, currentBytes: 0, deltaBytes: 0, reason: "Not measured in current partial scan."))
            } else {
                let entry = DirGrowthEntry(path: k, name: URL(fileURLWithPath: k).lastPathComponent, previousBytes: prev, currentBytes: 0)
                missingDirs.append(entry)
                largestChanges.append(LargestChangeItem(path: k, name: entry.name, kind: "missing", previousBytes: prev, currentBytes: 0, deltaBytes: -prev, reason: "Absent in current compatible scan."))
            }
        }

        growing.sort { $0.deltaBytes > $1.deltaBytes }
        shrunk.sort { $0.deltaBytes < $1.deltaBytes }
        newDirs.sort { $0.currentBytes > $1.currentBytes }
        missingDirs.sort { $0.previousBytes > $1.previousBytes }
        largestChanges.sort { abs($0.deltaBytes) > abs($1.deltaBytes) }

        let oldLargePaths = Set(baseline.largeFiles.map(\.path))
        let newLarge: [LargeFileItem]
        if baseline.scanKind == .full && current.scanKind == .full {
            newLarge = current.largeFiles.filter { !oldLargePaths.contains($0.path) }
        } else {
            newLarge = []
        }

        let conf = (sharedKeys.count >= 3 && !current.coveragePartial && !baseline.coveragePartial) ? "high" : "partial"
        return SpaceDiffResult(
            comparable: true,
            reason: nil,
            baselineDate: baseline.timestamp,
            currentDate: current.timestamp,
            baselineScanKind: baseline.scanKind,
            currentScanKind: current.scanKind,
            elapsedSeconds: elapsed,
            netFreeDeltaBytes: netFreeDelta,
            growingDirs: growing,
            shrunkOrRemovedDirs: shrunk,
            newDirs: newDirs,
            missingDirs: missingDirs,
            notMeasuredDirs: notMeasured,
            newLargeFiles: newLarge,
            largestChanges: largestChanges,
            confidence: conf
        )
    }

    static func formatElapsed(_ seconds: TimeInterval, lang: AppLanguage) -> String {
        let s = max(0, Int(seconds))
        if s < 60 { return lang == .ar ? "أقل من دقيقة" : "< 1 min" }
        let mins = s / 60
        if mins < 60 { return lang == .ar ? "\(mins) د" : "\(mins) min" }
        let hrs = mins / 60
        if hrs < 48 { return lang == .ar ? "\(hrs) س" : "\(hrs)h" }
        let days = hrs / 24
        return lang == .ar ? "\(days) يوم" : "\(days)d"
    }
}

enum ForecastEngine {
    static func forecast(history: [SpaceSnapshot], warningThresholdBytes: Int64) -> ForecastResult {
        let valid = history.filter { !$0.updateActive }.sorted { $0.timestamp < $1.timestamp }
        guard valid.count >= 3 else {
            return ForecastResult(
                hasEnoughHistory: false,
                avgDailyGrowthBytes: nil,
                avgWeeklyGrowthBytes: nil,
                estimatedDaysToWarning: nil,
                confidence: "insufficient",
                explanationAR: "لا يوجد سجل تاريخي كافٍ بعد — أجرِ 3 فحوصات على الأقل عبر أيام متعددة.",
                explanationEN: "Not enough history yet — collect at least 3 comparable scans over multiple days."
            )
        }
        var slopes: [Double] = []
        for i in 1..<valid.count {
            let dtDays = valid[i].timestamp.timeIntervalSince(valid[i - 1].timestamp) / 86_400.0
            guard dtDays >= 0.5 else { continue }
            let growth = Double(valid[i].accounting.selectedVolumeUsedBytes - valid[i - 1].accounting.selectedVolumeUsedBytes)
            slopes.append(growth / dtDays)
        }
        guard !slopes.isEmpty else {
            return ForecastResult(
                hasEnoughHistory: false,
                avgDailyGrowthBytes: nil,
                avgWeeklyGrowthBytes: nil,
                estimatedDaysToWarning: nil,
                confidence: "insufficient",
                explanationAR: "الفاصل الزمني بين الفحوصات قصير جدًا لبناء توقع موثوق.",
                explanationEN: "Time span between scans is too short for a reliable trend."
            )
        }
        slopes.sort()
        let daily = Int64(slopes[slopes.count / 2])
        let weekly = daily * 7
        let currentFree = valid.last!.accounting.freeUnallocatedBytes
        let daysToWarn: Int? = (daily > 0 && currentFree > warningThresholdBytes)
            ? Int((currentFree - warningThresholdBytes) / max(1, daily))
            : nil
        return ForecastResult(
            hasEnoughHistory: true,
            avgDailyGrowthBytes: daily,
            avgWeeklyGrowthBytes: weekly,
            estimatedDaysToWarning: daysToWarn,
            confidence: slopes.count >= 4 ? "medium" : "low",
            explanationAR: "محسوب محليًا باستخدام وسيط معدل التغير اليومي لاستبعاد القفزات الاستثنائية.",
            explanationEN: "Computed locally using median daily slope to dampen one-off spikes."
        )
    }
}

// MARK: - Smart Cleanup Planner (Read-Only, Component-Boundary Protected, Ancestor/Descendant Safe)

enum CleanupPlannerEngine {
    static func buildPlan(
        targetBytes: Int64,
        candidates: [CleanupPlanItem],
        protectedPaths: Set<String>,
        ignoredIDs: Set<String>
    ) -> [CleanupPlanItem] {
        let normalizedProtected = protectedPaths.map(ScanPolicy.normalizePath).filter { !$0.isEmpty }

        let filtered = candidates.filter { item in
            guard !item.isHistorical else { return false }
            guard item.risk == .lowRiskReview || item.risk == .requiresVerification else { return false }
            guard !ignoredIDs.contains(item.id) else { return false }
            let itemPath = ScanPolicy.normalizePath(item.path)
            guard !itemPath.isEmpty else { return false }
            // Component-boundary protection in BOTH directions:
            // - Item is equal to or inside a protected path (`/tmp/App` protects `/tmp/App/sub`, NOT `/tmp/Apple`!)
            // - Item CONTAINS a protected path (deleting parent would delete protected child!)
            return !normalizedProtected.contains { prot in
                ScanPolicy.isPath(itemPath, insideOrEqual: prot) ||
                ScanPolicy.isPath(prot, strictlyInside: itemPath)
            }
        }.sorted { lhs, rhs in
            let lSafe = lhs.isGuaranteedSafe && !lhs.relatedProcessRunning
            let rSafe = rhs.isGuaranteedSafe && !rhs.relatedProcessRunning
            if lSafe != rSafe { return lSafe }
            if lhs.risk != rhs.risk {
                return lhs.risk == .lowRiskReview
            }
            return lhs.estimatedBytes > rhs.estimatedBytes
        }

        var selected: [CleanupPlanItem] = []
        var usedPaths: [String] = []
        var total: Int64 = 0
        for item in filtered {
            let itemPath = ScanPolicy.normalizePath(item.path)
            // Prevent parent/child overlap double counting using strict path boundaries
            let overlaps = usedPaths.contains { existing in
                ScanPolicy.isPath(itemPath, insideOrEqual: existing) ||
                ScanPolicy.isPath(existing, insideOrEqual: itemPath)
            }
            if overlaps { continue }
            selected.append(item)
            usedPaths.append(itemPath)
            total += item.estimatedBytes
            if total >= targetBytes { break }
        }
        return selected
    }

    /// Returns ONLY verified 100% safe, regenerable, idle, unprotected, non-historical cache IDs for auto-preselection.
    /// Review-required items (large files, worktrees, AI data, backups, running-tool caches) are NEVER auto-checked.
    static func defaultSelectedIDs(
        from candidates: [CleanupPlanItem],
        protectedPaths: Set<String>,
        ignoredIDs: Set<String>
    ) -> Set<String> {
        let normalizedProtected = protectedPaths.map(ScanPolicy.normalizePath).filter { !$0.isEmpty }
        var ids = Set<String>()
        for item in candidates {
            guard item.isGuaranteedSafe,
                  !item.relatedProcessRunning,
                  !item.isHistorical,
                  item.risk == .lowRiskReview,
                  !ignoredIDs.contains(item.id) else { continue }
            let itemPath = ScanPolicy.normalizePath(item.path)
            guard !itemPath.isEmpty else { continue }
            let isProtected = normalizedProtected.contains { prot in
                ScanPolicy.isPath(itemPath, insideOrEqual: prot) ||
                ScanPolicy.isPath(prot, strictlyInside: itemPath)
            }
            if !isProtected {
                ids.insert(item.id)
            }
        }
        return ids
    }
}
