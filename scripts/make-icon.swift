#!/usr/bin/env swift
// Generates the Circularity app icon into an .appiconset folder.
// Usage: swift scripts/make-icon.swift <AppIcon.appiconset>
//
// Design (0.6.1): the website's ring on warm Riso paper, printed in two inks, pink over blue with the
// blue showing at the lower left. The pair is centred together. Below 64 px the blue print would only
// blur, so those sizes get the pink ring alone: a little thicker, its gaps opened, on whole pixels.
import AppKit
import CoreGraphics

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: make-icon.swift <output .appiconset dir>\n".utf8))
    exit(2)
}
let outDir = URL(fileURLWithPath: arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}
let paper: UInt32 = 0xF3EEE4, ink: UInt32 = 0x17140F, pink: UInt32 = 0xFF4FA0, blue: UInt32 = 0x2F5BFF

/// The ring's three arcs in degrees, clockwise from 3 o'clock (y down): the website's and
/// StatusGlyph's `M12 3 A9 9 0 0 1 20.5 9`, `M20.8 13.5 A9 9 0 0 1 12 21`, `M8.5 20.3 A9 9 0 0 1 3.4 9.5`.
let arcs: [(CGFloat, CGFloat)] = [(-90, -19.4), (9.7, 90), (112.9, 196.2)]
/// The same ring with its two narrow gaps opened, so they stay open at 16 px.
let smallArcs: [(CGFloat, CGFloat)] = [(-86, -25), (16, 80), (120, 195)]

func ring(_ ctx: CGContext, _ arcs: [(CGFloat, CGFloat)], center: CGPoint, radius: CGFloat, width: CGFloat, color: UInt32) {
    ctx.setStrokeColor(rgb(color))
    ctx.setLineWidth(width)
    ctx.setLineCap(.round)
    for (from, to) in arcs {
        // Increasing angle in y-down space sweeps visually clockwise.
        ctx.addArc(center: center, radius: radius, startAngle: from * .pi / 180, endAngle: to * .pi / 180, clockwise: false)
        ctx.strokePath()
    }
}

func renderIcon(pixels: Int) -> CGImage {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let s = CGFloat(pixels) / 1024, px = 1 / s // px: one pixel in canvas units
    // Work in a 1024-unit, y-down canvas.
    ctx.translateBy(x: 0, y: CGFloat(pixels))
    ctx.scaleBy(x: s, y: -s)
    ctx.interpolationQuality = .high
    let small = pixels < 64

    // macOS icon grid: an 824-unit tile on the 1024 canvas, on whole pixels when small.
    let inset = small ? (pixels == 16 ? 1 : 3) * px : 100
    let body = CGRect(x: inset, y: inset, width: 1024 - 2 * inset, height: 1024 - 2 * inset)
    let radius = body.width * 185 / 824
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12 * s), blur: 28 * s, color: rgb(0x000000, 0.3))
    ctx.addPath(CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.setFillColor(rgb(paper))
    ctx.fillPath()
    ctx.restoreGState()

    // A faint edge, never thinner than a pixel, so the paper doesn't vanish on white.
    let edge = max(6, px)
    ctx.addPath(CGPath(roundedRect: body.insetBy(dx: edge / 2, dy: edge / 2), cornerWidth: radius - edge / 2,
                       cornerHeight: radius - edge / 2, transform: nil))
    ctx.setStrokeColor(rgb(ink, 0.2))
    ctx.setLineWidth(edge)
    ctx.strokePath()

    let middle = CGPoint(x: 512, y: 512)
    if small {
        ring(ctx, smallArcs, center: middle, radius: body.width * 0.327, width: body.width * 0.132, color: pink)
    } else {
        // Radius 9 and width 3 of the 24-unit glyph, at 29.16 units each. Each ink sits half the misprint
        // from the middle; `nudge` balances the ring's own open side (it reaches a little less far right).
        let g: CGFloat = 29.16, misprint: CGFloat = 17.5, nudge: CGFloat = 2
        ring(ctx, arcs, center: CGPoint(x: middle.x - misprint + nudge, y: middle.y + misprint), radius: 9 * g, width: 3 * g, color: blue)
        ring(ctx, arcs, center: CGPoint(x: middle.x + misprint + nudge, y: middle.y - misprint), radius: 9 * g, width: 3 * g, color: pink)
    }
    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "make-icon", code: 1)
    }
    try data.write(to: url)
}

// macOS app icon slots: (point size, scale).
let slots: [(Int, Int)] = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]
var images: [[String: String]] = []
var rendered: [Int: CGImage] = [:]
for (points, scale) in slots {
    let pixels = points * scale
    let image = rendered[pixels] ?? renderIcon(pixels: pixels)
    rendered[pixels] = image
    let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
    try writePNG(image, to: outDir.appendingPathComponent(name))
    images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: outDir.appendingPathComponent("Contents.json"))
print("Wrote \(slots.count) icon images to \(outDir.path)")
