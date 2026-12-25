import AppKit
import Foundation

// MARK: - Modular Read-Only Detectors (Machine-Independent, Home-Relative, Honest Estimates)

enum AIToolsDetector {
    struct Spec {
        let id: String
        let name: String
        let relPaths: [String]
        let appBundles: [String]
        let cliBins: [String]
        let risk: RiskLevel
        let note: String
    }

    static let specs: [Spec] = [
        Spec(id: "codex", name: "Codex", relPaths: [".codex"], appBundles: ["/Applications/Codex.app"], cliBins: ["/opt/homebrew/bin/codex", "/usr/local/bin/codex"], risk: .requiresVerification, note: "Separates caches/worktrees from session history and settings."),
        Spec(id: "antigravity", name: "Antigravity", relPaths: [".gemini/antigravity"], appBundles: ["/Applications/Antigravity.app"], cliBins: [], risk: .protected, note: "Preserve conversation history, artifacts, and memories."),
        Spec(id: "claude-code", name: "Claude Code", relPaths: [".claude"], appBundles: [], cliBins: ["/opt/homebrew/bin/claude", "/usr/local/bin/claude"], risk: .requiresVerification, note: "CLI settings, caches, and project records."),
        Spec(id: "cursor", name: "Cursor", relPaths: ["Library/Application Support/Cursor", ".cursor"], appBundles: ["/Applications/Cursor.app"], cliBins: [], risk: .requiresVerification, note: "Editor settings are user data; only caches rebuild automatically."),
        Spec(id: "windsurf", name: "Windsurf", relPaths: ["Library/Application Support/Windsurf", ".codeium"], appBundles: ["/Applications/Windsurf.app"], cliBins: [], risk: .requiresVerification, note: "IDE cache separated from local extensions and config."),
        Spec(id: "gemini-cli", name: "Gemini CLI", relPaths: [".gemini/gemini-cli", ".gemini/config"], appBundles: [], cliBins: ["/opt/homebrew/bin/gemini"], risk: .requiresVerification, note: "Configuration and plugin storage."),
        Spec(id: "opencode", name: "OpenCode", relPaths: [".local/share/opencode"], appBundles: [], cliBins: ["/opt/homebrew/bin/opencode"], risk: .requiresVerification, note: "Local assistant data."),
        Spec(id: "vscode", name: "VS Code", relPaths: ["Library/Application Support/Code", ".vscode"], appBundles: ["/Applications/Visual Studio Code.app"], cliBins: ["/opt/homebrew/bin/code", "/usr/local/bin/code"], risk: .requiresVerification, note: "Settings and extensions separated from caches."),
        Spec(id: "continue", name: "Continue", relPaths: [".continue"], appBundles: [], cliBins: [], risk: .requiresVerification, note: "Local autocomplete index and configuration."),
        Spec(id: "cline", name: "Cline", relPaths: ["Library/Application Support/Code/User/globalStorage/saoudrizwan.claude-dev"], appBundles: [], cliBins: [], risk: .requiresVerification, note: "Extension task storage."),
        Spec(id: "roo-code", name: "Roo Code", relPaths: ["Library/Application Support/Code/User/globalStorage/rooveterinaryinc.roo-cline"], appBundles: [], cliBins: [], risk: .requiresVerification, note: "Extension task storage."),
        Spec(id: "ollama", name: "Ollama", relPaths: [".ollama"], appBundles: ["/Applications/Ollama.app"], cliBins: ["/opt/homebrew/bin/ollama", "/usr/local/bin/ollama"], risk: .requiresVerification, note: "Only public model weights and caches are re-downloadable."),
        Spec(id: "lmstudio", name: "LM Studio", relPaths: [".lmstudio"], appBundles: ["/Applications/LM Studio.app"], cliBins: [], risk: .requiresVerification, note: "Presets and conversations separated from runtimes/models."),
    ]

    static func detectAll(policy: ScanPolicy = ScanPolicy(), fileLimitPerDir: Int = 8_000, token: ScanToken = ScanToken()) -> [AIToolReport] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let fm = FileManager.default
        return specs.compactMap { spec in
            if token.isCancelled { return nil }
            let appFound = spec.appBundles.contains { fm.fileExists(atPath: $0) }
            let cliFound = spec.cliBins.contains { fm.isExecutableFile(atPath: $0) }
            var foundDirs: [String] = []
            var pathSizes: [String: Int64] = [:]
            var total: Int64 = 0
            var downloadable: Int64 = 0
            var userData: Int64 = 0
            var partial = false
            var wtCount = 0
            var breakdown: [String: Int64] = [:]

            for rel in spec.relPaths {
                let full = home.appendingPathComponent(rel)
                let normFull = ScanPolicy.normalizePath(full.path)
                guard fm.fileExists(atPath: normFull), !policy.isExcluded(normFull) else { continue }
                foundDirs.append(normFull)
                var dirTotal: Int64 = 0

                let wtDir = full.appendingPathComponent("worktrees")
                if let wts = try? fm.contentsOfDirectory(atPath: wtDir.path) {
                    wtCount += wts.filter { !$0.hasPrefix(".") }.count
                }
                if let subs = try? fm.contentsOfDirectory(at: full, includingPropertiesForKeys: [.isDirectoryKey, .totalFileAllocatedSizeKey], options: []) {
                    for s in subs.prefix(40) {
                        if token.isCancelled { partial = true; break }
                        if policy.isExcluded(s.path) || policy.isSensitive(s) { continue }
                        let nm = s.lastPathComponent.lowercased()
                        let res = shallowDirSize(s, limit: fileLimitPerDir, policy: policy, token: token)
                        if res.hitLimit { partial = true }
                        let sz = res.bytes
                        dirTotal += sz
                        total += sz

                        if nm.contains("model") {
                            breakdown["models", default: 0] += sz
                            downloadable += sz
                        } else if nm.contains("cache") || nm == "tmp" || nm == "temp" || nm.contains("cacheddata") {
                            breakdown["caches", default: 0] += sz
                            downloadable += sz
                        } else if nm.contains("worktree") {
                            breakdown["worktrees", default: 0] += sz
                            userData += sz
                        } else if nm.contains("extension") || nm.contains("runtime") || nm.contains("vendor") {
                            breakdown["runtimes", default: 0] += sz
                            downloadable += sz
                        } else if nm.contains("conv") || nm.contains("session") || nm.contains("history") || nm.contains("brain") || nm.contains("chat") {
                            breakdown["history", default: 0] += sz
                            userData += sz
                        } else if nm.contains("setting") || nm.contains("config") || nm.contains("project") || nm.contains("preset") || nm.contains("user") {
                            breakdown["settings", default: 0] += sz
                            userData += sz
                        } else {
                            breakdown["other", default: 0] += sz
                            userData += sz
                        }
                    }
                }
                pathSizes[normFull] = dirTotal
            }
            guard !foundDirs.isEmpty || appFound || cliFound else { return nil }
            let isInstalled = appFound || cliFound
            return AIToolReport(
                id: spec.id,
                name: spec.name,
                installed: isInstalled || !foundDirs.isEmpty,
                totalBytes: total,
                worktreeCount: wtCount,
                managedDirs: foundDirs,
                breakdown: breakdown,
                freshness: partial ? "Partial Estimate" : "Live",
                risk: spec.risk,
                reviewNote: spec.note,
                isInstalledApp: isInstalled,
                downloadableBytes: downloadable,
                userDataBytes: userData,
                isPartialEstimate: partial,
                pathSizes: pathSizes
            )
        }
    }

    private static func shallowDirSize(_ url: URL, limit: Int, policy: ScanPolicy, token: ScanToken) -> (bytes: Int64, hitLimit: Bool) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return (0, false) }
        if !isDir.boolValue {
            let v = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey])
            return (Int64(v?.totalFileAllocatedSize ?? v?.fileSize ?? 0), false)
        }
        guard let en = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey],
            options: []
        ) else { return (0, false) }
        var total: Int64 = 0, count = 0
        var partialResult: Bool? = nil
        while partialResult == nil {
            autoreleasepool {
                guard let f = en.nextObject() as? URL else {
                    partialResult = false
                    return
                }
                if token.isCancelled { partialResult = true; return }
                if policy.isExcluded(f.path) || policy.isSensitive(f) {
                    en.skipDescendants()
                    return
                }
                if count >= limit { partialResult = true; return }
                guard let v = try? f.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey]),
                      v.isSymbolicLink != true, v.isRegularFile == true else { return }
                total += Int64(v.totalFileAllocatedSize ?? 0)
                count += 1
            }
        }
        return (total, partialResult ?? false)
    }
}

// MARK: - Project & Worktree Guard (Git Common Directory Identity + Sibling Copy Detection)

enum ProjectInspector {
    static func scanWorkspaceRoots(
        _ roots: [URL],
        policy: ScanPolicy = ScanPolicy(),
        token: ScanToken = ScanToken()
    ) -> (projects: [ProjectReport], loose: [String], broken: [String], looseSuggestions: [LooseFileSuggestion]) {
        var projects: [ProjectReport] = []
        var loose: [String] = []
        var broken: [String] = []
        var suggestions: [LooseFileSuggestion] = []
        let fm = FileManager.default

        for root in roots {
            let normRoot = ScanPolicy.normalizePath(root.path)
            if policy.isExcluded(normRoot) { continue }
            guard fm.fileExists(atPath: normRoot),
                  let items = try? fm.contentsOfDirectory(
                    at: URL(fileURLWithPath: normRoot),
                    includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey],
                    options: []
                  ) else { continue }
            for item in items.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                if token.isCancelled { break }
                let name = item.lastPathComponent
                if name == ".DS_Store" || name.hasPrefix("_") || policy.isExcluded(item.path) { continue }
                let vals = try? item.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey])
                if vals?.isSymbolicLink == true {
                    if !fm.fileExists(atPath: item.path) { broken.append(item.path) }
                    continue
                }
                if vals?.isDirectory != true {
                    if !policy.isSensitive(item) {
                        loose.append(item.path)
                        suggestions.append(suggestBucket(for: item))
                    }
                    continue
                }
                let gitMarker = item.appendingPathComponent(".git")
                let isGit = fm.fileExists(atPath: gitMarker.path)
                var isLinkedWT = false
                if isGit {
                    var gd: ObjCBool = false
                    fm.fileExists(atPath: gitMarker.path, isDirectory: &gd)
                    isLinkedWT = !gd.boolValue
                }
                var branch = "-"
                var mod = 0, unt = 0, staged = 0
                var wts: [WorktreeSummary] = []
                var commonDir: String? = nil
                var hasUpstream: Bool? = nil
                if isGit {
                    branch = runGit(["--no-optional-locks", "branch", "--show-current"], cwd: item.path)
                    if branch.isEmpty { branch = "detached" }
                    let rawCommon = runGit(["--no-optional-locks", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd: item.path)
                    if !rawCommon.isEmpty {
                        commonDir = ScanPolicy.normalizePath(rawCommon)
                    }
                    // Local check only for upstream ref existence (never claims code is pushed!)
                    let up = runGit(["--no-optional-locks", "rev-parse", "--abbrev-ref", "@{u}"], cwd: item.path)
                    hasUpstream = !up.isEmpty && !up.contains("fatal:")

                    let st = runGit(["--no-optional-locks", "status", "--porcelain=v1"], cwd: item.path)
                    for line in st.split(separator: "\n") where line.count >= 2 {
                        let c0 = line[line.startIndex]
                        let c1 = line[line.index(after: line.startIndex)]
                        if c0 == "?" && c1 == "?" { unt += 1 }
                        else {
                            if c0 != " " { staged += 1 }
                            if c1 != " " { mod += 1 }
                        }
                    }
                    if !isLinkedWT {
                        let wtRaw = runGit(["--no-optional-locks", "worktree", "list", "--porcelain"], cwd: item.path)
                        wts = parseWorktrees(wtRaw, mainPath: item.path)
                    }
                }
                let stack = detectTechStack(item)
                projects.append(ProjectReport(
                    name: name,
                    path: ScanPolicy.normalizePath(item.path),
                    isGitRepo: isGit,
                    isLinkedWorktree: isLinkedWT,
                    techStack: stack,
                    branch: branch,
                    modifiedCount: mod,
                    untrackedCount: unt,
                    stagedCount: staged,
                    worktrees: wts,
                    repoBytes: 0,
                    dependencyBytes: 0,
                    buildOutputBytes: 0,
                    lastActivity: vals?.contentModificationDate,
                    potentialDuplicateGroup: commonDir.map { StableID.of($0, length: 8) },
                    gitCommonDir: commonDir,
                    hasRemoteTracking: hasUpstream
                ))
            }
        }

        // Group linked worktrees under their canonical repo using Git common directory identity
        let canonicalByCommon: [String: String] = Dictionary(
            projects.filter { $0.isGitRepo && !$0.isLinkedWorktree && $0.gitCommonDir != nil }
                .map { ($0.gitCommonDir!, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )
        for idx in projects.indices {
            if projects[idx].isLinkedWorktree,
               let cd = projects[idx].gitCommonDir,
               let parentName = canonicalByCommon[cd] {
                projects[idx].siblingOfProject = parentName
                projects[idx].isSiblingCopy = true
            }
        }

        return (projects, loose, broken, suggestions)
    }

    /// Preview-only organization suggestions — never moves files.
    static func suggestBucket(for file: URL) -> LooseFileSuggestion {
        let ext = file.pathExtension.lowercased()
        switch ext {
        case "pdf", "docx", "doc", "txt", "md":
            return LooseFileSuggestion(path: file.path, name: file.lastPathComponent, suggestedBucket: "_Documents/Notes", reason: "Document/note file outside a project directory.")
        case "patch", "diff":
            return LooseFileSuggestion(path: file.path, name: file.lastPathComponent, suggestedBucket: "_Resources/Project-Files", reason: "Standalone patch file; archive under its project.")
        case "zip", "tar", "gz", "dmg", "pkg":
            return LooseFileSuggestion(path: file.path, name: file.lastPathComponent, suggestedBucket: "_Archives/Legacy", reason: "Archive or installer sitting at workspace root.")
        default:
            return LooseFileSuggestion(path: file.path, name: file.lastPathComponent, suggestedBucket: "_Review/Unclassified", reason: "Unclassified file at workspace root.")
        }
    }

    /// Detects newly appearing linked worktrees / sibling dirs sharing a Git common dir without modifying anything.
    static func detectSiblingCopies(in projects: [ProjectReport]) -> [ProjectReport] {
        var byCommon: [String: [ProjectReport]] = [:]
        for p in projects where p.isGitRepo {
            if let cd = p.gitCommonDir {
                byCommon[cd, default: []].append(p)
            }
        }
        var siblings: [ProjectReport] = []
        for (_, group) in byCommon where group.count > 1 {
            for p in group where p.isLinkedWorktree {
                siblings.append(p)
            }
        }
        return siblings
    }

    private static func detectTechStack(_ dir: URL) -> String {
        let fm = FileManager.default
        var tags: [String] = []
        if fm.fileExists(atPath: dir.appendingPathComponent("Package.swift").path) { tags.append("Swift") }
        if fm.fileExists(atPath: dir.appendingPathComponent("package.json").path) { tags.append("Node/JS") }
        if fm.fileExists(atPath: dir.appendingPathComponent("pyproject.toml").path) || fm.fileExists(atPath: dir.appendingPathComponent("requirements.txt").path) { tags.append("Python") }
        if fm.fileExists(atPath: dir.appendingPathComponent("pubspec.yaml").path) { tags.append("Flutter") }
        if fm.fileExists(atPath: dir.appendingPathComponent("Cargo.toml").path) { tags.append("Rust") }
        if fm.fileExists(atPath: dir.appendingPathComponent("go.mod").path) { tags.append("Go") }
        if fm.fileExists(atPath: dir.appendingPathComponent("build.gradle").path) || fm.fileExists(atPath: dir.appendingPathComponent("build.gradle.kts").path) { tags.append("Gradle") }
        return tags.isEmpty ? "General" : tags.prefix(2).joined(separator: " • ")
    }

    private static func parseWorktrees(_ raw: String, mainPath: String) -> [WorktreeSummary] {
        let normMain = ScanPolicy.normalizePath(mainPath)
        var res: [WorktreeSummary] = []
        var path = "", br = "", detached = false, prunable = false
        func flush() {
            let normP = ScanPolicy.normalizePath(path)
            if !path.isEmpty && normP != normMain {
                res.append(WorktreeSummary(name: URL(fileURLWithPath: normP).lastPathComponent, path: normP, branch: detached ? "detached" : br, isDetached: detached, isPrunable: prunable))
            }
            path = ""; br = ""; detached = false; prunable = false
        }
        for line in raw.split(separator: "\n", omittingEmptySubsequences: false) {
            let s = String(line)
            if s.isEmpty { flush(); continue }
            if s.hasPrefix("worktree ") { path = String(s.dropFirst(9)) }
            else if s.hasPrefix("branch refs/heads/") { br = String(s.dropFirst(18)) }
            else if s == "detached" { detached = true }
            else if s.hasPrefix("prunable") { prunable = true }
        }
        flush()
        return res
    }

    private static func runGit(_ args: [String], cwd: String) -> String {
        guard let data = VolumeAccountingEngine.runCommandData("/usr/bin/git", args, cwd: cwd, timeout: 5.0) else {
            return ""
        }
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}

// MARK: - Local Services Detector (Honest "Unknown" when unmeasurable; NEVER starts a service)

enum LocalServicesDetector {
    struct Spec {
        let id: String
        let name: String
        let procHint: String
        let binHints: [String]
        let logHints: [String]
    }

    static let specs: [Spec] = [
        Spec(id: "postgresql", name: "PostgreSQL", procHint: "postgres", binHints: ["/opt/homebrew/bin/postgres", "/usr/local/bin/postgres"], logHints: ["/opt/homebrew/var/log/postgresql@16.log", "/opt/homebrew/var/log/postgresql.log", "/usr/local/var/log/postgres.log"]),
        Spec(id: "mysql", name: "MySQL", procHint: "mysqld", binHints: ["/opt/homebrew/bin/mysqld", "/usr/local/bin/mysqld"], logHints: ["/opt/homebrew/var/mysql"]),
        Spec(id: "redis", name: "Redis", procHint: "redis-server", binHints: ["/opt/homebrew/bin/redis-server", "/usr/local/bin/redis-server"], logHints: ["/opt/homebrew/var/log/redis.log"]),
        Spec(id: "mongodb", name: "MongoDB", procHint: "mongod", binHints: ["/opt/homebrew/bin/mongod"], logHints: ["/opt/homebrew/var/log/mongodb/mongo.log"]),
        Spec(id: "minio", name: "MinIO", procHint: "minio", binHints: ["/opt/homebrew/bin/minio", "/usr/local/bin/minio"], logHints: ["/opt/homebrew/var/log/minio.log"]),
        Spec(id: "docker", name: "Docker", procHint: "com.docker.backend", binHints: ["/opt/homebrew/bin/docker", "/usr/local/bin/docker"], logHints: []),
        Spec(id: "colima", name: "Colima", procHint: "colima", binHints: ["/opt/homebrew/bin/colima", "/usr/local/bin/colima"], logHints: []),
        Spec(id: "ollama", name: "Ollama", procHint: "ollama", binHints: ["/opt/homebrew/bin/ollama", "/usr/local/bin/ollama"], logHints: []),
        Spec(id: "nginx", name: "Nginx", procHint: "nginx", binHints: ["/opt/homebrew/bin/nginx", "/usr/local/bin/nginx"], logHints: ["/opt/homebrew/var/log/nginx/error.log"]),
        Spec(id: "apache", name: "Apache", procHint: "httpd", binHints: ["/opt/homebrew/bin/httpd", "/usr/sbin/httpd"], logHints: []),
    ]

    static func detectAll() -> [ServiceReport] {
        let now = Date()
        let psOut = VolumeAccountingEngine.runCommandData("/bin/ps", ["-axo", "pid,pcpu,rss,etime,comm"], timeout: 5.0)
            .flatMap { String(data: $0, encoding: .utf8) } ?? ""
        let lines = psOut.split(separator: "\n").map(String.init)
        let fm = FileManager.default

        return specs.compactMap { spec in
            let bin = spec.binHints.first { fm.fileExists(atPath: $0) }
            let procLine = lines.first { $0.localizedCaseInsensitiveContains(spec.procHint) && !$0.contains("grep") }
            guard bin != nil || procLine != nil else { return nil }

            var cpu: Double?
            var mem: Int64?
            var uptime: String?
            if let pl = procLine {
                let parts = pl.split(whereSeparator: { $0.isWhitespace })
                if parts.count >= 5 {
                    cpu = Double(parts[1])
                    if let rssKB = Int64(parts[2]) { mem = rssKB * 1024 }
                    uptime = String(parts[3])
                }
            }
            let logURL = spec.logHints.first { fm.fileExists(atPath: $0) }
            let logSize = logURL.flatMap { (try? fm.attributesOfItem(atPath: $0)[.size] as? NSNumber)?.int64Value }
            let source = procLine != nil ? "process_table" : "binary_probe"
            return ServiceReport(
                id: spec.id,
                name: spec.name,
                detected: true,
                running: procLine != nil,
                version: "Unknown",
                uptime: uptime,
                cpuPercent: cpu,
                memoryBytes: mem,
                logBytes: logSize,
                logPath: logURL,
                checkedAt: now,
                statusSource: source
            )
        }
    }
}

enum DevToolsDetector {
    static func detectAll() -> [DevToolReport] {
        let checks: [(String, String, String, [String])] = [
            ("git", "Git", "/usr/bin/git", ["--version"]),
            ("swift", "Swift", "/usr/bin/swift", ["--version"]),
            ("node", "Node.js", "/opt/homebrew/bin/node", ["--version"]),
            ("pnpm", "pnpm", "/opt/homebrew/bin/pnpm", ["--version"]),
            ("python", "Python", "/opt/homebrew/bin/python3", ["--version"]),
            ("java", "Java", "/usr/bin/java", ["-version"]),
            ("flutter", "Flutter", "/usr/local/flutter/bin/flutter", ["--version"]),
        ]
        let fm = FileManager.default
        var tools: [DevToolReport] = []
        for (id, name, exe, args) in checks {
            guard fm.isExecutableFile(atPath: exe) else { continue }
            let ver = runShortVersion(exe, args)
            tools.append(DevToolReport(id: id, name: name, status: "installed", version: ver, storageBytes: nil, note: exe, category: "Toolchain"))
        }
        let sdk = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Android/sdk")
        if fm.fileExists(atPath: sdk.path) {
            tools.append(DevToolReport(id: "android-sdk", name: "Android SDK", status: "installed", version: "Present", storageBytes: nil, note: "Local SDK", category: "Mobile"))
        }
        return tools
    }

    private static func runShortVersion(_ exe: String, _ args: [String]) -> String {
        guard let merged = VolumeAccountingEngine.runCommandData(exe, args, timeout: 4.0, mergeStderr: true),
              let raw = String(data: merged, encoding: .utf8) else {
            return "Unknown"
        }
        if let r = raw.range(of: #"v?\d+\.\d+(?:\.\d+)?"#, options: .regularExpression) {
            return String(raw[r])
        }
        return "Unknown"
    }
}

// MARK: - Verified Safe Regenerable Cache Detector (Strict Idle-Process Guard)

enum SafeCacheDetector {
    struct Spec {
        let id: String
        let title: String
        let relPath: String
        let processTokens: [String]
        let officialMethod: String
    }

    static let knownSpecs: [Spec] = [
        Spec(id: "cache-xcode-dd", title: "Xcode DerivedData Cache", relPath: "Library/Developer/Xcode/DerivedData", processTokens: ["Xcode", "xcodebuild"], officialMethod: "Move to Trash or run Xcode → Clean Build Folder."),
        Spec(id: "cache-gradle", title: "Gradle Build Cache", relPath: ".gradle/caches", processTokens: ["GradleDaemon", "gradle"], officialMethod: "Move to Trash (re-downloads automatically on next build)."),
        Spec(id: "cache-npm", title: "npm Package Cache", relPath: ".npm/_cacache", processTokens: ["npm"], officialMethod: "npm cache clean --force"),
        Spec(id: "cache-pnpm-lib", title: "pnpm Store Cache", relPath: "Library/pnpm/store", processTokens: ["pnpm"], officialMethod: "pnpm store prune"),
        Spec(id: "cache-pnpm-dot", title: "pnpm Store Cache (.pnpm-store)", relPath: ".pnpm-store", processTokens: ["pnpm"], officialMethod: "pnpm store prune"),
        Spec(id: "cache-uv", title: "uv Python Cache", relPath: ".cache/uv", processTokens: ["uv"], officialMethod: "uv cache clean"),
        Spec(id: "cache-homebrew", title: "Homebrew Download Cache", relPath: "Library/Caches/Homebrew", processTokens: ["brew"], officialMethod: "brew cleanup"),
        Spec(id: "cache-pip", title: "pip Download Cache", relPath: "Library/Caches/pip", processTokens: ["pip3", "pip"], officialMethod: "pip cache purge"),
        Spec(id: "cache-cocoapods", title: "CocoaPods Cache", relPath: "Library/Caches/CocoaPods", processTokens: ["pod"], officialMethod: "pod cache clean --all"),
        Spec(id: "cache-yarn", title: "Yarn Download Cache", relPath: "Library/Caches/Yarn", processTokens: ["yarn"], officialMethod: "yarn cache clean"),
    ]

    static func detectAll(
        policy: ScanPolicy = ScanPolicy(),
        minBytes: Int64 = 20 * 1_048_576,
        token: ScanToken = ScanToken(),
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [CleanupPlanItem] {
        let psOut = VolumeAccountingEngine.runCommandData("/bin/ps", ["-axo", "comm"], timeout: 4.0)
            .flatMap { String(data: $0, encoding: .utf8) } ?? ""
        let procLines = psOut.split(separator: "\n").map { URL(fileURLWithPath: String($0)).lastPathComponent.lowercased() }

        let fm = FileManager.default
        let now = Date()
        var results: [CleanupPlanItem] = []

        for spec in knownSpecs {
            if token.isCancelled { break }
            let fullURL = home.appendingPathComponent(spec.relPath)
            let normPath = ScanPolicy.normalizePath(fullURL.path)
            if policy.isExcluded(normPath) { continue }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: normPath, isDirectory: &isDir), isDir.boolValue else { continue }

            let bytes = measureAllocatedBytes(at: fullURL, policy: policy, token: token, fileLimit: 35_000)
            guard bytes >= minBytes else { continue }

            let isRunning = spec.processTokens.contains { tok in
                let needle = tok.lowercased()
                return procLines.contains { $0 == needle || $0.hasPrefix(needle + "-") }
            }

            results.append(CleanupPlanItem(
                id: "safe-\(StableID.of(normPath, length: 12))",
                title: spec.title,
                path: normPath,
                estimatedBytes: bytes,
                category: "Caches",
                risk: isRunning ? .requiresVerification : .lowRiskReview,
                reason: isRunning
                    ? "Regenerable cache, but a related tool is currently running — close it before cleaning."
                    : "Verified 100% regenerable cache. Related tool is currently idle.",
                reproducibility: "100% regenerable automatically",
                dependencies: isRunning ? "Close active process first" : "Tool is idle",
                officialMethod: spec.officialMethod,
                recoveryNote: "No source files, lockfiles, settings, or personal data affected.",
                lastMeasured: now,
                isHistorical: false,
                isGuaranteedSafe: !isRunning,
                relatedProcessRunning: isRunning
            ))
        }
        return results.sorted { $0.estimatedBytes > $1.estimatedBytes }
    }

    private static func measureAllocatedBytes(at url: URL, policy: ScanPolicy, token: ScanToken, fileLimit: Int) -> Int64 {
        ParallelFTSScanner.measureDirectoryBytes(at: url, policy: policy, fileLimit: fileLimit, token: token)
    }
}

// MARK: - App Uninstaller & Leftover Detector (v5.0.0)

enum AppUninstallerDetector {
    static func scanInstalledApps(
        appDirs: [URL]? = nil,
        libraryDir: URL? = nil,
        token: ScanToken = ScanToken()
    ) -> [InstalledAppReport] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let lib = libraryDir ?? home.appendingPathComponent("Library")
        let dirs = appDirs ?? [
            URL(fileURLWithPath: "/Applications"),
            home.appendingPathComponent("Applications"),
        ]

        let runningBundleIDs = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier?.lowercased() })
        var apps: [InstalledAppReport] = []
        var seenPaths = Set<String>()

        for dir in dirs {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
                continue
            }
            let isUserDir = ScanPolicy.isPath(dir.path, insideOrEqual: home.path)
            for item in items {
                if token.isCancelled { break }
                guard item.pathExtension.lowercased() == "app" else { continue }
                let normPath = ScanPolicy.normalizePath(item.path)
                guard seenPaths.insert(normPath).inserted else { continue }
                // Never offer to uninstall Sammly Space or Apple core apps
                let plistURL = item.appendingPathComponent("Contents/Info.plist")
                guard let plistData = try? Data(contentsOf: plistURL),
                      let plist = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any] else {
                    continue
                }
                let bid = (plist["CFBundleIdentifier"] as? String) ?? ""
                if bid == ProductInfo.bundleIdentifier || bid.hasPrefix("com.apple.") {
                    continue
                }
                let displayName = (plist["CFBundleDisplayName"] as? String)
                    ?? (plist["CFBundleName"] as? String)
                    ?? item.deletingPathExtension().lastPathComponent
                let version = (plist["CFBundleShortVersionString"] as? String) ?? "—"
                let appSize = ParallelFTSScanner.measureDirectoryBytes(at: item, fileLimit: 40_000, token: token)
                let leftovers = findLeftovers(appName: displayName, bundleID: bid, libraryDir: lib, token: token)
                let isRunning = !bid.isEmpty && runningBundleIDs.contains(bid.lowercased())

                apps.append(InstalledAppReport(
                    name: displayName,
                    bundleID: bid.isEmpty ? "unknown" : bid,
                    version: version,
                    bundlePath: normPath,
                    appSizeBytes: appSize,
                    leftovers: leftovers,
                    isRunning: isRunning,
                    isUserApp: isUserDir
                ))
            }
        }
        return apps.sorted { $0.totalSizeBytes > $1.totalSizeBytes }
    }

    static func findLeftovers(
        appName: String,
        bundleID: String,
        libraryDir: URL,
        token: ScanToken = ScanToken()
    ) -> [AppLeftoverItem] {
        let fm = FileManager.default
        let searchBuckets: [(subdir: String, kind: String)] = [
            ("Application Support", "Application Support"),
            ("Caches", "Cache"),
            ("Preferences", "Preferences"),
            ("Containers", "Container"),
            ("Group Containers", "Group Container"),
            ("Saved Application State", "Saved State"),
            ("Logs", "Logs"),
        ]
        let lowerID = bundleID.lowercased()
        let lowerName = appName.lowercased()
        let compactName = lowerName.replacingOccurrences(of: " ", with: "")
        guard !lowerName.isEmpty else { return [] }

        var found: [AppLeftoverItem] = []
        var seen = Set<String>()

        for bucket in searchBuckets {
            let bucketURL = libraryDir.appendingPathComponent(bucket.subdir)
            guard let entries = try? fm.contentsOfDirectory(at: bucketURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
                continue
            }
            for entry in entries {
                if token.isCancelled { break }
                let eName = entry.lastPathComponent.lowercased()
                let matchesID = lowerID.count > 4 && (eName == lowerID || eName.hasPrefix(lowerID + ".") || eName == "\(lowerID).plist" || eName == "\(lowerID).savedstate")
                let matchesName = lowerName.count >= 4 && (eName == lowerName || eName == compactName)
                if matchesID || matchesName {
                    let norm = ScanPolicy.normalizePath(entry.path)
                    guard seen.insert(norm).inserted else { continue }
                    let bytes = ParallelFTSScanner.measureDirectoryBytes(at: entry, fileLimit: 20_000, token: token)
                    found.append(AppLeftoverItem(path: norm, kind: bucket.kind, sizeBytes: bytes))
                }
            }
        }
        return found.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}

// MARK: - Startup & Background Items Detector (LaunchAgents, v5.0.0)

enum StartupItemsDetector {
    static func scan(
        userAgentsDir: URL? = nil,
        systemAgentsDir: URL? = URL(fileURLWithPath: "/Library/LaunchAgents")
    ) -> [StartupItemReport] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let userDir = userAgentsDir ?? home.appendingPathComponent("Library/LaunchAgents")

        let loadedRaw = VolumeAccountingEngine.runCommandData("/bin/launchctl", ["list"], timeout: 4.0)
            .flatMap { String(data: $0, encoding: .utf8) } ?? ""
        var loadedLabels = Set<String>()
        for line in loadedRaw.split(separator: "\n") {
            let cols = line.split(whereSeparator: { $0 == "\t" || $0 == " " })
            if cols.count >= 3 {
                loadedLabels.insert(String(cols.last!))
            }
        }

        var items: [StartupItemReport] = []
        items.append(contentsOf: readDirectory(userDir, scope: "user", loadedLabels: loadedLabels))
        if let sysDir = systemAgentsDir {
            items.append(contentsOf: readDirectory(sysDir, scope: "system", loadedLabels: loadedLabels))
        }
        return items.sorted { lhs, rhs in
            if lhs.scope != rhs.scope { return lhs.scope == "user" }
            if lhs.isEnabled != rhs.isEnabled { return lhs.isEnabled }
            return lhs.label.localizedStandardCompare(rhs.label) == .orderedAscending
        }
    }

    static func readDirectory(_ dir: URL, scope: String, loadedLabels: Set<String>) -> [StartupItemReport] {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
            return []
        }
        var results: [StartupItemReport] = []
        for u in urls {
            let name = u.lastPathComponent
            let isPlist = name.hasSuffix(".plist")
            let isDisabledPlist = name.hasSuffix(".plist.disabled")
            guard isPlist || isDisabledPlist else { continue }
            guard let data = try? Data(contentsOf: u),
                  let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
                continue
            }
            let label = (dict["Label"] as? String) ?? name.replacingOccurrences(of: ".plist.disabled", with: "").replacingOccurrences(of: ".plist", with: "")
            let exec: String = {
                if let prog = dict["Program"] as? String { return prog }
                if let args = dict["ProgramArguments"] as? [String], !args.isEmpty {
                    return args.prefix(2).joined(separator: " ")
                }
                return "—"
            }()
            let runAtLoad = (dict["RunAtLoad"] as? Bool) ?? false
            let keepAlive = (dict["KeepAlive"] as? Bool) ?? false
            results.append(StartupItemReport(
                label: label,
                plistPath: ScanPolicy.normalizePath(u.path),
                executable: exec,
                scope: scope,
                isEnabled: isPlist,
                isLoaded: isPlist && loadedLabels.contains(label),
                runAtLoad: runAtLoad,
                keepAlive: keepAlive
            ))
        }
        return results
    }

    /// Reversibly enables/disables a user-owned LaunchAgent by renaming `.plist` <-> `.plist.disabled` and calling `launchctl`.
    static func toggleUserAgent(_ item: StartupItemReport) -> Result<String, Error> {
        guard item.scope == "user" else {
            return .failure(NSError(domain: "StartupItems", code: 1, userInfo: [NSLocalizedDescriptionKey: "System LaunchAgents are read-only."]))
        }
        let fm = FileManager.default
        let currentURL = URL(fileURLWithPath: item.plistPath)
        if item.isEnabled {
            let targetURL = URL(fileURLWithPath: item.plistPath + ".disabled")
            _ = VolumeAccountingEngine.runCommandData("/bin/launchctl", ["unload", item.plistPath], timeout: 4.0)
            do {
                try fm.moveItem(at: currentURL, to: targetURL)
                return .success(targetURL.path)
            } catch {
                return .failure(error)
            }
        } else {
            let targetPath = item.plistPath.hasSuffix(".disabled")
                ? String(item.plistPath.dropLast(".disabled".count))
                : item.plistPath
            let targetURL = URL(fileURLWithPath: targetPath)
            do {
                try fm.moveItem(at: currentURL, to: targetURL)
                _ = VolumeAccountingEngine.runCommandData("/bin/launchctl", ["load", targetPath], timeout: 4.0)
                return .success(targetURL.path)
            } catch {
                return .failure(error)
            }
        }
    }
}
