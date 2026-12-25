import AppKit
import CoreText
import Foundation

// Generates assets/github-social-preview.png (1280x640, GitHub OpenGraph standard)
// Usage: swift assets/generate_social_preview.swift assets

let args = CommandLine.arguments
let assetsDir = args.count > 1 ? args[1] : "assets"
let outPath = (assetsDir as NSString).appendingPathComponent("github-social-preview.png")
let appIconPath = (assetsDir as NSString).appendingPathComponent("AppIcon-1024.png")
let sammlyIconPath = (assetsDir as NSString).appendingPathComponent("sammly-icon.png")

let width = 1280
let height = 640

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: width,
    pixelsHigh: height,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
), let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
    fputs("Failed to create bitmap context\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = ctx
let cg = ctx.cgContext

// Flip-friendly helper (origin at bottom-left in AppKit)
let W = CGFloat(width)
let H = CGFloat(height)

func color(_ hex: UInt32, alpha: CGFloat = 1.0) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
        green: CGFloat((hex >> 8) & 0xFF) / 255.0,
        blue: CGFloat(hex & 0xFF) / 255.0,
        alpha: alpha
    )
}

func bestFont(size: CGFloat, weight: NSFont.Weight, arabic: Bool = false) -> NSFont {
    if arabic {
        let candidates = weight == .bold || weight == .semibold
            ? ["GeezaPro-Bold", "SFArabic-Bold", "DamascusBold", "Arial-BoldMT"]
            : ["GeezaPro", "SFArabic-Regular", "Damascus", "ArialMT"]
        for name in candidates {
            if let f = NSFont(name: name, size: size) { return f }
        }
    }
    return NSFont.systemFont(ofSize: size, weight: weight)
}

func drawText(_ text: String, at rect: NSRect, font: NSFont, color: NSColor, align: NSTextAlignment = .left, rtl: Bool = false, lineSpacing: CGFloat = 0) {
    let para = NSMutableParagraphStyle()
    para.alignment = align
    para.lineSpacing = lineSpacing
    para.baseWritingDirection = rtl ? .rightToLeft : .leftToRight
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: para,
    ]
    NSAttributedString(string: text, attributes: attrs).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
}

func drawGradientText(_ text: String, x: CGFloat, y: CGFloat, font: NSFont, colors: [NSColor]) {
    let attr = NSAttributedString(string: text, attributes: [.font: font])
    let line = CTLineCreateWithAttributedString(attr)
    var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
    let textW = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
    let textH = ascent + descent

    cg.saveGState()
    let path = CGMutablePath()
    let runs = CTLineGetGlyphRuns(line) as! [CTRun]
    for run in runs {
        let runFont = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
        let count = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: count)
        var positions = [CGPoint](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRangeMake(0, count), &glyphs)
        CTRunGetPositions(run, CFRangeMake(0, count), &positions)
        for i in 0..<count {
            if let gPath = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) {
                let t = CGAffineTransform(translationX: x + positions[i].x, y: y + positions[i].y)
                path.addPath(gPath, transform: t)
            }
        }
    }
    cg.addPath(path)
    cg.clip()
    let grad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: colors.map { $0.cgColor } as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawLinearGradient(
        grad,
        start: CGPoint(x: x, y: y + textH * 0.5),
        end: CGPoint(x: x + textW, y: y + textH * 0.5),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    cg.restoreGState()
}

// 1. Background deep navy-teal gradient (matching Sammly Space + Sammly KeySwitch)
let bgGrad = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [
        color(0x06131F).cgColor,
        color(0x0A2233).cgColor,
        color(0x071C2B).cgColor,
    ] as CFArray,
    locations: [0.0, 0.52, 1.0]
)!
cg.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: H), end: CGPoint(x: W, y: 0), options: [])

// Soft ambient glows
func drawRadialGlow(center: CGPoint, radius: CGFloat, hex: UInt32, alpha: CGFloat) {
    let g = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [color(hex, alpha: alpha).cgColor, color(hex, alpha: 0).cgColor] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
}

drawRadialGlow(center: CGPoint(x: 985, y: 345), radius: 390, hex: 0x0EA5E9, alpha: 0.28)
drawRadialGlow(center: CGPoint(x: 930, y: 230), radius: 260, hex: 0x10B981, alpha: 0.14)
drawRadialGlow(center: CGPoint(x: 190, y: 500), radius: 360, hex: 0x0284C7, alpha: 0.16)
drawRadialGlow(center: CGPoint(x: 220, y: 90), radius: 300, hex: 0x06B6D4, alpha: 0.08)

// Subtle sweeping orbital rings behind composition (echoing APFS storage ring)
cg.saveGState()
cg.setLineCap(.round)
let ringCenter = CGPoint(x: 970, y: 356)
for (r, lw, hex, a) in [
    (CGFloat(260), CGFloat(22), UInt32(0x38BDF8), CGFloat(0.06)),
    (CGFloat(355), CGFloat(30), UInt32(0x0EA5E9), CGFloat(0.05)),
    (CGFloat(470), CGFloat(2),  UInt32(0x38BDF8), CGFloat(0.08)),
    (CGFloat(600), CGFloat(2),  UInt32(0x10B981), CGFloat(0.05)),
] {
    cg.setStrokeColor(color(hex, alpha: a).cgColor)
    cg.setLineWidth(lw)
    cg.addArc(center: ringCenter, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    cg.strokePath()
}
// Bottom-left sweeping decorative arc matching KeySwitch
cg.setStrokeColor(color(0x0EA5E9, alpha: 0.09).cgColor)
cg.setLineWidth(38)
cg.addArc(center: CGPoint(x: 310, y: -240), radius: 375, startAngle: 0.45, endAngle: 2.35, clockwise: false)
cg.strokePath()
cg.restoreGState()

// Subtle dot grid accent (top-center faint)
cg.saveGState()
cg.setFillColor(color(0x94A3B8, alpha: 0.06).cgColor)
for gx in stride(from: 420, through: 780, by: 28) {
    for gy in stride(from: 100, through: 560, by: 28) {
        cg.fillEllipse(in: CGRect(x: CGFloat(gx), y: CGFloat(gy), width: 2.2, height: 2.2))
    }
}
cg.restoreGState()

// 2. Top-left white brand pill (matching Sammly-KeySwitch!)
let pillRect = NSRect(x: 56, y: 520, width: 288, height: 68)
let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: 16, yRadius: 16)
cg.saveGState()
cg.setShadow(offset: CGSize(width: 0, height: -8), blur: 24, color: NSColor.black.withAlphaComponent(0.32).cgColor)
color(0xFFFFFF, alpha: 0.98).setFill()
pillPath.fill()
cg.restoreGState()

if let brandImg = NSImage(contentsOfFile: sammlyIconPath) {
    brandImg.draw(in: NSRect(x: 70, y: 530, width: 48, height: 48))
}
drawText("Sammly", at: NSRect(x: 130, y: 547, width: 200, height: 28), font: bestFont(size: 24, weight: .bold), color: color(0x0F172A))
drawText("FREE OPEN-SOURCE TOOLS", at: NSRect(x: 130, y: 530, width: 206, height: 18), font: bestFont(size: 11.5, weight: .semibold), color: color(0x475569))

// Top-right metadata
drawText("sammly.com  /  v3.0.0-beta.2", at: NSRect(x: 840, y: 548, width: 384, height: 24), font: bestFont(size: 17, weight: .semibold), color: color(0xE2E8F0, alpha: 0.88), align: .right)

// 3. Left hero typography
drawText("Sammly", at: NSRect(x: 56, y: 404, width: 520, height: 86), font: bestFont(size: 74, weight: .heavy), color: color(0xFFFFFF))
drawGradientText("Space", x: 56, y: 332, font: bestFont(size: 78, weight: .heavy), colors: [color(0x38BDF8), color(0x2DD4BF)])

// Arabic tag pill inline next to "Sammly" or crisp bilingual subtitle below
drawText("اعرف مساحتك بتروح فين.", at: NSRect(x: 56, y: 266, width: 560, height: 46), font: bestFont(size: 32, weight: .bold, arabic: true), color: color(0xF8FAFC), align: .left, rtl: true)
drawText("Know where your space goes. Local-only macOS storage intelligence.", at: NSRect(x: 56, y: 230, width: 610, height: 30), font: bestFont(size: 19, weight: .regular), color: color(0xCBD5E1, alpha: 0.92))

// 4. Visual APFS Storage Strip Card (echoes the white card motif from KeySwitch!)
let stripRect = NSRect(x: 56, y: 148, width: 600, height: 64)
let stripPath = NSBezierPath(roundedRect: stripRect, xRadius: 14, yRadius: 14)
cg.saveGState()
color(0x0D1F30, alpha: 0.88).setFill()
stripPath.fill()
color(0x38BDF8, alpha: 0.25).setStroke()
stripPath.lineWidth = 1.2
stripPath.stroke()
cg.restoreGState()

// Segmented APFS bar inside card
let barX: CGFloat = 76
let barY: CGFloat = 182
let barW: CGFloat = 560
let barH: CGFloat = 14
let segments: [(CGFloat, UInt32)] = [
    (0.58, 0x2563EB), // Data volume (Blue)
    (0.08, 0x64748B), // System (Slate)
    (0.05, 0xF59E0B), // APFS Overhead (Amber)
    (0.29, 0x10B981), // Free (Emerald)
]
var curX = barX
let segGap: CGFloat = 5
let totalGap = segGap * CGFloat(segments.count - 1)
for (frac, hex) in segments {
    let sw = (barW - totalGap) * frac
    let sp = NSBezierPath(roundedRect: NSRect(x: curX, y: barY, width: sw, height: barH), xRadius: 5, yRadius: 5)
    color(hex).setFill()
    sp.fill()
    curX += sw + segGap
}

// Micro legend dots inside card
let legends: [(String, UInt32, CGFloat)] = [
    ("APFS Accounting", 0x2563EB, 76),
    ("System", 0x64748B, 224),
    ("Overhead", 0xF59E0B, 314),
    ("Space Growth & Free", 0x10B981, 422),
]
for (lbl, hex, lx) in legends {
    color(hex).setFill()
    NSBezierPath(ovalIn: NSRect(x: lx, y: 159, width: 9, height: 9)).fill()
    drawText(lbl, at: NSRect(x: lx + 15, y: 154, width: 170, height: 18), font: bestFont(size: 13.5, weight: .medium), color: color(0xCBD5E1))
}

// 5. Feature pill chips
let chips = ["macOS 14+", "SwiftUI", "100% Local", "Arabic & English", "Zero Auto-Delete"]
var chipX: CGFloat = 56
let chipY: CGFloat = 92
for title in chips {
    let f = bestFont(size: 14.5, weight: .semibold)
    let tw = NSAttributedString(string: title, attributes: [.font: f]).size().width
    let cw = tw + 28
    let cp = NSBezierPath(roundedRect: NSRect(x: chipX, y: chipY, width: cw, height: 34), xRadius: 17, yRadius: 17)
    color(0x132E44, alpha: 0.78).setFill()
    cp.fill()
    color(0x38BDF8, alpha: 0.30).setStroke()
    cp.lineWidth = 1.0
    cp.stroke()
    drawText(title, at: NSRect(x: chipX, y: chipY + 6, width: cw, height: 22), font: f, color: color(0xE2E8F0), align: .center)
    chipX += cw + 10
}

// 6. Right side: Official Sammly Space app icon with soft elevation & subtle glass ring
let iconSize: CGFloat = 356
let iconX: CGFloat = 834
let iconY: CGFloat = 158

// Subtle segmented halo ring around icon
cg.saveGState()
cg.setLineCap(.round)
let hCenter = CGPoint(x: iconX + iconSize / 2, y: iconY + iconSize / 2)
let haloSegments: [(CGFloat, CGFloat, UInt32)] = [
    (0.10, 0.95, 0x0EA5E9),
    (1.12, 2.25, 0x10B981),
    (2.45, 3.30, 0xF59E0B),
    (3.52, 5.95, 0x38BDF8),
]
cg.setLineWidth(4.5)
for (sa, ea, hex) in haloSegments {
    cg.setStrokeColor(color(hex, alpha: 0.42).cgColor)
    cg.addArc(center: hCenter, radius: 202, startAngle: sa, endAngle: ea, clockwise: false)
    cg.strokePath()
}
cg.restoreGState()

if let appImg = NSImage(contentsOfFile: appIconPath) {
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -20), blur: 52, color: NSColor.black.withAlphaComponent(0.55).cgColor)
    appImg.draw(in: NSRect(x: iconX, y: iconY, width: iconSize, height: iconSize))
    cg.restoreGState()
}

// Subtle floating badge below icon: Universal (Apple Silicon & Intel)
let badgeText = "Universal Binary  •  Direct DMG Download"
let badgeFont = bestFont(size: 13.5, weight: .semibold)
let bw: CGFloat = 304
let bx = iconX + (iconSize - bw) / 2
let by: CGFloat = 88
let bp = NSBezierPath(roundedRect: NSRect(x: bx, y: by, width: bw, height: 28), xRadius: 14, yRadius: 14)
color(0x0B2234, alpha: 0.85).setFill()
bp.fill()
color(0x2DD4BF, alpha: 0.35).setStroke()
bp.lineWidth = 1.0
bp.stroke()
drawText(badgeText, at: NSRect(x: bx, y: by + 4, width: bw, height: 19), font: badgeFont, color: color(0xA7F3D0), align: .center)

// 7. Bottom footer hairline + repo & license metadata
cg.saveGState()
cg.setStrokeColor(color(0x94A3B8, alpha: 0.22).cgColor)
cg.setLineWidth(1.0)
cg.move(to: CGPoint(x: 56, y: 60))
cg.addLine(to: CGPoint(x: W - 56, y: 60))
cg.strokePath()
cg.restoreGState()

drawText("SammlyCode / Sammly-Space", at: NSRect(x: 56, y: 24, width: 450, height: 24), font: bestFont(size: 17, weight: .medium), color: color(0xCBD5E1))
drawText("Free & open source  /  Apache-2.0", at: NSRect(x: 820, y: 24, width: 404, height: 24), font: bestFont(size: 17, weight: .medium), color: color(0xCBD5E1), align: .right)

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}
do {
    try png.write(to: URL(fileURLWithPath: outPath))
    print("Generated: \(outPath) (\(png.count) bytes, \(width)x\(height))")
} catch {
    fputs("Failed to write PNG: \(error)\n", stderr)
    exit(1)
}
