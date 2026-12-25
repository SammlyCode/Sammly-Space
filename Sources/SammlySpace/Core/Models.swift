import CryptoKit
import Foundation
import SwiftUI

// MARK: - Product Identity (Public-Ready, Zero Personal Data)

enum ProductInfo {
    static let nameEN = "Sammly Space"
    static let nameAR = "صمملي سبيس"
    static let taglineEN = "Know where your space goes."
    static let taglineAR = "اعرف مساحتك بتروح فين."
    static let developer = "Sammly Business Solutions"
    static let website = "https://sammly.com"
    static let signatureEN = "Powered by Sammly — sammly.com"
    static let signatureAR = "منتج من صمملي — sammly.com"
    static let repositoryHint = "SammlyCode/Sammly-Space"
    static let version = "5.0.0"
    static let buildNumber = "500"
    static let bundleIdentifier = "com.sammly.mac-storage-manager"

    static func displayName(_ lang: AppLanguage) -> String {
        lang == .ar ? nameAR : nameEN
    }
    static func tagline(_ lang: AppLanguage) -> String {
        lang == .ar ? taglineAR : taglineEN
    }
    static func signature(_ lang: AppLanguage) -> String {
        lang == .ar ? signatureAR : signatureEN
    }
}

// MARK: - Deterministic Stable Local IDs (Replaces Swift's randomized hashValue)

enum StableID {
    static func of(_ input: String, length: Int = 16) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return String(digest.map { String(format: "%02x", $0) }.joined().prefix(length))
    }
}

// MARK: - Unified Scan & Exclusion Policy

struct ScanPolicy: Sendable, Equatable {
    var excludedPaths: Set<String>
    var skipSymlinks: Bool = true
    var skipCloudPlaceholders: Bool = true
    var skipGitInternals: Bool = true

    static let sensitiveFilePatterns: [String] = [
        ".env", ".ssh", ".gnupg", "keychain", "id_rsa", "id_ed25519",
        "recovery", "password", "secret", "credential", ".p12", ".jks", ".keystore", ".pem",
    ]

    init(
        excludedPaths: Set<String> = [],
        skipSymlinks: Bool = true,
        skipCloudPlaceholders: Bool = true,
        skipGitInternals: Bool = true
    ) {
        self.excludedPaths = Set(excludedPaths.map(Self.normalizePath))
        self.skipSymlinks = skipSymlinks
        self.skipCloudPlaceholders = skipCloudPlaceholders
        self.skipGitInternals = skipGitInternals
    }

    static func normalizePath(_ raw: String) -> String {
        let cleaned = URL(fileURLWithPath: raw).standardizedFileURL.path
        if cleaned.count > 1 && cleaned.hasSuffix("/") {
            return String(cleaned.dropLast())
        }
        return cleaned
    }

    /// Component-boundary match: `/tmp/App` matches `/tmp/App` and `/tmp/App/sub`, NEVER `/tmp/Apple`.
    static func isPath(_ candidate: String, insideOrEqual parent: String) -> Bool {
        let c = normalizePath(candidate)
        let p = normalizePath(parent)
        if p == "/" { return c.hasPrefix("/") }
        return c == p || c.hasPrefix(p + "/")
    }

    static func isPath(_ candidate: String, strictlyInside parent: String) -> Bool {
        let c = normalizePath(candidate)
        let p = normalizePath(parent)
        if p == "/" { return c != "/" && c.hasPrefix("/") }
        return c.hasPrefix(p + "/")
    }

    func isExcluded(_ path: String) -> Bool {
        if excludedPaths.isEmpty { return false }
        let norm = Self.normalizePath(path)
        for ex in excludedPaths where !ex.isEmpty {
            if Self.isPath(norm, insideOrEqual: ex) {
                return true
            }
        }
        return false
    }

    func isExcludedPreNormalized(_ normPath: String) -> Bool {
        if excludedPaths.isEmpty { return false }
        for ex in excludedPaths where !ex.isEmpty {
            if normPath == ex || normPath.hasPrefix(ex + "/") {
                return true
            }
        }
        return false
    }

    func isSensitivePreNormalized(_ path: String) -> Bool {
        let last = (path as NSString).lastPathComponent.lowercased()
        if Self.sensitiveFilePatterns.contains(where: { last.contains($0) }) {
            return true
        }
        let lower = path.lowercased()
        return lower.contains("/.ssh/") || lower.contains("/.gnupg/") || lower.contains("/keychains/")
    }

    func isInsideGitInternals(_ path: String) -> Bool {
        guard skipGitInternals else { return false }
        return path.hasSuffix("/.git") || path.contains("/.git/")
    }

    func isSensitive(_ url: URL) -> Bool {
        let lowerName = url.lastPathComponent.lowercased()
        if Self.sensitiveFilePatterns.contains(where: { lowerName.contains($0) }) {
            return true
        }
        let parts = Self.normalizePath(url.path).lowercased().split(separator: "/")
        return parts.contains { p in
            p == ".ssh" || p == ".gnupg" || p == "keychains"
        }
    }

    /// Returns true if a symlink target resolves outside `allowedRoot` (or fails to resolve).
    static func symlinkEscapesRoot(linkURL: URL, allowedRoot: String) -> Bool {
        guard let dest = try? FileManager.default.destinationOfSymbolicLink(atPath: linkURL.path) else {
            return true
        }
        let resolvedURL: URL
        if dest.hasPrefix("/") {
            resolvedURL = URL(fileURLWithPath: dest).standardizedFileURL
        } else {
            resolvedURL = linkURL.deletingLastPathComponent().appendingPathComponent(dest).standardizedFileURL
        }
        return !isPath(resolvedURL.path, insideOrEqual: allowedRoot)
    }
}

// MARK: - Preferences & Modes

enum ScanKind: String, Codable, CaseIterable {
    case quick, full, singleFolder

    func label(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.quick, .ar): return "فحص سريع"
        case (.quick, _): return "Quick Scan"
        case (.full, .ar): return "فحص شامل"
        case (.full, _): return "Full Scan"
        case (.singleFolder, .ar): return "مجلد واحد"
        case (.singleFolder, _): return "Single Folder"
        }
    }
}

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case system, ar, en
    var id: String { rawValue }

    static func resolveSystemLanguage(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard let first = preferredLanguages.first?.lowercased() else { return .en }
        if first.hasPrefix("ar") { return .ar }
        if first.hasPrefix("en") { return .en }
        return .en
    }

    var resolved: AppLanguage {
        if self != .system { return self }
        return Self.resolveSystemLanguage()
    }

    var layoutDirection: LayoutDirection {
        resolved == .ar ? .rightToLeft : .leftToRight
    }

    var locale: Locale {
        Locale(identifier: resolved == .ar ? "ar" : "en")
    }

    func title(_ uiLang: AppLanguage) -> String {
        switch (self, uiLang.resolved) {
        case (.system, .ar): return "لغة النظام"
        case (.system, _): return "System Default"
        case (.ar, _): return "العربية"
        case (.en, _): return "English"
        }
    }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
    func title(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.system, .ar): return "تلقائي"
        case (.system, _): return "System"
        case (.light, .ar): return "فاتح"
        case (.light, _): return "Light"
        case (.dark, .ar): return "داكن"
        case (.dark, _): return "Dark"
        }
    }
}

enum UserPersona: String, Codable, CaseIterable, Identifiable {
    case everyday, developer, aiDeveloper, creator, custom
    var id: String { rawValue }

    var showsDeveloperSections: Bool {
        self == .developer || self == .aiDeveloper || self == .custom
    }
    var showsAISection: Bool {
        self == .aiDeveloper || self == .developer || self == .custom
    }
    var symbol: String {
        switch self {
        case .everyday: return "laptopcomputer"
        case .developer: return "chevron.left.forwardslash.chevron.right"
        case .aiDeveloper: return "sparkles"
        case .creator: return "film"
        case .custom: return "slider.horizontal.3"
        }
    }
    func title(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.everyday, .ar): return "مستخدم Mac يومي"
        case (.everyday, _): return "Everyday Mac User"
        case (.developer, .ar): return "مطور برمجيات"
        case (.developer, _): return "Developer"
        case (.aiDeveloper, .ar): return "مطور أدوات AI"
        case (.aiDeveloper, _): return "AI Developer"
        case (.creator, .ar): return "مصمم / صانع محتوى"
        case (.creator, _): return "Creator"
        case (.custom, .ar): return "مخصص"
        case (.custom, _): return "Custom"
        }
    }
}

enum UnitSystem: String, Codable, CaseIterable, Identifiable {
    case binary // GiB / MiB (1024)
    case decimal // GB / MB (1000)
    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.binary, .ar): return "ثنائي (GiB)"
        case (.binary, _): return "Binary (GiB)"
        case (.decimal, .ar): return "عشري (GB)"
        case (.decimal, _): return "Decimal (GB)"
        }
    }
}

enum MenuBarDisplayMode: String, Codable, CaseIterable, Identifiable {
    case iconAndFree, iconAndPct, iconOnly, hidden
    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.iconAndFree, .ar): return "أيقونة + المساحة"
        case (.iconAndFree, _): return "Icon + Free Space"
        case (.iconAndPct, .ar): return "أيقونة + النسبة"
        case (.iconAndPct, _): return "Icon + Percent"
        case (.iconOnly, .ar): return "أيقونة فقط"
        case (.iconOnly, _): return "Icon Only"
        case (.hidden, .ar): return "مخفي"
        case (.hidden, _): return "Hidden"
        }
    }
}

enum NavSection: String, CaseIterable, Identifiable {
    case overview, growth, explorer, largeAndDuplicates, uninstaller, startupItems, aiTools, projects, development, services, cleanupPlanner, history, settings
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .overview: return "gauge.with.dots.needle.33percent"
        case .growth: return "chart.line.uptrend.xyaxis"
        case .explorer: return "square.grid.3x3.topleft.filled"
        case .largeAndDuplicates: return "doc.on.doc"
        case .uninstaller: return "trash.circle"
        case .startupItems: return "bolt.circle"
        case .aiTools: return "sparkles"
        case .projects: return "folder.badge.gearshape"
        case .development: return "hammer"
        case .services: return "server.rack"
        case .cleanupPlanner: return "checklist"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape"
        }
    }

    func title(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.overview, .ar): return "نظرة عامة"
        case (.overview, _): return "Overview"
        case (.growth, .ar): return "المساحة راحت فين؟"
        case (.growth, _): return "Space Growth"
        case (.explorer, .ar): return "مستكشف التخزين"
        case (.explorer, _): return "Storage Explorer"
        case (.largeAndDuplicates, .ar): return "الملفات الكبيرة والمكررة"
        case (.largeAndDuplicates, _): return "Large & Duplicates"
        case (.uninstaller, .ar): return "إزالة التطبيقات وبقاياها"
        case (.uninstaller, _): return "App Uninstaller"
        case (.startupItems, .ar): return "عناصر بدء التشغيل"
        case (.startupItems, _): return "Startup Items"
        case (.aiTools, .ar): return "أدوات الذكاء الاصطناعي"
        case (.aiTools, _): return "AI Tools"
        case (.projects, .ar): return "المشاريع وبيئات العمل"
        case (.projects, _): return "Projects"
        case (.development, .ar): return "بيئات التطوير"
        case (.development, _): return "Development"
        case (.services, .ar): return "الخدمات المحلية"
        case (.services, _): return "Services"
        case (.cleanupPlanner, .ar): return "مخطط التنظيف"
        case (.cleanupPlanner, _): return "Cleanup Planner"
        case (.history, .ar): return "السجل"
        case (.history, _): return "History"
        case (.settings, .ar): return "الإعدادات"
        case (.settings, _): return "Settings"
        }
    }
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, appearance, scanning, workspace, developerTools, monitoring, notifications, privacy, history, export, about
    var id: String { rawValue }
    func title(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.general, .ar): return "عام"
        case (.general, _): return "General"
        case (.appearance, .ar): return "المظهر"
        case (.appearance, _): return "Appearance"
        case (.scanning, .ar): return "الفحص"
        case (.scanning, _): return "Scanning"
        case (.workspace, .ar): return "بيئة العمل"
        case (.workspace, _): return "Workspace"
        case (.developerTools, .ar): return "أدوات التطوير"
        case (.developerTools, _): return "Developer Tools"
        case (.monitoring, .ar): return "المراقبة"
        case (.monitoring, _): return "Monitoring"
        case (.notifications, .ar): return "التنبيهات"
        case (.notifications, _): return "Notifications"
        case (.privacy, .ar): return "الخصوصية"
        case (.privacy, _): return "Privacy"
        case (.history, .ar): return "السجل"
        case (.history, _): return "History"
        case (.export, .ar): return "التصدير"
        case (.export, _): return "Export"
        case (.about, .ar): return "عن التطبيق"
        case (.about, _): return "About"
        }
    }
}

// MARK: - Byte Formatting (Exact Raw Bytes Internally)

enum StorageUnits {
    static let gib: Double = 1_073_741_824.0
    static let mib: Double = 1_048_576.0
    static let kib: Double = 1_024.0
    static let gb: Double = 1_000_000_000.0
    static let mb: Double = 1_000_000.0
    static let kb: Double = 1_000.0

    static func format(_ bytes: Int64, system: UnitSystem = .binary, decimals: Int = 1) -> String {
        let b = Double(abs(bytes))
        let sign = bytes < 0 ? "-" : ""
        switch system {
        case .binary:
            if b >= gib { return String(format: "%@%.\(decimals)f GiB", sign, b / gib) }
            if b >= mib { return String(format: "%@%.\(decimals)f MiB", sign, b / mib) }
            if b >= kib { return String(format: "%@%.0f KiB", sign, b / kib) }
            return "\(bytes) B"
        case .decimal:
            if b >= gb { return String(format: "%@%.\(decimals)f GB", sign, b / gb) }
            if b >= mb { return String(format: "%@%.\(decimals)f MB", sign, b / mb) }
            if b >= kb { return String(format: "%@%.0f KB", sign, b / kb) }
            return "\(bytes) B"
        }
    }

    static func majorValue(_ bytes: Int64, system: UnitSystem) -> Double {
        Double(bytes) / (system == .binary ? gib : gb)
    }

    static func majorLabel(_ system: UnitSystem) -> String {
        system == .binary ? "GiB" : "GB"
    }

    static func majorToBytes(_ value: Double, system: UnitSystem) -> Int64 {
        Int64(value * (system == .binary ? gib : gb))
    }
}

// MARK: - Categories & Health Thresholds

enum StorageCategory: String, Codable, CaseIterable, Identifiable {
    case applications, documents, media, development, aiTools, caches, other, freeSpace
    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.applications, .ar): return "التطبيقات"
        case (.applications, _): return "Applications"
        case (.documents, .ar): return "المستندات"
        case (.documents, _): return "Documents"
        case (.media, .ar): return "الوسائط"
        case (.media, _): return "Media"
        case (.development, .ar): return "التطوير"
        case (.development, _): return "Development"
        case (.aiTools, .ar): return "أدوات AI"
        case (.aiTools, _): return "AI Tools"
        case (.caches, .ar): return "الذاكرة المؤقتة"
        case (.caches, _): return "Caches"
        case (.other, .ar): return "أخرى"
        case (.other, _): return "Other"
        case (.freeSpace, .ar): return "مساحة فارغة"
        case (.freeSpace, _): return "Free"
        }
    }

    var color: Color {
        switch self {
        case .applications: return Color(red: 0.145, green: 0.388, blue: 0.922) // #2563EB
        case .documents: return Color(red: 0.024, green: 0.714, blue: 0.831)    // #06B6D4
        case .media: return Color(red: 0.545, green: 0.361, blue: 0.965)        // Indigo/Violet
        case .development: return Color(red: 0.961, green: 0.620, blue: 0.043)  // #F59E0B
        case .aiTools: return Color(red: 0.925, green: 0.282, blue: 0.600)      // Magenta Accent
        case .caches: return Color(red: 0.937, green: 0.267, blue: 0.267)       // #EF4444
        case .other: return Color.gray
        case .freeSpace: return Color(red: 0.063, green: 0.725, blue: 0.506)    // #10B981
        }
    }
}

enum HealthLevel: String, Codable {
    case excellent, healthy, monitor, warning, critical

    func label(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.excellent, .ar): return "ممتاز"
        case (.excellent, _): return "Excellent"
        case (.healthy, .ar): return "صحي"
        case (.healthy, _): return "Healthy"
        case (.monitor, .ar): return "مراقبة"
        case (.monitor, _): return "Monitor"
        case (.warning, .ar): return "تحذير"
        case (.warning, _): return "Warning"
        case (.critical, .ar): return "حرج"
        case (.critical, _): return "Critical"
        }
    }

    var color: Color {
        switch self {
        case .excellent, .healthy: return Color(red: 0.063, green: 0.725, blue: 0.506)
        case .monitor: return Color(red: 0.145, green: 0.388, blue: 0.922)
        case .warning: return Color(red: 0.961, green: 0.620, blue: 0.043)
        case .critical: return Color(red: 0.937, green: 0.267, blue: 0.267)
        }
    }
}

struct ThresholdConfig: Codable, Equatable {
    var excellentGB: Double = 100
    var healthyGB: Double = 80
    var monitorGB: Double = 50
    var warningGB: Double = 30

    func classify(freeBytes: Int64, system: UnitSystem) -> HealthLevel {
        let v = StorageUnits.majorValue(freeBytes, system: system)
        if v >= excellentGB { return .excellent }
        if v >= healthyGB { return .healthy }
        if v >= monitorGB { return .monitor }
        if v >= warningGB { return .warning }
        return .critical
    }
}

// MARK: - APFS Accounting (Exact Container Sum = 100%)

struct APFSVolumeSlice: Codable, Equatable, Identifiable {
    var id: String { device + ":" + name }
    var device: String
    var name: String
    var consumedBytes: Int64
    var isSelectedDataVolume: Bool
}

struct APFSAccounting: Codable, Equatable {
    var containerReference: String
    var containerCeilingBytes: Int64
    var selectedVolumeName: String
    var selectedVolumePath: String
    var selectedVolumeUsedBytes: Int64
    var otherVolumes: [APFSVolumeSlice]
    var containerOverheadBytes: Int64
    var freeUnallocatedBytes: Int64
    var purgeableEstimateBytes: Int64?
    var isExternal: Bool
    var source: String

    var otherVolumesTotalBytes: Int64 {
        otherVolumes.reduce(0) { $0 + $1.consumedBytes }
    }
    var accountedTotalBytes: Int64 {
        selectedVolumeUsedBytes + otherVolumesTotalBytes + max(0, containerOverheadBytes) + freeUnallocatedBytes
    }
    var usedFractionOfContainer: Double {
        guard containerCeilingBytes > 0 else { return 0 }
        let used = containerCeilingBytes - freeUnallocatedBytes
        return min(1, max(0, Double(used) / Double(containerCeilingBytes)))
    }
    var selectedUsedPercentOfContainer: Int {
        Int((usedFractionOfContainer * 100.0).rounded())
    }
}

struct VolumeChoice: Identifiable, Equatable {
    var id: String { path }
    var name: String
    var path: String
    var totalBytes: Int64
    var availableBytes: Int64
    var isExternal: Bool
    var isRemovable: Bool
}

// MARK: - Explorer Tree, Large Files & Duplicates

enum ExplorerSortOrder: String, CaseIterable, Identifiable {
    case size, name, growth
    var id: String { rawValue }
    func label(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.size, .ar): return "الحجم"
        case (.size, _): return "Size"
        case (.name, .ar): return "الاسم"
        case (.name, _): return "Name"
        case (.growth, .ar): return "النمو"
        case (.growth, _): return "Growth"
        }
    }
}

struct ExplorerNode: Codable, Equatable, Identifiable {
    var id: String { path }
    var name: String
    var path: String
    var logicalBytes: Int64
    var allocatedBytes: Int64
    var category: StorageCategory
    var isDirectory: Bool
    var permissionRestricted: Bool
    var skippedCloudPlaceholders: Int
    var children: [ExplorerNode]
    var fileCount: Int
    var growthBytes: Int64?
    var coveragePartial: Bool = false

    init(
        name: String,
        path: String,
        logicalBytes: Int64,
        allocatedBytes: Int64,
        category: StorageCategory,
        isDirectory: Bool,
        permissionRestricted: Bool,
        skippedCloudPlaceholders: Int,
        children: [ExplorerNode],
        fileCount: Int,
        growthBytes: Int64?,
        coveragePartial: Bool = false
    ) {
        self.name = name
        self.path = path
        self.logicalBytes = logicalBytes
        self.allocatedBytes = allocatedBytes
        self.category = category
        self.isDirectory = isDirectory
        self.permissionRestricted = permissionRestricted
        self.skippedCloudPlaceholders = skippedCloudPlaceholders
        self.children = children
        self.fileCount = fileCount
        self.growthBytes = growthBytes
        self.coveragePartial = coveragePartial
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        path = try c.decode(String.self, forKey: .path)
        logicalBytes = try c.decode(Int64.self, forKey: .logicalBytes)
        allocatedBytes = try c.decode(Int64.self, forKey: .allocatedBytes)
        category = try c.decode(StorageCategory.self, forKey: .category)
        isDirectory = try c.decode(Bool.self, forKey: .isDirectory)
        permissionRestricted = try c.decode(Bool.self, forKey: .permissionRestricted)
        skippedCloudPlaceholders = try c.decode(Int.self, forKey: .skippedCloudPlaceholders)
        children = try c.decode([ExplorerNode].self, forKey: .children)
        fileCount = try c.decode(Int.self, forKey: .fileCount)
        growthBytes = try c.decodeIfPresent(Int64.self, forKey: .growthBytes)
        coveragePartial = try c.decodeIfPresent(Bool.self, forKey: .coveragePartial) ?? false
    }
}

struct LargeFileItem: Codable, Equatable, Identifiable {
    var id: String { path }
    var name: String
    var path: String
    var sizeBytes: Int64
    var allocatedBytes: Int64
    var fileType: String
    var modifiedAt: Date?
    var isHardlinkDeduplicated: Bool
}

struct DuplicateGroup: Codable, Equatable, Identifiable {
    var id: String { sha256Prefix + ":" + String(sizeBytes) }
    var sha256Prefix: String
    var sizeBytes: Int64
    var filePaths: [String]
    var fileType: String
    var apparentReclaimableBytes: Int64 {
        Int64(max(0, filePaths.count - 1)) * sizeBytes
    }
}

struct DuplicateScanOutcome: Equatable {
    var groups: [DuplicateGroup]
    var filesOpenedForHash: Int
    var skippedReadErrors: Int
    var skippedModifiedDuringHash: Int
    var timedOut: Bool
    var cancelled: Bool
}

// MARK: - AI Tools, Projects, Development & Services

enum RiskLevel: String, Codable, CaseIterable {
    case lowRiskReview, requiresVerification, protected, systemManaged, unknown
    var color: Color {
        switch self {
        case .lowRiskReview: return Color(red: 0.063, green: 0.725, blue: 0.506)
        case .requiresVerification: return Color(red: 0.961, green: 0.620, blue: 0.043)
        case .protected: return Color(red: 0.145, green: 0.388, blue: 0.922)
        case .systemManaged: return .secondary
        case .unknown: return .gray
        }
    }
    func label(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.lowRiskReview, .ar): return "مراجعة منخفضة المخاطرة"
        case (.lowRiskReview, _): return "Low-risk review"
        case (.requiresVerification, .ar): return "يتطلب تحققًا"
        case (.requiresVerification, _): return "Requires verification"
        case (.protected, .ar): return "محمي"
        case (.protected, _): return "Protected"
        case (.systemManaged, .ar): return "مدار من النظام"
        case (.systemManaged, _): return "System-managed"
        case (.unknown, .ar): return "غير معروف"
        case (.unknown, _): return "Unknown"
        }
    }
}

struct AIToolReport: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var installed: Bool // kept for backwards compatibility; equals app/CLI detected OR data present
    var isInstalledApp: Bool
    var totalBytes: Int64
    var downloadableBytes: Int64
    var userDataBytes: Int64
    var isPartialEstimate: Bool
    var worktreeCount: Int
    var managedDirs: [String]
    var pathSizes: [String: Int64]
    var breakdown: [String: Int64]
    var freshness: String
    var risk: RiskLevel
    var reviewNote: String

    init(
        id: String,
        name: String,
        installed: Bool,
        totalBytes: Int64,
        worktreeCount: Int,
        managedDirs: [String],
        breakdown: [String: Int64],
        freshness: String,
        risk: RiskLevel,
        reviewNote: String,
        isInstalledApp: Bool = false,
        downloadableBytes: Int64 = 0,
        userDataBytes: Int64 = 0,
        isPartialEstimate: Bool = false,
        pathSizes: [String: Int64] = [:]
    ) {
        self.id = id
        self.name = name
        self.installed = installed
        self.isInstalledApp = isInstalledApp
        self.totalBytes = totalBytes
        self.downloadableBytes = downloadableBytes
        self.userDataBytes = userDataBytes
        self.isPartialEstimate = isPartialEstimate
        self.worktreeCount = worktreeCount
        self.managedDirs = managedDirs
        self.pathSizes = pathSizes
        self.breakdown = breakdown
        self.freshness = freshness
        self.risk = risk
        self.reviewNote = reviewNote
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        installed = try c.decode(Bool.self, forKey: .installed)
        isInstalledApp = try c.decodeIfPresent(Bool.self, forKey: .isInstalledApp) ?? installed
        totalBytes = try c.decode(Int64.self, forKey: .totalBytes)
        downloadableBytes = try c.decodeIfPresent(Int64.self, forKey: .downloadableBytes) ?? 0
        userDataBytes = try c.decodeIfPresent(Int64.self, forKey: .userDataBytes) ?? totalBytes
        isPartialEstimate = try c.decodeIfPresent(Bool.self, forKey: .isPartialEstimate) ?? false
        worktreeCount = try c.decode(Int.self, forKey: .worktreeCount)
        managedDirs = try c.decode([String].self, forKey: .managedDirs)
        pathSizes = try c.decodeIfPresent([String: Int64].self, forKey: .pathSizes) ?? [:]
        breakdown = try c.decode([String: Int64].self, forKey: .breakdown)
        freshness = try c.decode(String.self, forKey: .freshness)
        risk = try c.decode(RiskLevel.self, forKey: .risk)
        reviewNote = try c.decode(String.self, forKey: .reviewNote)
    }
}

struct WorktreeSummary: Codable, Equatable, Identifiable {
    var id: String { path }
    var name: String
    var path: String
    var branch: String
    var isDetached: Bool
    var isPrunable: Bool
}

struct ProjectReport: Codable, Equatable, Identifiable {
    var id: String { path }
    var name: String
    var path: String
    var isGitRepo: Bool
    var isLinkedWorktree: Bool
    var gitCommonDir: String?
    var hasRemoteTracking: Bool?
    var techStack: String
    var branch: String
    var modifiedCount: Int
    var untrackedCount: Int
    var stagedCount: Int
    var worktrees: [WorktreeSummary]
    var repoBytes: Int64
    var dependencyBytes: Int64
    var buildOutputBytes: Int64
    var lastActivity: Date?
    var potentialDuplicateGroup: String?
    var isSiblingCopy: Bool = false
    var siblingOfProject: String? = nil

    init(
        name: String,
        path: String,
        isGitRepo: Bool,
        isLinkedWorktree: Bool,
        techStack: String,
        branch: String,
        modifiedCount: Int,
        untrackedCount: Int,
        stagedCount: Int,
        worktrees: [WorktreeSummary],
        repoBytes: Int64,
        dependencyBytes: Int64,
        buildOutputBytes: Int64,
        lastActivity: Date?,
        potentialDuplicateGroup: String? = nil,
        gitCommonDir: String? = nil,
        hasRemoteTracking: Bool? = nil,
        isSiblingCopy: Bool = false,
        siblingOfProject: String? = nil
    ) {
        self.name = name
        self.path = path
        self.isGitRepo = isGitRepo
        self.isLinkedWorktree = isLinkedWorktree
        self.gitCommonDir = gitCommonDir
        self.hasRemoteTracking = hasRemoteTracking
        self.techStack = techStack
        self.branch = branch
        self.modifiedCount = modifiedCount
        self.untrackedCount = untrackedCount
        self.stagedCount = stagedCount
        self.worktrees = worktrees
        self.repoBytes = repoBytes
        self.dependencyBytes = dependencyBytes
        self.buildOutputBytes = buildOutputBytes
        self.lastActivity = lastActivity
        self.potentialDuplicateGroup = potentialDuplicateGroup
        self.isSiblingCopy = isSiblingCopy
        self.siblingOfProject = siblingOfProject
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        path = try c.decode(String.self, forKey: .path)
        isGitRepo = try c.decode(Bool.self, forKey: .isGitRepo)
        isLinkedWorktree = try c.decode(Bool.self, forKey: .isLinkedWorktree)
        gitCommonDir = try c.decodeIfPresent(String.self, forKey: .gitCommonDir)
        hasRemoteTracking = try c.decodeIfPresent(Bool.self, forKey: .hasRemoteTracking)
        techStack = try c.decode(String.self, forKey: .techStack)
        branch = try c.decode(String.self, forKey: .branch)
        modifiedCount = try c.decode(Int.self, forKey: .modifiedCount)
        untrackedCount = try c.decode(Int.self, forKey: .untrackedCount)
        stagedCount = try c.decode(Int.self, forKey: .stagedCount)
        worktrees = try c.decode([WorktreeSummary].self, forKey: .worktrees)
        repoBytes = try c.decode(Int64.self, forKey: .repoBytes)
        dependencyBytes = try c.decode(Int64.self, forKey: .dependencyBytes)
        buildOutputBytes = try c.decode(Int64.self, forKey: .buildOutputBytes)
        lastActivity = try c.decodeIfPresent(Date.self, forKey: .lastActivity)
        potentialDuplicateGroup = try c.decodeIfPresent(String.self, forKey: .potentialDuplicateGroup)
        isSiblingCopy = try c.decodeIfPresent(Bool.self, forKey: .isSiblingCopy) ?? false
        siblingOfProject = try c.decodeIfPresent(String.self, forKey: .siblingOfProject)
    }
}

struct LooseFileSuggestion: Codable, Equatable, Identifiable {
    var id: String { path }
    var path: String
    var name: String
    var suggestedBucket: String // e.g., "_Documents/Notes", "_Resources/Project-Files", "_Review/Unclassified"
    var reason: String
}

struct DevToolReport: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var status: String
    var version: String
    var storageBytes: Int64?
    var note: String
    var category: String
}

struct ServiceReport: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var detected: Bool
    var running: Bool
    var version: String
    var uptime: String?
    var cpuPercent: Double?
    var memoryBytes: Int64?
    var logBytes: Int64?
    var logPath: String?
    var checkedAt: Date
    var statusSource: String

    init(
        id: String,
        name: String,
        detected: Bool,
        running: Bool,
        version: String,
        uptime: String?,
        cpuPercent: Double?,
        memoryBytes: Int64?,
        logBytes: Int64?,
        logPath: String?,
        checkedAt: Date,
        statusSource: String = "process_table"
    ) {
        self.id = id
        self.name = name
        self.detected = detected
        self.running = running
        self.version = version
        self.uptime = uptime
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
        self.logBytes = logBytes
        self.logPath = logPath
        self.checkedAt = checkedAt
        self.statusSource = statusSource
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        detected = try c.decode(Bool.self, forKey: .detected)
        running = try c.decode(Bool.self, forKey: .running)
        version = try c.decode(String.self, forKey: .version)
        uptime = try c.decodeIfPresent(String.self, forKey: .uptime)
        cpuPercent = try c.decodeIfPresent(Double.self, forKey: .cpuPercent)
        memoryBytes = try c.decodeIfPresent(Int64.self, forKey: .memoryBytes)
        logBytes = try c.decodeIfPresent(Int64.self, forKey: .logBytes)
        logPath = try c.decodeIfPresent(String.self, forKey: .logPath)
        checkedAt = try c.decode(Date.self, forKey: .checkedAt)
        statusSource = try c.decodeIfPresent(String.self, forKey: .statusSource) ?? "process_table"
    }
}

struct CleanupPlanItem: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var path: String
    var estimatedBytes: Int64
    var category: String
    var risk: RiskLevel
    var reason: String
    var reproducibility: String
    var dependencies: String
    var officialMethod: String
    var recoveryNote: String
    var lastMeasured: Date
    var isHistorical: Bool = false
    var isGuaranteedSafe: Bool = false
    var relatedProcessRunning: Bool = false

    init(
        id: String,
        title: String,
        path: String,
        estimatedBytes: Int64,
        category: String,
        risk: RiskLevel,
        reason: String,
        reproducibility: String,
        dependencies: String,
        officialMethod: String,
        recoveryNote: String,
        lastMeasured: Date,
        isHistorical: Bool = false,
        isGuaranteedSafe: Bool = false,
        relatedProcessRunning: Bool = false
    ) {
        self.id = id
        self.title = title
        self.path = path
        self.estimatedBytes = estimatedBytes
        self.category = category
        self.risk = risk
        self.reason = reason
        self.reproducibility = reproducibility
        self.dependencies = dependencies
        self.officialMethod = officialMethod
        self.recoveryNote = recoveryNote
        self.lastMeasured = lastMeasured
        self.isHistorical = isHistorical
        self.isGuaranteedSafe = isGuaranteedSafe
        self.relatedProcessRunning = relatedProcessRunning
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        path = try c.decode(String.self, forKey: .path)
        estimatedBytes = try c.decode(Int64.self, forKey: .estimatedBytes)
        category = try c.decode(String.self, forKey: .category)
        risk = try c.decode(RiskLevel.self, forKey: .risk)
        reason = try c.decode(String.self, forKey: .reason)
        reproducibility = try c.decode(String.self, forKey: .reproducibility)
        dependencies = try c.decode(String.self, forKey: .dependencies)
        officialMethod = try c.decode(String.self, forKey: .officialMethod)
        recoveryNote = try c.decode(String.self, forKey: .recoveryNote)
        lastMeasured = try c.decode(Date.self, forKey: .lastMeasured)
        isHistorical = try c.decodeIfPresent(Bool.self, forKey: .isHistorical) ?? false
        isGuaranteedSafe = try c.decodeIfPresent(Bool.self, forKey: .isGuaranteedSafe) ?? false
        relatedProcessRunning = try c.decodeIfPresent(Bool.self, forKey: .relatedProcessRunning) ?? false
    }
}

// MARK: - App Uninstaller & Startup Items (v5.0.0)

struct AppLeftoverItem: Codable, Equatable, Identifiable {
    var id: String { path }
    var path: String
    var kind: String
    var sizeBytes: Int64
}

struct InstalledAppReport: Codable, Equatable, Identifiable {
    var id: String { bundlePath }
    var name: String
    var bundleID: String
    var version: String
    var bundlePath: String
    var appSizeBytes: Int64
    var leftovers: [AppLeftoverItem]
    var isRunning: Bool
    var isUserApp: Bool

    var leftoversSizeBytes: Int64 {
        leftovers.reduce(0) { $0 + $1.sizeBytes }
    }
    var totalSizeBytes: Int64 {
        appSizeBytes + leftoversSizeBytes
    }
}

struct StartupItemReport: Codable, Equatable, Identifiable {
    var id: String { plistPath }
    var label: String
    var plistPath: String
    var executable: String
    var scope: String // "user" | "system"
    var isEnabled: Bool
    var isLoaded: Bool
    var runAtLoad: Bool
    var keepAlive: Bool
}

struct CleanupExecutionSummary: Equatable {
    var movedCount: Int
    var failedCount: Int
    var estimatedFreedBytes: Int64
    var actualFreeDeltaBytes: Int64
    var blockedPaths: [String]
}

// MARK: - Isolated Mode Session State (Real vs Demo never share UI state!)

struct ModeSessionState {
    var explorerStack: [ExplorerNode] = []
    var selectedExplorerNodeID: String? = nil
    var explorerSearchQuery: String = ""
    var explorerSortOrder: ExplorerSortOrder = .size
    var duplicateGroups: [DuplicateGroup] = []
    var lastScanID: String? = nil
    var oneShotSnapshot: SpaceSnapshot? = nil

    mutating func resetTransient() {
        explorerStack = []
        selectedExplorerNodeID = nil
        explorerSearchQuery = ""
    }
}

// MARK: - Snapshots, Diff & Forecasting

struct SpaceSnapshot: Codable, Equatable, Identifiable {
    var id: String
    var timestamp: Date
    var scanScopeID: String
    var scanKind: ScanKind
    var maxDepth: Int
    var fileLimitPerDir: Int
    var volumeID: String
    var scanRoots: [String]
    var workspaceRoots: [String]
    var excludedPaths: [String]
    var deviceDisplayName: String
    var osVersion: String
    var accounting: APFSAccounting
    var categoryBytes: [String: Int64]
    var dirSizes: [String: Int64]
    var explorerRoots: [ExplorerNode]
    var largeFiles: [LargeFileItem]
    var aiTools: [AIToolReport]
    var projects: [ProjectReport]
    var looseRootFiles: [String]
    var brokenReferences: [String]
    var devTools: [DevToolReport]
    var services: [ServiceReport]
    var cleanupCandidates: [CleanupPlanItem]
    var isDemo: Bool
    var updateActive: Bool
    var isOneShotFolderScan: Bool
    var coveragePartial: Bool
    var coverageNote: String
    var permissionDeniedCount: Int
    var skippedCloudCount: Int
    var errorsCount: Int

    init(
        id: String,
        timestamp: Date,
        scanScopeID: String,
        scanRoots: [String],
        deviceDisplayName: String,
        osVersion: String,
        accounting: APFSAccounting,
        categoryBytes: [String: Int64],
        dirSizes: [String: Int64],
        explorerRoots: [ExplorerNode],
        largeFiles: [LargeFileItem],
        aiTools: [AIToolReport],
        projects: [ProjectReport],
        looseRootFiles: [String],
        brokenReferences: [String],
        devTools: [DevToolReport],
        services: [ServiceReport],
        cleanupCandidates: [CleanupPlanItem],
        isDemo: Bool,
        updateActive: Bool,
        coverageNote: String,
        permissionDeniedCount: Int,
        skippedCloudCount: Int,
        scanKind: ScanKind = .quick,
        maxDepth: Int = 1,
        fileLimitPerDir: Int = 50000,
        volumeID: String = "",
        workspaceRoots: [String] = [],
        excludedPaths: [String] = [],
        isOneShotFolderScan: Bool = false,
        coveragePartial: Bool = false,
        errorsCount: Int = 0
    ) {
        self.id = id
        self.timestamp = timestamp
        self.scanScopeID = scanScopeID
        self.scanKind = scanKind
        self.maxDepth = maxDepth
        self.fileLimitPerDir = fileLimitPerDir
        self.volumeID = volumeID.isEmpty ? accounting.containerReference : volumeID
        self.scanRoots = scanRoots
        self.workspaceRoots = workspaceRoots
        self.excludedPaths = excludedPaths
        self.deviceDisplayName = deviceDisplayName
        self.osVersion = osVersion
        self.accounting = accounting
        self.categoryBytes = categoryBytes
        self.dirSizes = dirSizes
        self.explorerRoots = explorerRoots
        self.largeFiles = largeFiles
        self.aiTools = aiTools
        self.projects = projects
        self.looseRootFiles = looseRootFiles
        self.brokenReferences = brokenReferences
        self.devTools = devTools
        self.services = services
        self.cleanupCandidates = cleanupCandidates
        self.isDemo = isDemo
        self.updateActive = updateActive
        self.isOneShotFolderScan = isOneShotFolderScan
        self.coveragePartial = coveragePartial
        self.coverageNote = coverageNote
        self.permissionDeniedCount = permissionDeniedCount
        self.skippedCloudCount = skippedCloudCount
        self.errorsCount = errorsCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        timestamp = try c.decode(Date.self, forKey: .timestamp)
        scanScopeID = try c.decode(String.self, forKey: .scanScopeID)
        scanKind = try c.decodeIfPresent(ScanKind.self, forKey: .scanKind) ?? .quick
        maxDepth = try c.decodeIfPresent(Int.self, forKey: .maxDepth) ?? 1
        fileLimitPerDir = try c.decodeIfPresent(Int.self, forKey: .fileLimitPerDir) ?? 50000
        accounting = try c.decode(APFSAccounting.self, forKey: .accounting)
        volumeID = try c.decodeIfPresent(String.self, forKey: .volumeID) ?? accounting.containerReference
        scanRoots = try c.decode([String].self, forKey: .scanRoots)
        workspaceRoots = try c.decodeIfPresent([String].self, forKey: .workspaceRoots) ?? []
        excludedPaths = try c.decodeIfPresent([String].self, forKey: .excludedPaths) ?? []
        deviceDisplayName = try c.decode(String.self, forKey: .deviceDisplayName)
        osVersion = try c.decode(String.self, forKey: .osVersion)
        categoryBytes = try c.decode([String: Int64].self, forKey: .categoryBytes)
        dirSizes = try c.decode([String: Int64].self, forKey: .dirSizes)
        explorerRoots = try c.decode([ExplorerNode].self, forKey: .explorerRoots)
        largeFiles = try c.decode([LargeFileItem].self, forKey: .largeFiles)
        aiTools = try c.decode([AIToolReport].self, forKey: .aiTools)
        projects = try c.decode([ProjectReport].self, forKey: .projects)
        looseRootFiles = try c.decode([String].self, forKey: .looseRootFiles)
        brokenReferences = try c.decode([String].self, forKey: .brokenReferences)
        devTools = try c.decode([DevToolReport].self, forKey: .devTools)
        services = try c.decode([ServiceReport].self, forKey: .services)
        cleanupCandidates = try c.decode([CleanupPlanItem].self, forKey: .cleanupCandidates)
        isDemo = try c.decode(Bool.self, forKey: .isDemo)
        updateActive = try c.decode(Bool.self, forKey: .updateActive)
        isOneShotFolderScan = try c.decodeIfPresent(Bool.self, forKey: .isOneShotFolderScan) ?? false
        coveragePartial = try c.decodeIfPresent(Bool.self, forKey: .coveragePartial) ?? false
        coverageNote = try c.decode(String.self, forKey: .coverageNote)
        permissionDeniedCount = try c.decode(Int.self, forKey: .permissionDeniedCount)
        skippedCloudCount = try c.decode(Int.self, forKey: .skippedCloudCount)
        errorsCount = try c.decodeIfPresent(Int.self, forKey: .errorsCount) ?? 0
    }
}

enum ComparisonPeriod: String, CaseIterable, Identifiable {
    case previous, last24h, last7d, last30d
    var id: String { rawValue }
    func title(_ lang: AppLanguage) -> String {
        switch (self, lang.resolved) {
        case (.previous, .ar): return "السابق"
        case (.previous, _): return "Previous"
        case (.last24h, .ar): return "24 ساعة"
        case (.last24h, _): return "24h"
        case (.last7d, .ar): return "7 أيام"
        case (.last7d, _): return "7d"
        case (.last30d, .ar): return "30 يومًا"
        case (.last30d, _): return "30d"
        }
    }
}

struct DirGrowthEntry: Identifiable, Equatable {
    var id: String { path }
    var path: String
    var name: String
    var previousBytes: Int64
    var currentBytes: Int64
    var deltaBytes: Int64 { currentBytes - previousBytes }
    var percentChange: Double? {
        guard previousBytes > 0 else { return nil }
        return (Double(deltaBytes) / Double(previousBytes)) * 100.0
    }
}

struct LargestChangeItem: Identifiable, Equatable {
    var id: String { kind + ":" + path }
    var path: String
    var name: String
    var kind: String // "grew", "new", "shrunk", "missing", "notMeasured"
    var previousBytes: Int64
    var currentBytes: Int64
    var deltaBytes: Int64
    var reason: String
}

struct SpaceDiffResult: Equatable {
    var comparable: Bool
    var reason: String?
    var baselineDate: Date?
    var currentDate: Date
    var baselineScanKind: ScanKind? = nil
    var currentScanKind: ScanKind? = nil
    var elapsedSeconds: TimeInterval? = nil
    var netFreeDeltaBytes: Int64
    var growingDirs: [DirGrowthEntry]
    var shrunkOrRemovedDirs: [DirGrowthEntry]
    var newDirs: [DirGrowthEntry] = []
    var missingDirs: [DirGrowthEntry] = []
    var notMeasuredDirs: [String] = []
    var newLargeFiles: [LargeFileItem]
    var largestChanges: [LargestChangeItem] = []
    var confidence: String
}

struct ForecastResult: Equatable {
    var hasEnoughHistory: Bool
    var avgDailyGrowthBytes: Int64?
    var avgWeeklyGrowthBytes: Int64?
    var estimatedDaysToWarning: Int?
    var confidence: String
    var explanationAR: String
    var explanationEN: String
}

// MARK: - Strict Allowlist Export DTO (Redacted by Default!)

struct SanitizedExportReport: Codable, Equatable {
    struct AccountingDTO: Codable, Equatable {
        var containerCeilingBytes: Int64
        var selectedVolumeUsedBytes: Int64
        var otherVolumesTotalBytes: Int64
        var containerOverheadBytes: Int64
        var freeUnallocatedBytes: Int64
        var purgeableEstimateBytes: Int64?
        var isExternal: Bool
        var source: String
    }
    struct FolderDTO: Codable, Equatable {
        var alias: String
        var category: String
        var allocatedBytes: Int64
        var logicalBytes: Int64
        var fileCount: Int
        var permissionRestricted: Bool
        var coveragePartial: Bool
        var children: [FolderDTO]
    }
    struct LargeFileDTO: Codable, Equatable {
        var alias: String
        var fileType: String
        var sizeBytes: Int64
        var allocatedBytes: Int64
    }
    struct AIToolDTO: Codable, Equatable {
        var tool: String
        var installedApp: Bool
        var isPartialEstimate: Bool
        var totalBytes: Int64
        var downloadableBytes: Int64
        var userDataBytes: Int64
        var worktreeCount: Int
        var risk: String
        var breakdown: [String: Int64]
        var pathAliases: [String]
    }
    struct ProjectDTO: Codable, Equatable {
        var alias: String
        var techStack: String
        var isGitRepo: Bool
        var isLinkedWorktree: Bool
        var isSiblingCopy: Bool
        var branchAlias: String
        var modifiedCount: Int
        var untrackedCount: Int
        var stagedCount: Int
        var worktreeCount: Int
    }
    struct ServiceDTO: Codable, Equatable {
        var service: String
        var running: Bool
        var version: String
        var uptime: String?
        var cpuPercent: Double?
        var memoryBytes: Int64?
        var logBytes: Int64?
        var statusSource: String
    }
    struct CleanupItemDTO: Codable, Equatable {
        var id: String
        var label: String
        var pathAlias: String
        var estimatedBytes: Int64
        var category: String
        var risk: String
        var isHistorical: Bool
    }

    var schemaVersion: String
    var redacted: Bool
    var exportedAt: Date
    var appVersion: String
    var isDemo: Bool
    var scanKind: String
    var osFamily: String
    var deviceLabel: String
    var scopeAlias: String
    var accounting: AccountingDTO
    var categories: [String: Int64]
    var folders: [FolderDTO]
    var largeFiles: [LargeFileDTO]
    var aiTools: [AIToolDTO]
    var projects: [ProjectDTO]
    var services: [ServiceDTO]
    var cleanupItems: [CleanupItemDTO]
    var coveragePartial: Bool
    var permissionDeniedCount: Int
    var skippedCloudCount: Int
    var updateActive: Bool
}

// MARK: - Settings

struct AppSettings: Codable, Equatable {
    var onboardingCompleted: Bool = false
    var language: AppLanguage = .system
    var persona: UserPersona = .developer
    var appearance: AppearanceMode = .system
    var unitSystem: UnitSystem = .binary
    var menuBarMode: MenuBarDisplayMode = .iconAndFree
    var selectedVolumePath: String = "/System/Volumes/Data"
    var scanRoots: [String] = []
    var workspaceRoots: [String] = []
    var excludedPaths: [String] = []
    var protectedPaths: [String] = []
    var ignoredRecommendationIDs: [String] = []
    var reviewedRecommendationIDs: [String] = []
    var ignoredGrowthPaths: [String] = []
    var thresholds: ThresholdConfig = ThresholdConfig()
    var smartSpaceGoalGB: Double? = nil
    var reduceMotionOverride: Bool = false
    var developerMode: Bool = true
    var includeDevDiscovery: Bool = true
    var privacyMode: Bool = false
    var demoMode: Bool = false
    var launchAtLogin: Bool = false
    var alertsEnabled: Bool = false
    var autoLightMonitor: Bool = false
    var watchSiblingCopiesAlert: Bool = false
    var monitorIntervalMinutes: Int = 30
    var historyRetention: Int = 180
    var largeFileThresholdBytes: Int64 = 100 * 1_048_576
    var fileLimitPerDir: Int = 50_000

    static func defaultScanRoots(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [String] {
        let fm = FileManager.default
        let candidates = ["Desktop", "Downloads", "Documents", "Applications"]
            .map { ScanPolicy.normalizePath(home.appendingPathComponent($0).path) }
            .filter { p in
                var isDir: ObjCBool = false
                return fm.fileExists(atPath: p, isDirectory: &isDir) && isDir.boolValue
            }
        return candidates.isEmpty ? [ScanPolicy.normalizePath(home.path)] : candidates
    }

    static func defaultWorkspaceRoots(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [String] {
        let fm = FileManager.default
        let relative = ["Applications/ai-Apps", "Projects", "Developer", "Code", "workspace", "repos"]
        return relative
            .map { ScanPolicy.normalizePath(home.appendingPathComponent($0).path) }
            .filter { p in
                var isDir: ObjCBool = false
                return fm.fileExists(atPath: p, isDirectory: &isDir) && isDir.boolValue
            }
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        onboardingCompleted = try c.decodeIfPresent(Bool.self, forKey: .onboardingCompleted) ?? false
        language = try c.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .system
        persona = try c.decodeIfPresent(UserPersona.self, forKey: .persona) ?? .developer
        appearance = try c.decodeIfPresent(AppearanceMode.self, forKey: .appearance) ?? .system
        unitSystem = try c.decodeIfPresent(UnitSystem.self, forKey: .unitSystem) ?? .binary
        menuBarMode = try c.decodeIfPresent(MenuBarDisplayMode.self, forKey: .menuBarMode) ?? .iconAndFree
        selectedVolumePath = try c.decodeIfPresent(String.self, forKey: .selectedVolumePath) ?? "/System/Volumes/Data"
        scanRoots = try c.decodeIfPresent([String].self, forKey: .scanRoots) ?? []
        workspaceRoots = try c.decodeIfPresent([String].self, forKey: .workspaceRoots) ?? []
        excludedPaths = try c.decodeIfPresent([String].self, forKey: .excludedPaths) ?? []
        protectedPaths = try c.decodeIfPresent([String].self, forKey: .protectedPaths) ?? []
        ignoredRecommendationIDs = try c.decodeIfPresent([String].self, forKey: .ignoredRecommendationIDs) ?? []
        reviewedRecommendationIDs = try c.decodeIfPresent([String].self, forKey: .reviewedRecommendationIDs) ?? []
        ignoredGrowthPaths = try c.decodeIfPresent([String].self, forKey: .ignoredGrowthPaths) ?? []
        thresholds = try c.decodeIfPresent(ThresholdConfig.self, forKey: .thresholds) ?? ThresholdConfig()
        smartSpaceGoalGB = try c.decodeIfPresent(Double.self, forKey: .smartSpaceGoalGB)
        reduceMotionOverride = try c.decodeIfPresent(Bool.self, forKey: .reduceMotionOverride) ?? false
        developerMode = try c.decodeIfPresent(Bool.self, forKey: .developerMode) ?? true
        includeDevDiscovery = try c.decodeIfPresent(Bool.self, forKey: .includeDevDiscovery) ?? true
        privacyMode = try c.decodeIfPresent(Bool.self, forKey: .privacyMode) ?? false
        demoMode = try c.decodeIfPresent(Bool.self, forKey: .demoMode) ?? false
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        alertsEnabled = try c.decodeIfPresent(Bool.self, forKey: .alertsEnabled) ?? false
        autoLightMonitor = try c.decodeIfPresent(Bool.self, forKey: .autoLightMonitor) ?? false
        watchSiblingCopiesAlert = try c.decodeIfPresent(Bool.self, forKey: .watchSiblingCopiesAlert) ?? false
        monitorIntervalMinutes = try c.decodeIfPresent(Int.self, forKey: .monitorIntervalMinutes) ?? 30
        historyRetention = try c.decodeIfPresent(Int.self, forKey: .historyRetention) ?? 180
        largeFileThresholdBytes = try c.decodeIfPresent(Int64.self, forKey: .largeFileThresholdBytes) ?? (100 * 1_048_576)
        fileLimitPerDir = try c.decodeIfPresent(Int.self, forKey: .fileLimitPerDir) ?? 50_000
    }
}
