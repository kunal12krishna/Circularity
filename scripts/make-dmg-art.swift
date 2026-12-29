#!/usr/bin/env swift
// Draws the DMG window background in the Halo look (graphite, riso pink accent):
// background.png (660 × 500) and background@2x.png. Usage:
//   swift scripts/make-dmg-art.swift <output dir>
// Layout matches scripts/dmg.sh: app icon at (180, 200), Applications at (480, 200).
import AppKit
import CoreGraphics
import CoreText

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: make-dmg-art.swift <output dir>\n".utf8))
    exit(2)
}
let outDir = URL(fileURLWithPath: arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let width: CGFloat = 660, height: CGFloat = 500 // the title bar, and Finder's path bar if it's on, hide the bottom 60 pt
let neon = rgb(0xFF4FA0) // the default accent (Riso)

/// Draws text with its baseline-left at (x, y) in the y-down canvas.
func text(_ ctx: CGContext, _ string: String, x: CGFloat, y: CGFloat, size: CGFloat, weight: NSFont.Weight,
          color: CGColor, mono: Bool = false, kern: CGFloat = 0, centered: Bool = false) {
    let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    let attributed = NSAttributedString(string: string, attributes: [
        .font: font, .foregroundColor: NSColor(cgColor: color) ?? .white, .kern: kern,
    ])
    let line = CTLineCreateWithAttributedString(attributed)
    let w = CTLineGetTypographicBounds(line, nil, nil, nil)
    ctx.saveGState()
    ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    ctx.textPosition = CGPoint(x: centered ? x - CGFloat(w) / 2 : x, y: y)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

/// One line where **words** are bold and white and the rest is `color`, from (x, y).
func richText(_ ctx: CGContext, _ string: String, x: CGFloat, y: CGFloat, size: CGFloat, color: CGColor) {
    var x = x
    for (i, part) in string.components(separatedBy: "**").enumerated() where !part.isEmpty {
        let font = NSFont.systemFont(ofSize: size, weight: i % 2 == 1 ? .bold : .medium)
        text(ctx, part, x: x, y: y, size: size, weight: i % 2 == 1 ? .bold : .medium, color: i % 2 == 1 ? rgb(0xFFFFFF) : color)
        x += NSAttributedString(string: part, attributes: [.font: font, .kern: 0]).size().width
    }
}

func render(scale: CGFloat) -> CGImage {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: Int(width * scale), height: Int(height * scale), bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: height * scale)
    ctx.scaleBy(x: scale, y: -scale) // y-down, points
    ctx.setShouldSmoothFonts(false)

    // Graphite with a soft glow behind each icon.
    ctx.setFillColor(rgb(0x0D0F14))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    for x in [180.0, 480.0] as [CGFloat] {
        let glow = CGGradient(colorsSpace: space, colors: [rgb(0x1E222B), rgb(0x0D0F14, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: x, y: 196), startRadius: 0,
                               endCenter: CGPoint(x: x, y: 196), endRadius: 130, options: [])
    }
    // Halo-style hairline ring segments around the app.
    ctx.setStrokeColor(neon.copy(alpha: 0.28)!)
    ctx.setLineWidth(1)
    ctx.setLineCap(.round)
    for i in 0..<6 {
        let mid = CGFloat(i) * 60 - 90
        let start = (mid - 26) * .pi / 180, end = (mid + 26) * .pi / 180
        ctx.addArc(center: CGPoint(x: 180, y: 196), radius: 92, startAngle: start, endAngle: end, clockwise: false)
        ctx.strokePath()
    }

    // Finder writes the icons' names in black on a picture background: a light pill keeps them readable.
    ctx.setFillColor(rgb(0xD3D7DF))
    for x in [180.0, 480.0] as [CGFloat] {
        ctx.addPath(CGPath(roundedRect: CGRect(x: x - 48, y: 263.5, width: 96, height: 21), cornerWidth: 10.5, cornerHeight: 10.5, transform: nil))
    }
    ctx.fillPath()

    // Title.
    text(ctx, "CIRCULARITY", x: 40, y: 58, size: 22, weight: .heavy, color: neon, mono: true, kern: 2.2)
    text(ctx, "Drag files. Tap Shift. Convert.", x: 40, y: 82, size: 13, weight: .semibold, color: rgb(0x9097A6))

    // Arrow from the app to Applications.
    ctx.setStrokeColor(neon)
    ctx.setLineWidth(3)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: 268, y: 196))
    ctx.addLine(to: CGPoint(x: 390, y: 196))
    ctx.strokePath()
    ctx.move(to: CGPoint(x: 378, y: 184))
    ctx.addLine(to: CGPoint(x: 392, y: 196))
    ctx.addLine(to: CGPoint(x: 378, y: 208))
    ctx.strokePath()
    text(ctx, "DRAG TO INSTALL", x: 330, y: 176, size: 10, weight: .bold, color: rgb(0x9097A6), mono: true, kern: 1, centered: true)

    // First-launch steps, the same words as the website and README (until the app is notarized).
    ctx.setFillColor(rgb(0x1A1D24))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 40, y: 298, width: 580, height: 130), cornerWidth: 10, cornerHeight: 10, transform: nil))
    ctx.fillPath()
    text(ctx, "macOS will show a warning, because Circularity isn't notarized by Apple yet.", x: 58, y: 321,
         size: 13, weight: .bold, color: rgb(0xFFFFFF))
    for (i, step) in ["Open Circularity. When macOS warns you, click **Done**, not **Move to Trash**.",
                      "Open **System Settings → Privacy & Security** and scroll down.",
                      "Click **Open Anyway**. macOS asks you to confirm, then Circularity opens."].enumerated() {
        let y = 344 + CGFloat(i) * 20
        text(ctx, "\(i + 1)", x: 58, y: y, size: 12, weight: .bold, color: neon, mono: true)
        richText(ctx, step, x: 74, y: y, size: 12.5, color: rgb(0xD3D7DF))
    }
    richText(ctx, "**On macOS 13 or 14:** right-click Circularity in Applications, choose **Open**, then **Open** again.",
             x: 58, y: 411, size: 11.5, color: rgb(0xA9AFBC))
    return ctx.makeImage()!
}

for (scale, name) in [(1.0, "background.png"), (2.0, "background@2x.png")] as [(CGFloat, String)] {
    let image = render(scale: scale)
    let rep = NSBitmapImageRep(cgImage: image)
    rep.size = NSSize(width: width, height: height)
    let url = outDir.appendingPathComponent(name)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    print(url.path)
}
