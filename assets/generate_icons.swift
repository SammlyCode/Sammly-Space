import AppKit
import CoreGraphics
import Foundation

// Generates Sammly Space macOS icon assets built around the official circular Sammly emblem
// framed by a segmented APFS storage capacity ring.
// Usage: swift generate_icons.swift <assets-dir>

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let fm = FileManager.default
try? fm.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let emblemPath = "\(outDir)/sammly-icon.png"
guard let emblemImage = NSImage(contentsOfFile: emblemPath) else {
    fputs("ERROR: Missing official circular emblem at \(emblemPath)\n", stderr)
    exit(1)
}
let emblemCG = emblemImage.cgImage(forProposedRect: nil, context: nil, hints: nil)

func drawMasterIcon(size: CGFloat, into ctx: CGContext) {
    let s = size / 1024.0
    ctx.saveGState()
    ctx.scaleBy(x: s, y: s)

    // macOS squircle bounds
    let rect = CGRect(x: 72, y: 72, width: 880, height: 880)
    let squircle = CGPath(roundedRect: rect, cornerWidth: 200, cornerHeight: 200, transform: nil)
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let cs = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1.0), // #0F172A
        CGColor(red: 0.043, green: 0.067, blue: 0.125, alpha: 1.0), // #0B1120
        CGColor(red: 0.039, green: 0.102, blue: 0.184, alpha: 1.0), // #0A1A2F
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 72, y: 952), end: CGPoint(x: 952, y: 72), options: [])
    }

    // Soft cyan ambient halo
    let glowColors = [
        CGColor(red: 0.0, green: 0.596, blue: 0.835, alpha: 0.28),
        CGColor(red: 0.043, green: 0.067, blue: 0.125, alpha: 0.0),
    ] as CFArray
    if let rad = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(rad, startCenter: CGPoint(x: 512, y: 700), startRadius: 10, endCenter: CGPoint(x: 512, y: 700), endRadius: 560, options: [])
    }
    ctx.restoreGState()

    // Hairline squircle rim
    ctx.addPath(squircle)
    ctx.setStrokeColor(CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.24))
    ctx.setLineWidth(4)
    ctx.strokePath()

    let center = CGPoint(x: 512, y: 512)
    let ringR: CGFloat = 326
    let ringW: CGFloat = 46

    // Track ring
    ctx.addArc(center: center, radius: ringR, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.setStrokeColor(CGColor(red: 0.118, green: 0.161, blue: 0.231, alpha: 1.0))
    ctx.setLineWidth(ringW)
    ctx.strokePath()

    // Segment 1: Primary Blue -> Cyan (~50%)
    ctx.saveGState()
    let seg1 = CGMutablePath()
    seg1.addArc(center: center, radius: ringR, startAngle: .pi * 0.5, endAngle: .pi * 0.5 - .pi * 1.02, clockwise: true)
    ctx.addPath(seg1.copy(strokingWithWidth: ringW, lineCap: .round, lineJoin: .round, miterLimit: 2))
    ctx.clip()
    let blueCyan = [
        CGColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1.0), // #2563EB
        CGColor(red: 0.024, green: 0.714, blue: 0.831, alpha: 1.0), // #06B6D4
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: blueCyan, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 200, y: 840), end: CGPoint(x: 840, y: 200), options: [])
    }
    ctx.restoreGState()

    // Segment 2: Emerald Free (~18%)
    ctx.saveGState()
    let seg2 = CGMutablePath()
    seg2.addArc(center: center, radius: ringR, startAngle: .pi * 0.5 - .pi * 1.14, endAngle: .pi * 0.5 - .pi * 1.48, clockwise: true)
    ctx.addPath(seg2)
    ctx.setStrokeColor(CGColor(red: 0.063, green: 0.725, blue: 0.506, alpha: 1.0)) // #10B981
    ctx.setLineWidth(ringW)
    ctx.setLineCap(.round)
    ctx.strokePath()
    ctx.restoreGState()

    // Segment 3: Amber Dev/Media (~10%)
    ctx.saveGState()
    let seg3 = CGMutablePath()
    seg3.addArc(center: center, radius: ringR, startAngle: .pi * 0.5 - .pi * 1.60, endAngle: .pi * 0.5 - .pi * 1.79, clockwise: true)
    ctx.addPath(seg3)
    ctx.setStrokeColor(CGColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1.0)) // #F59E0B
    ctx.setLineWidth(ringW)
    ctx.setLineCap(.round)
    ctx.strokePath()
    ctx.restoreGState()

    // Subtle bezel line
    ctx.addArc(center: center, radius: 274, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.setStrokeColor(CGColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.16))
    ctx.setLineWidth(3)
    ctx.strokePath()

    // Soft white circular backing plate so official petrol/cyan Sammly logo pops cleanly
    ctx.saveGState()
    ctx.addArc(center: center, radius: 254, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.clip()
    let plateColors = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        CGColor(red: 0.929, green: 0.953, blue: 0.973, alpha: 1.0),
    ] as CFArray
    if let pGrad = CGGradient(colorsSpace: cs, colors: plateColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(pGrad, start: CGPoint(x: 512, y: 766), end: CGPoint(x: 512, y: 258), options: [])
    }
    ctx.restoreGState()

    ctx.addArc(center: center, radius: 254, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.setStrokeColor(CGColor(red: 0.796, green: 0.835, blue: 0.882, alpha: 0.55))
    ctx.setLineWidth(3)
    ctx.strokePath()

    // Draw official circular Sammly emblem centered
    if let cg = emblemCG {
        ctx.saveGState()
        ctx.interpolationQuality = .high
        let emblemRect = CGRect(x: 304, y: 304, width: 416, height: 416)
        ctx.draw(cg, in: emblemRect)
        ctx.restoreGState()
    }

    ctx.restoreGState()
}

func drawMenuBarTemplate(size: CGFloat, into ctx: CGContext) {
    let s = size / 36.0
    ctx.saveGState()
    ctx.scaleBy(x: s, y: s)
    let center = CGPoint(x: 18, y: 18)
    // Clean segmented ring silhouette compatible with light & dark macOS menu bars
    ctx.addArc(center: center, radius: 13.8, startAngle: .pi * 0.62, endAngle: .pi * 2.28, clockwise: false)
    ctx.setStrokeColor(CGColor(gray: 0.0, alpha: 1.0))
    ctx.setLineWidth(3.2)
    ctx.setLineCap(.round)
    ctx.strokePath()
    // Inner emblem-inspired S mark
    if let cg = emblemCG {
        // Mask the official Sammly emblem silhouette in pure template black
        ctx.saveGState()
        let rect = CGRect(x: 8.5, y: 8.5, width: 19, height: 19)
        ctx.clip(to: rect, mask: cg)
        ctx.setFillColor(CGColor(gray: 0.0, alpha: 1.0))
        ctx.fill(rect)
        ctx.restoreGState()
    } else {
        ctx.addArc(center: center, radius: 5.8, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        ctx.setStrokeColor(CGColor(gray: 0.0, alpha: 1.0))
        ctx.setLineWidth(2.4)
        ctx.strokePath()
    }
    ctx.restoreGState()
}

func savePNG(width: Int, height: Int, path: String, draw: (CGContext) -> Void) throws {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else { throw NSError(domain: "icon", code: 1) }
    NSGraphicsContext.saveGraphicsState()
    guard let ng = NSGraphicsContext(bitmapImageRep: rep) else { throw NSError(domain: "icon", code: 2) }
    NSGraphicsContext.current = ng
    ng.cgContext.clear(CGRect(x: 0, y: 0, width: width, height: height))
    draw(ng.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    guard let data = rep.representation(using: .png, properties: [:]) else { throw NSError(domain: "icon", code: 3) }
    try data.write(to: URL(fileURLWithPath: path))
}

try savePNG(width: 1024, height: 1024, path: "\(outDir)/AppIcon-1024.png") { drawMasterIcon(size: 1024, into: $0) }
try savePNG(width: 36, height: 36, path: "\(outDir)/MenuBarTemplate@2x.png") { drawMenuBarTemplate(size: 36, into: $0) }
try savePNG(width: 18, height: 18, path: "\(outDir)/MenuBarTemplate.png") { drawMenuBarTemplate(size: 18, into: $0) }

let iconsetDir = "\(outDir)/AppIcon.iconset"
try? fm.removeItem(atPath: iconsetDir)
try fm.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)
for (name, px) in [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
] {
    try savePNG(width: px, height: px, path: "\(iconsetDir)/\(name)") { drawMasterIcon(size: CGFloat(px), into: $0) }
}
print("Generated Sammly-branded icon assets in \(outDir)")
