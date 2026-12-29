#!/usr/bin/env swift
// Draws the DMG window background in the website's Riso colours (paper, ink, pink over blue):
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
// The website's colours (website/index.html, :root).
let paper = rgb(0xF3EEE4), panel = rgb(0xFBF8F2), ink = rgb(0x17140F), muted = rgb(0x645C51)
let pink = rgb(0xFF4FA0), pinkText = rgb(0xC8006A), blue = rgb(0x2F5BFF)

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

/// One line where **words** are bold ink and the rest is `color`, from (x, y).
func richText(_ ctx: CGContext, _ string: String, x: CGFloat, y: CGFloat, size: CGFloat, color: CGColor) {
    var x = x
    for (i, part) in string.components(separatedBy: "**").enumerated() where !part.isEmpty {
        let font = NSFont.systemFont(ofSize: size, weight: i % 2 == 1 ? .bold : .medium)
        text(ctx, part, x: x, y: y, size: size, weight: i % 2 == 1 ? .bold : .medium, color: i % 2 == 1 ? ink : color)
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

    // Paper with the website's faint grid. Finder writes the icons' names in black, which reads well on it.
    ctx.setFillColor(paper)
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    ctx.setStrokeColor(rgb(0x17140F, 0.07))
    ctx.setLineWidth(1)
    for x in stride(from: 22.5, to: width, by: 44) { ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: height)) }
    for y in stride(from: 14.5, to: height, by: 44) { ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: width, y: y)) }
    ctx.strokePath()

    // Title, printed in two inks like the website's headline.
    text(ctx, "Circularity", x: 38.6, y: 57, size: 30, weight: .heavy, color: blue, kern: -0.8)
    text(ctx, "Circularity", x: 40, y: 56, size: 30, weight: .heavy, color: rgb(0xE8127F), kern: -0.8)
    text(ctx, "Drag a file. Tap a key. Done.", x: 41, y: 80, size: 13, weight: .semibold, color: muted)

    // Arrow from the app to Applications, in the same two inks.
    for (color, dx, dy) in [(blue, -1.6, 1.6), (pink, 1.6, -1.6)] as [(CGColor, CGFloat, CGFloat)] {
        ctx.setStrokeColor(color)
        ctx.setLineWidth(7)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.move(to: CGPoint(x: 276 + dx, y: 200 + dy))
        ctx.addLine(to: CGPoint(x: 384 + dx, y: 200 + dy))
        ctx.move(to: CGPoint(x: 366 + dx, y: 182 + dy))
        ctx.addLine(to: CGPoint(x: 384 + dx, y: 200 + dy))
        ctx.addLine(to: CGPoint(x: 366 + dx, y: 218 + dy))
        ctx.strokePath()
    }
    text(ctx, "Drag to install", x: 330, y: 168, size: 13, weight: .bold, color: ink, centered: true)

    // First-launch steps, the same words as the website and README (until the app is notarized),
    // on one of the website's cards: ink outline, hard shadow.
    let card = CGRect(x: 40, y: 298, width: 576, height: 126)
    let shape = CGPath(roundedRect: card, cornerWidth: 14, cornerHeight: 14, transform: nil)
    ctx.setFillColor(ink)
    ctx.addPath(CGPath(roundedRect: card.insetBy(dx: -1, dy: -1).offsetBy(dx: 4, dy: 4), cornerWidth: 15, cornerHeight: 15, transform: nil))
    ctx.fillPath()
    ctx.setFillColor(panel)
    ctx.addPath(shape)
    ctx.fillPath()
    ctx.setStrokeColor(ink)
    ctx.setLineWidth(2)
    ctx.addPath(shape)
    ctx.strokePath()
    text(ctx, "macOS will show a warning, because Circularity isn't notarized by Apple yet.", x: 58, y: 321,
         size: 13, weight: .bold, color: ink)
    for (i, step) in ["Open Circularity. When macOS warns you, click **Done**, not **Move to Trash**.",
                      "Open **System Settings → Privacy & Security** and scroll down.",
                      "Click **Open Anyway**. macOS asks you to confirm, then Circularity opens."].enumerated() {
        let y = 343 + CGFloat(i) * 20
        text(ctx, "\(i + 1)", x: 58, y: y, size: 12.5, weight: .heavy, color: pinkText)
        richText(ctx, step, x: 74, y: y, size: 12.5, color: muted)
    }
    richText(ctx, "**On macOS 13 or 14:** right-click Circularity in Applications, choose **Open**, then **Open** again.",
             x: 58, y: 409, size: 11.5, color: muted)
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
