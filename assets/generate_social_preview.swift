import AppKit
import CoreText
import Foundation

// Generates assets/github-social-preview.png (1280x640, GitHub OpenGraph standard)
// Uses expressive 3D backdrop (assets/social-preview-bg.jpg), official unmodified icons,
// and Cairo typography across Arabic & English.
// Usage: swift assets/generate_social_preview.swift assets

let args = CommandLine.arguments
let assetsDir = args.count > 1 ? args[1] : "assets"
let outPath = (assetsDir as NSString).appendingPathComponent("github-social-preview.png")
let bgPath = (assetsDir as NSString).appendingPathComponent("social-preview-bg.jpg")
let appIconPath = (assetsDir as NSString).appendingPathComponent("AppIcon-1024.png")
let sammlyIconPath = (assetsDir as NSString).appendingPathComponent("sammly-icon.png")

let width = 1280
let height = 640
let W = CGFloat(width)
let H = CGFloat(height)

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
cg.interpolationQuality = .high

func color(_ hex: UInt32, alpha: CGFloat = 1.0) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
        green: CGFloat((hex >> 8) & 0xFF) / 255.0,
        blue: CGFloat(hex & 0xFF) / 255.0,
        alpha: alpha
    )
}

func cairo(_ weight: String, size: CGFloat) -> NSFont {
    if let f = NSFont(name: "Cairo-\(weight)", size: size) {
        return f
    }
    return NSFont.systemFont(ofSize: size, weight: weight == "Black" || weight == "ExtraBold" ? .heavy : (weight == "Bold" ? .bold : .semibold))
}

func drawText(_ text: String, at rect: NSRect, font: NSFont, color: NSColor, align: NSTextAlignment = .left, rtl: Bool = false) {
    let para = NSMutableParagraphStyle()
    para.alignment = align
    para.baseWritingDirection = rtl ? .rightToLeft : .leftToRight
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: para,
    ]
    NSAttributedString(string: text, attributes: attrs).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
}

func drawSolidTextCT(_ text: String, x: CGFloat, baselineY: CGFloat, font: NSFont, color: NSColor) -> CGFloat {
    let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
    let line = CTLineCreateWithAttributedString(attr)
    cg.saveGState()
    cg.textPosition = CGPoint(x: x, y: baselineY)
    CTLineDraw(line, cg)
    cg.restoreGState()
    return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
}

func drawGradientText(_ text: String, x: CGFloat, baselineY: CGFloat, font: NSFont, colors: [NSColor]) {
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
                let t = CGAffineTransform(translationX: x + positions[i].x, y: baselineY + positions[i].y)
                path.addPath(gPath, transform: t)
            }
        }
    }
    cg.addPath(path)
    cg.clip()
    let grad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: colors.map { $0.cgColor } as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    cg.drawLinearGradient(
        grad,
        start: CGPoint(x: x, y: baselineY + textH * 0.5),
        end: CGPoint(x: x + textW, y: baselineY + textH * 0.5),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    cg.restoreGState()
}

// 1. Expressive 3D backdrop (aspect-fill centered cleanly into 1280x640)
if let bgImg = NSImage(contentsOfFile: bgPath) {
    let imgSize = bgImg.size
    let scale = max(W / imgSize.width, H / imgSize.height)
    let drawW = imgSize.width * scale
    let drawH = imgSize.height * scale
    let drawX = (W - drawW) / 2.0
    let drawY = (H - drawH) / 2.0
    bgImg.draw(in: NSRect(x: drawX, y: drawY, width: drawW, height: drawH), from: .zero, operation: .sourceOver, fraction: 1.0)
} else {
    color(0x05111E).setFill()
    NSRect(x: 0, y: 0, width: W, height: H).fill()
}

// Subtle left readability vignette (keeps left crisp for Cairo text, right untouched and vivid)
let vignetteGrad = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [
        color(0x040D1A, alpha: 0.72).cgColor,
        color(0x051323, alpha: 0.42).cgColor,
        color(0x051323, alpha: 0.0).cgColor,
    ] as CFArray,
    locations: [0.0, 0.42, 0.68]
)!
cg.drawLinearGradient(vignetteGrad, start: CGPoint(x: 0, y: H * 0.5), end: CGPoint(x: W, y: H * 0.5), options: [])

// Subtle bottom footer fade for ultra-clean footer legibility
let botGrad = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [color(0x030B15, alpha: 0.75).cgColor, color(0x030B15, alpha: 0.0).cgColor] as CFArray,
    locations: [0.0, 1.0]
)!
cg.drawLinearGradient(botGrad, start: CGPoint(x: W * 0.5, y: 0), end: CGPoint(x: W * 0.5, y: 120), options: [])

// 2. Official Sammly Space circular emblem centered seamlessly inside the 3D frosted glass disc
let discCenterX: CGFloat = 954
let discCenterY: CGFloat = 323
let orbSize: CGFloat = 240

// Soft inner glow under orb
let orbGlow = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [color(0x0EA5E9, alpha: 0.45).cgColor, color(0x0EA5E9, alpha: 0.0).cgColor] as CFArray,
    locations: [0.0, 1.0]
)!
cg.drawRadialGradient(
    orbGlow,
    startCenter: CGPoint(x: discCenterX, y: discCenterY), startRadius: 40,
    endCenter: CGPoint(x: discCenterX, y: discCenterY), endRadius: 185,
    options: []
)

if let appImg = NSImage(contentsOfFile: appIconPath) {
    let orbRect = NSRect(x: discCenterX - orbSize / 2, y: discCenterY - orbSize / 2, width: orbSize, height: orbSize)
    // Zoom slightly inside AppIcon-1024 to crop only the dark square corners and keep the full APFS ring + Sammly emblem
    let srcCrop = NSRect(x: appImg.size.width * 0.085, y: appImg.size.height * 0.085, width: appImg.size.width * 0.83, height: appImg.size.height * 0.83)

    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -10), blur: 32, color: NSColor.black.withAlphaComponent(0.60).cgColor)
    let circlePath = NSBezierPath(ovalIn: orbRect)
    circlePath.addClip()
    appImg.draw(in: orbRect, from: srcCrop, operation: .sourceOver, fraction: 1.0)
    cg.restoreGState()

    // Crisp luminous glass rim matching the 3D disc
    let rimPath = NSBezierPath(ovalIn: orbRect.insetBy(dx: 0.75, dy: 0.75))
    rimPath.lineWidth = 2.0
    color(0xE0F2FE, alpha: 0.55).setStroke()
    rimPath.stroke()
}

// 3. Top-left white Sammly brand pill (Cairo typography, matching KeySwitch family!)
let pillRect = NSRect(x: 56, y: 522, width: 256, height: 64)
let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: 16, yRadius: 16)
cg.saveGState()
cg.setShadow(offset: CGSize(width: 0, height: -8), blur: 24, color: NSColor.black.withAlphaComponent(0.35).cgColor)
color(0xFFFFFF, alpha: 0.97).setFill()
pillPath.fill()
cg.restoreGState()

if let brandImg = NSImage(contentsOfFile: sammlyIconPath) {
    brandImg.draw(in: NSRect(x: 68, y: 530, width: 48, height: 48))
}
drawText("Sammly", at: NSRect(x: 126, y: 549, width: 175, height: 32), font: cairo("Black", size: 22), color: color(0x0F172A))
drawText("أدوات مجانية مفتوحة المصدر", at: NSRect(x: 126, y: 526, width: 178, height: 22), font: cairo("Bold", size: 12.2), color: color(0x334155), align: .left, rtl: true)

// Top-right version pill (subtle glass)
let verRect = NSRect(x: 988, y: 536, width: 236, height: 36)
let verPath = NSBezierPath(roundedRect: verRect, xRadius: 18, yRadius: 18)
color(0x071828, alpha: 0.68).setFill()
verPath.fill()
color(0x38BDF8, alpha: 0.30).setStroke()
verPath.lineWidth = 1.0
verPath.stroke()
drawText("sammly.com  •  v3.0.0-beta.2", at: NSRect(x: 988, y: 538, width: 236, height: 26), font: cairo("SemiBold", size: 14), color: color(0xE2E8F0, alpha: 0.92), align: .center)

// 4. Main Hero Typography (Cairo Black / ExtraBold / SemiBold — expressive, balanced, crystal clear!)
// Subtle eyebrow tag
let eyeRect = NSRect(x: 56, y: 458, width: 222, height: 32)
let eyePath = NSBezierPath(roundedRect: eyeRect, xRadius: 16, yRadius: 16)
color(0x0EA5E9, alpha: 0.16).setFill()
eyePath.fill()
color(0x38BDF8, alpha: 0.40).setStroke()
eyePath.lineWidth = 1.0
eyePath.stroke()
drawText("تطبيق macOS أصلي ومجاني", at: NSRect(x: 56, y: 459, width: 222, height: 26), font: cairo("Bold", size: 13.5), color: color(0x7DD3FC), align: .center, rtl: true)

// Big brand wordmark: Sammly Space (Cairo Black — exact shared CoreText baseline, zero clipping!)
let wordmarkFont = cairo("Black", size: 74)
let wordmarkBaseline: CGFloat = 368
let sammlyW = drawSolidTextCT("Sammly ", x: 56, baselineY: wordmarkBaseline, font: wordmarkFont, color: color(0xFFFFFF))
drawGradientText("Space", x: 56 + sammlyW, baselineY: wordmarkBaseline, font: wordmarkFont, colors: [color(0x38BDF8), color(0x2DD4BF), color(0x34D399)])

// Expressive Arabic headline (Cairo ExtraBold)
drawText("اعرف مساحتك بتروح فين.", at: NSRect(x: 56, y: 278, width: 610, height: 74), font: cairo("ExtraBold", size: 46), color: color(0xF8FAFC), align: .left, rtl: true)

// Concise Arabic subtitle (Cairo SemiBold)
drawText("تحليل ذكي لمساحة الماك بخصوصية كاملة وبدون حذف تلقائي.", at: NSRect(x: 56, y: 236, width: 600, height: 38), font: cairo("SemiBold", size: 20.5), color: color(0xCBD5E1, alpha: 0.94), align: .left, rtl: true)

// 5. Three sleek frosted-glass feature pills (concise, visual, Cairo Bold)
struct FeaturePill {
    let text: String
    let dotHex: UInt32
    let borderHex: UInt32
}

let features: [FeaturePill] = [
    FeaturePill(text: "تحليل APFS دقيق", dotHex: 0x0A84FF, borderHex: 0x38BDF8),
    FeaturePill(text: "تتبع نمو المساحة", dotHex: 0x10B981, borderHex: 0x34D399),
    FeaturePill(text: "محلي 100% بدون نت", dotHex: 0xF59E0B, borderHex: 0xFBBF24),
]

var fx: CGFloat = 56
let fy: CGFloat = 152
let fh: CGFloat = 46
for item in features {
    let f = cairo("Bold", size: 16.5)
    let tw = NSAttributedString(string: item.text, attributes: [.font: f]).size().width
    let fw = tw + 48
    let fr = NSRect(x: fx, y: fy, width: fw, height: fh)
    let fp = NSBezierPath(roundedRect: fr, xRadius: 14, yRadius: 14)

    cg.saveGState()
    color(0x0A1F33, alpha: 0.72).setFill()
    fp.fill()
    color(item.borderHex, alpha: 0.38).setStroke()
    fp.lineWidth = 1.2
    fp.stroke()
    cg.restoreGState()

    // Glowing dot on right inside Arabic pill
    let dotX = fx + fw - 23
    let dotY = fy + (fh - 10) / 2
    color(item.dotHex, alpha: 0.32).setFill()
    NSBezierPath(ovalIn: NSRect(x: dotX - 4, y: dotY - 4, width: 18, height: 18)).fill()
    color(item.dotHex).setFill()
    NSBezierPath(ovalIn: NSRect(x: dotX, y: dotY, width: 10, height: 10)).fill()

    drawText(item.text, at: NSRect(x: fx + 12, y: fy + 8, width: tw + 8, height: 30), font: f, color: color(0xF1F5F9), align: .center, rtl: true)
    fx += fw + 12
}

// Clean compact metadata strip above footer
drawText("macOS 14+  •  Apple Silicon & Intel  •  SwiftUI  •  عربي & English", at: NSRect(x: 56, y: 92, width: 610, height: 30), font: cairo("SemiBold", size: 16), color: color(0x94A3B8, alpha: 0.96), align: .left, rtl: false)

// 6. Crisp footer divider & repo signature
cg.saveGState()
cg.setStrokeColor(color(0x94A3B8, alpha: 0.22).cgColor)
cg.setLineWidth(1.0)
cg.move(to: CGPoint(x: 56, y: 60))
cg.addLine(to: CGPoint(x: W - 56, y: 60))
cg.strokePath()
cg.restoreGState()

drawText("SammlyCode / Sammly-Space", at: NSRect(x: 56, y: 18, width: 420, height: 32), font: cairo("SemiBold", size: 17), color: color(0xCBD5E1))
drawText("مجاني ومفتوح المصدر  •  Apache-2.0", at: NSRect(x: 840, y: 18, width: 384, height: 32), font: cairo("SemiBold", size: 16.5), color: color(0xCBD5E1), align: .right, rtl: true)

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
