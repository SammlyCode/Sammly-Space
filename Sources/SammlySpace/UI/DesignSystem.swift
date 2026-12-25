import AppKit
import SwiftUI

// MARK: - Brand Design System, Official Circular Sammly Logo & Native Motion Helpers

enum SpaceTheme {
    static let primary = Color(red: 0.145, green: 0.388, blue: 0.922) // #2563EB
    static let cyan = Color(red: 0.024, green: 0.714, blue: 0.831)    // #06B6D4
    static let success = Color(red: 0.063, green: 0.725, blue: 0.506) // #10B981
    static let warning = Color(red: 0.961, green: 0.620, blue: 0.043) // #F59E0B
    static let critical = Color(red: 0.937, green: 0.267, blue: 0.267)// #EF4444

    static func canvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.043, green: 0.067, blue: 0.125) : Color(red: 0.957, green: 0.965, blue: 0.980)
    }
    static func sidebar(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.059, green: 0.086, blue: 0.153) : Color(red: 0.925, green: 0.941, blue: 0.969)
    }
    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.086, green: 0.122, blue: 0.204) : Color.white
    }
    static func border(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.08)
    }

    static func spring(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)
    }
    static func quickEase(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
    }
}

/// Loads the official circular Sammly brand logo bundled in Resources (cached once).
enum SammlyBrandAsset {
    static let circularLogo: NSImage? = {
        if let p = Bundle.main.path(forResource: "sammly-icon", ofType: "png"),
           let img = NSImage(contentsOfFile: p) {
            return img
        }
        return nil
    }()
}

/// Official circular Sammly logo framed by a subtle segmented storage capacity ring.
struct SammlySpaceLogoMark: View {
    var size: CGFloat = 28
    var showSquircle: Bool = true

    var body: some View {
        ZStack {
            if showSquircle {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.059, green: 0.090, blue: 0.165), Color(red: 0.039, green: 0.102, blue: 0.184)], startPoint: .topLeading, endPoint: .bottomTrailing))
            } else {
                Circle()
                    .fill(Color(red: 0.059, green: 0.090, blue: 0.165))
            }

            // Segmented APFS-inspired capacity ring
            Circle()
                .stroke(Color.white.opacity(0.10), lineWidth: size * 0.068)
                .padding(size * 0.12)
            Circle()
                .trim(from: 0, to: 0.50)
                .stroke(LinearGradient(colors: [SpaceTheme.primary, SpaceTheme.cyan], startPoint: .topLeading, endPoint: .bottomTrailing), style: StrokeStyle(lineWidth: size * 0.072, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(size * 0.12)
            Circle()
                .trim(from: 0.57, to: 0.74)
                .stroke(SpaceTheme.success, style: StrokeStyle(lineWidth: size * 0.072, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(size * 0.12)
            Circle()
                .trim(from: 0.80, to: 0.91)
                .stroke(SpaceTheme.warning, style: StrokeStyle(lineWidth: size * 0.072, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(size * 0.12)

            // Crisp white circular plate + official Sammly circular logo
            Circle()
                .fill(LinearGradient(colors: [.white, Color(red: 0.93, green: 0.95, blue: 0.97)], startPoint: .top, endPoint: .bottom))
                .padding(size * 0.21)

            if let img = SammlyBrandAsset.circularLogo {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(size * 0.26)
            } else {
                Text("S")
                    .font(.system(size: size * 0.34, weight: .bold, design: .rounded))
                    .foregroundStyle(SpaceTheme.primary)
            }
        }
        .frame(width: size, height: size)
        .overlay(
            Group {
                if showSquircle {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .strokeBorder(SpaceTheme.cyan.opacity(0.28), lineWidth: 0.7)
                } else {
                    Circle().strokeBorder(SpaceTheme.cyan.opacity(0.28), lineWidth: 0.7)
                }
            }
        )
        .accessibilityLabel("Sammly Space Logo")
    }
}

/// Refined subtle Sammly brand attribution footer for Sidebar, Onboarding, About & Menu Bar.
struct SammlyBrandFooter: View {
    let lang: AppLanguage
    var compact: Bool = false

    var body: some View {
        HStack(spacing: compact ? 6 : 8) {
            SammlySpaceLogoMark(size: compact ? 16 : 20, showSquircle: false)
            Text(ProductInfo.signature(lang))
                .font(compact ? .caption2.weight(.medium) : .caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Ensures Latin filesystem paths & Git branches keep left-to-right character order inside RTL Arabic layouts.
struct LTRPathText: View {
    let text: String
    var font: Font = .caption.monospaced()
    var color: Color = .secondary
    var lineLimit: Int = 1

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(lineLimit)
            .truncationMode(.middle)
            .environment(\.layoutDirection, .leftToRight)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Active-only animated SF Symbol compatible with macOS 14+ (uses `.rotate` on macOS 15+, `.pulse` on macOS 14).
struct ScanActivityIcon: View {
    let systemName: String
    let isActive: Bool
    let reduceMotion: Bool

    var body: some View {
        let animate = isActive && !reduceMotion
        if #available(macOS 15.0, *) {
            Image(systemName: systemName)
                .symbolEffect(.rotate, isActive: animate)
        } else {
            Image(systemName: systemName)
                .symbolEffect(.pulse, isActive: animate)
        }
    }
}

// MARK: - Core Layout Components

struct SpaceCard<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    var padding: CGFloat = 16
    var fillHeight: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: fillHeight ? .infinity : nil, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SpaceTheme.card(scheme))
                    .shadow(color: Color.black.opacity(scheme == .dark ? 0.24 : 0.045), radius: 10, x: 0, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(SpaceTheme.border(scheme), lineWidth: 1)
            )
    }
}

struct StatusPill: View {
    let text: String
    let color: Color
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon).font(.caption2.weight(.semibold))
            }
            Text(text).font(.caption.weight(.semibold)).lineLimit(1)
        }
        .padding(.horizontal, 8.5)
        .padding(.vertical, 3.5)
        .foregroundStyle(color)
        .background(Capsule().fill(color.opacity(0.15)))
        .overlay(Capsule().strokeBorder(color.opacity(0.32), lineWidth: 0.7))
    }
}

struct SpaceMetricCard: View {
    let title: String
    let value: String
    let detail: String
    let symbol: String
    let tint: Color
    var reduceMotion: Bool = false

    var body: some View {
        SpaceCard(padding: 13, fillHeight: true) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 26, height: 26)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(tint.opacity(0.14)))
                    Spacer()
                }
                Text(value)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(title).font(.callout.weight(.semibold)).lineLimit(1)
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }
}

// MARK: - Segmented Storage Visualization

struct SegmentSlice: Identifiable {
    var id: String { label }
    let label: String
    let bytes: Int64
    let color: Color
    let category: StorageCategory?
}

struct SegmentedStorageBar: View {
    let slices: [SegmentSlice]
    let totalBytes: Int64
    let unitSystem: UnitSystem
    var reduceMotion: Bool = false
    var onTapCategory: ((StorageCategory) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(slices) { sl in
                        let w = totalBytes > 0 ? max(4, (geo.size.width - CGFloat(slices.count * 2)) * CGFloat(Double(sl.bytes) / Double(totalBytes))) : 4
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(sl.color)
                            .frame(width: w)
                            .animation(SpaceTheme.spring(reduceMotion: reduceMotion), value: sl.bytes)
                            .help("\(sl.label): \(StorageUnits.format(sl.bytes, system: unitSystem))")
                            .onTapGesture {
                                if let cat = sl.category { onTapCategory?(cat) }
                            }
                    }
                }
            }
            .frame(height: 16)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: min(4, max(1, slices.count))), alignment: .leading, spacing: 6) {
                ForEach(slices) { sl in
                    HStack(spacing: 6) {
                        Circle().fill(sl.color).frame(width: 8, height: 8)
                        Text(sl.label).font(.caption).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(StorageUnits.format(sl.bytes, system: unitSystem, decimals: 1))
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                            .contentTransition(reduceMotion ? .identity : .numericText())
                            .lineLimit(1)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if let cat = sl.category { onTapCategory?(cat) }
                    }
                }
            }
        }
    }
}

// MARK: - Animated Capacity Ring

struct SpaceCapacityRing: View {
    let usedFraction: Double
    let percentInt: Int
    let subtitle: String
    let tint: Color
    var size: CGFloat = 136
    var lineWidth: CGFloat = 14
    var reduceMotion: Bool = false

    @State private var shown: Double = 0

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.14), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(min(1, max(0, shown))))
                .stroke(
                    AngularGradient(colors: [SpaceTheme.primary, SpaceTheme.cyan, tint], center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text("\(percentInt)%")
                    .font(.system(size: size > 110 ? 28 : 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                Text(subtitle)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(percentInt)% \(subtitle)")
        .onAppear {
            if reduceMotion { shown = usedFraction }
            else { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { shown = usedFraction } }
        }
        .onChange(of: usedFraction) { _, nv in
            if reduceMotion { shown = nv }
            else { withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) { shown = nv } }
        }
    }
}

// MARK: - Interactive Treemap View (Pure SwiftUI with Selection Highlight)

struct TreemapView: View {
    let nodes: [ExplorerNode]
    let unitSystem: UnitSystem
    var selectedID: String? = nil
    let onSelect: (ExplorerNode) -> Void
    var onDrillIn: ((ExplorerNode) -> Void)? = nil

    var body: some View {
        let top = Array(nodes.filter { $0.allocatedBytes > 0 }.sorted { $0.allocatedBytes > $1.allocatedBytes }.prefix(12))
        let total = max(1, top.reduce(0) { $0 + $1.allocatedBytes })

        GeometryReader { geo in
            let cols = splitRects(items: top, total: Double(total), rect: CGRect(origin: .zero, size: geo.size))
            ZStack(alignment: .topLeading) {
                ForEach(cols, id: \.node.id) { item in
                    let isSel = item.node.id == selectedID
                    Button {
                        onSelect(item.node)
                    } label: {
                        ZStack(alignment: .bottomLeading) {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(item.node.category.color.opacity(isSel ? 1.0 : 0.82))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(isSel ? Color.white : Color.clear, lineWidth: isSel ? 2.5 : 0)
                                )
                            if item.rect.width > 74 && item.rect.height > 44 {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 4) {
                                        Text(item.node.name)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        if !item.node.children.isEmpty {
                                            Image(systemName: "chevron.forward.circle.fill")
                                                .font(.caption2)
                                                .foregroundStyle(.white.opacity(0.85))
                                        }
                                    }
                                    Text(StorageUnits.format(item.node.allocatedBytes, system: unitSystem, decimals: 1))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.92))
                                }
                                .padding(8)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .simultaneousGesture(TapGesture(count: 2).onEnded {
                        if !item.node.children.isEmpty { onDrillIn?(item.node) }
                    })
                    .frame(width: max(8, item.rect.width - 4), height: max(8, item.rect.height - 4))
                    .offset(x: item.rect.minX + 2, y: item.rect.minY + 2)
                    .help("\(item.node.name) — \(StorageUnits.format(item.node.allocatedBytes, system: unitSystem))")
                    .accessibilityLabel("\(item.node.name), \(StorageUnits.format(item.node.allocatedBytes, system: unitSystem))")
                }
            }
        }
    }

    private func splitRects(items: [ExplorerNode], total: Double, rect: CGRect) -> [(node: ExplorerNode, rect: CGRect)] {
        guard !items.isEmpty, rect.width > 2, rect.height > 2 else { return [] }
        if items.count == 1 { return [(items[0], rect)] }
        let mid = max(1, items.count / 2)
        let leftItems = Array(items.prefix(mid))
        let rightItems = Array(items.dropFirst(mid))
        let leftSum = Double(leftItems.reduce(0) { $0 + $1.allocatedBytes })
        let frac = CGFloat(leftSum / max(1, total))
        if rect.width >= rect.height {
            let w = rect.width * frac
            return splitRects(items: leftItems, total: leftSum, rect: CGRect(x: rect.minX, y: rect.minY, width: w, height: rect.height))
                + splitRects(items: rightItems, total: max(1, total - leftSum), rect: CGRect(x: rect.minX + w, y: rect.minY, width: rect.width - w, height: rect.height))
        } else {
            let h = rect.height * frac
            return splitRects(items: leftItems, total: leftSum, rect: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: h))
                + splitRects(items: rightItems, total: max(1, total - leftSum), rect: CGRect(x: rect.minX, y: rect.minY + h, width: rect.width, height: rect.height - h))
        }
    }
}

// MARK: - Interactive 2-Ring Sunburst (Honestly labeled when only 1 level exists!)

struct SunburstView: View {
    let nodes: [ExplorerNode]
    let unitSystem: UnitSystem
    let centerTitle: String
    var selectedID: String? = nil
    let lang: AppLanguage
    let onSelect: (ExplorerNode) -> Void

    var hasNestedChildren: Bool {
        nodes.contains { !$0.children.isEmpty }
    }

    var body: some View {
        let top = Array(nodes.filter { $0.allocatedBytes > 0 }.sorted { $0.allocatedBytes > $1.allocatedBytes }.prefix(12))
        let total = max(1.0, Double(top.reduce(0) { $0 + $1.allocatedBytes }))

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                StatusPill(
                    text: hasNestedChildren
                        ? (lang == .ar ? "مخطط شمسي من مستويين" : "2-Level Sunburst")
                        : (lang == .ar ? "مخطط حلقي (مستوى واحد)" : "Ring Breakdown (1 level)"),
                    color: hasNestedChildren ? SpaceTheme.cyan : .secondary,
                    icon: hasNestedChildren ? "circle.circle" : "circle"
                )
                Spacer()
            }
            HStack(spacing: 24) {
                ZStack {
                    ForEach(Array(angles(top, total: total).enumerated()), id: \.offset) { _, seg in
                        let isSel = seg.node.id == selectedID
                        Circle()
                            .trim(from: CGFloat(seg.start), to: CGFloat(max(seg.start + 0.008, seg.end - 0.006)))
                            .stroke(seg.node.category.color.opacity(isSel ? 1.0 : 0.86), style: StrokeStyle(lineWidth: isSel ? 34 : 28, lineCap: .butt))
                            .frame(width: 174, height: 174)
                            .rotationEffect(.degrees(-90))
                            .onTapGesture { onSelect(seg.node) }

                        // Outer nested ring for subdirectories (level 2!)
                        if !seg.node.children.isEmpty {
                            let validKids = Array(seg.node.children.filter { $0.allocatedBytes > 0 }.prefix(6))
                            let cTotal = max(1.0, Double(validKids.reduce(0) { $0 + $1.allocatedBytes }))
                            let span = max(0, seg.end - seg.start - 0.006)
                            ForEach(Array(angles(validKids, total: cTotal).enumerated()), id: \.offset) { _, ch in
                                let chSel = ch.node.id == selectedID
                                Circle()
                                    .trim(from: CGFloat(seg.start + ch.start * span), to: CGFloat(seg.start + max(ch.start + 0.01, ch.end - 0.007) * span))
                                    .stroke(seg.node.category.color.opacity(chSel ? 0.95 : 0.48), style: StrokeStyle(lineWidth: chSel ? 22 : 18, lineCap: .butt))
                                    .frame(width: 232, height: 232)
                                    .rotationEffect(.degrees(-90))
                                    .onTapGesture { onSelect(ch.node) }
                            }
                        }
                    }
                    VStack(spacing: 2) {
                        Text(centerTitle).font(.caption).foregroundStyle(.secondary)
                        Text(StorageUnits.format(Int64(total), system: unitSystem, decimals: 1))
                            .font(.title3.weight(.bold).monospacedDigit())
                    }
                }
                .frame(width: 266, height: 266)

                VStack(alignment: .leading, spacing: 7) {
                    ForEach(top.prefix(8)) { n in
                        let isSel = n.id == selectedID
                        Button { onSelect(n) } label: {
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 3).fill(n.category.color).frame(width: 10, height: 10)
                                Text(n.name).font(.callout.weight(isSel ? .bold : .medium)).lineLimit(1)
                                Spacer()
                                Text(StorageUnits.format(n.allocatedBytes, system: unitSystem, decimals: 1))
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 6).padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(isSel ? SpaceTheme.primary.opacity(0.14) : .clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: 240)
            }
        }
    }

    private func angles(_ list: [ExplorerNode], total: Double) -> [(node: ExplorerNode, start: Double, end: Double)] {
        var acc = 0.0
        return list.map { n in
            let frac = Double(n.allocatedBytes) / total
            let s = acc
            acc += frac
            return (n, s, acc)
        }
    }
}

// MARK: - Pure SwiftUI Segmented Control & Search Field (zero AppKit fallback artifacts)

struct SpaceSegmentedControl<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var selection: T
    var reduceMotion: Bool = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, opt in
                let active = selection == opt.0
                Button {
                    withAnimation(SpaceTheme.spring(reduceMotion: reduceMotion)) { selection = opt.0 }
                } label: {
                    Text(opt.1)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(active ? SpaceTheme.primary : .clear))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? [.isSelected] : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.06)))
    }
}

struct SpaceSearchBox: View {
    let placeholder: String
    @Binding var text: String
    @Environment(\.spaceQARender) private var qa
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.caption).foregroundStyle(.secondary)
            if qa {
                Text(text.isEmpty ? placeholder : text)
                    .font(.callout)
                    .foregroundStyle(text.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                TextField(placeholder, text: $text).textFieldStyle(.plain).font(.callout)
            }
            if !text.isEmpty && !qa {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.caption).foregroundStyle(.secondary)
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(SpaceTheme.border(scheme), lineWidth: 0.8))
    }
}

// MARK: - Adaptive Scroll (normal ScrollView at runtime, flat layout in headless QA)

private struct SpaceQARenderKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var spaceQARender: Bool {
        get { self[SpaceQARenderKey.self] }
        set { self[SpaceQARenderKey.self] = newValue }
    }
}

struct SpaceScroll<Content: View>: View {
    @Environment(\.spaceQARender) private var qa
    @ViewBuilder var content: () -> Content
    var body: some View {
        if qa { content().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top) }
        else { ScrollView { content() } }
    }
}
