import CoreGraphics
import Foundation
import ImageIO

/// Live "about 2.9 MB" estimates for the wheel's centre (PLAN.md §3.3).
/// Only JPEG and PNG are really encoded (full-size patches of the picture, see
/// `sample`, scaled by the pixel ratio). HEIC, AVIF, WebP and GIF are derived from those with ratios
/// measured on photos, and BMP/TIFF are computed: loading the HEIC and AVIF
/// encoders just for a hint cost ~35 MB that stayed for the life of the app
/// (docs/PERF-REPORT.md). The Compress and Resize dialogs still encode for real.
public enum SizeEstimator {
    /// The most pixels read for an estimate. The wheel opens on every drag, so it reads a
    /// photo at about 6 MP (as little memory as before, and closer than 1600 px was); the
    /// Compress and Resize windows read it at full size, which lands within a few per cent.
    public static let wheelPixels = 6_000_000.0, dialogPixels = 50_000_000.0

    /// What gets encoded: all of a small picture, or 160 px patches of a big one at full
    /// size, spread evenly over it. (A shrunken copy was off by −36 % to +70 % on photos:
    /// shrinking changes how much detail each pixel holds. Full-size patches stay within about 12 %.)
    /// They sit on 16 px steps, so a JPEG's own blocks line up as they do in the real file.
    static func sample(_ image: CGImage, side: Int = 1600, tile: Int = 160) -> CGImage? {
        let w = image.width, h = image.height
        guard w * h > side * side, w >= tile, h >= tile else { return image }
        let n = (side / tile) * (side / tile)
        let cols = max(1, min(w / tile, Int((Double(n * w) / Double(h)).squareRoot().rounded())))
        let rows = max(1, min(h / tile, n / cols))
        guard let ctx = ImageOps.canvas(like: image, width: cols * tile, height: rows * tile) else { return nil }
        ctx.interpolationQuality = .none
        func place(_ i: Int, of count: Int, in length: Int) -> Int {
            let middle = Double(length) / Double(count) * (Double(i) + 0.5)
            return min(length - tile, max(0, Int(middle) - tile / 2)) / 16 * 16
        }
        for r in 0..<rows {
            for c in 0..<cols {
                let patch = CGRect(x: place(c, of: cols, in: w), y: place(r, of: rows, in: h), width: tile, height: tile)
                guard let piece = image.cropping(to: patch) else { return nil }
                ctx.draw(piece, in: CGRect(x: c * tile, y: (rows - 1 - r) * tile, width: tile, height: tile))
            }
        }
        return ctx.makeImage()
    }

    /// `piece` encoded as the real file would be.
    private static func encoded(_ piece: CGImage, as format: OutputFormat, quality: Double, fullColour: Bool) -> Int? {
        var piece = piece
        // Through a full-quality JPEG, ImageIO keeps the colour detail as it does for the photo itself.
        if format == .jpg, fullColour, let full = try? ImageOps.encode(piece, as: .jpg, quality: 1),
           let source = CGImageSourceCreateWithData(full as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) { piece = image }
        return (try? ImageOps.encode(piece, as: format, quality: quality))?.count
    }

    /// HEIC's and AVIF's size next to JPEG's, by how busy the picture is (JPEG bits per
    /// pixel): they save the most on smooth pictures. Measured on 14 photos.
    static func ratio(_ format: OutputFormat, jpegBitsPerPixel bits: Double) -> Double? {
        let b = min(8, max(0.2, bits))
        return switch format {
        case .heic: 0.48 * pow(b, 0.17)
        case .avif: 0.31 * pow(b, 0.4)
        default: ratioToJPEG[format]
        }
    }

    /// The upright picture, decoded once, at `scale` of its size and no more than `pixels`.
    private static func decoded(_ input: ImageInput, scale: Double = 1, pixels: Double) -> CGImage? {
        let full = input.uprightSize, count = Double(full.width * full.height)
        guard count > 0 else { return nil }
        let k = min(1, scale, (pixels / count).squareRoot())
        return try? input.decoded(maxPixel: max(1, Int((Double(max(full.width, full.height)) * k).rounded(.up))))
    }

    /// Typical size relative to JPEG at the app's default qualities
    /// (JPG 85, HEIC 80, AVIF 75, WebP 80), measured on photos.
    public static let ratioToJPEG: [OutputFormat: Double] = [.heic: 0.6, .avif: 0.45, .webp: 0.75]

    public static func estimate(_ url: URL, formats: [OutputFormat], support: FormatSupport = .current) -> [OutputFormat: Int64] {
        guard let input = try? ImageInput.open(url),
              let small = autoreleasepool(invoking: { decoded(input, pixels: wheelPixels).flatMap { sample($0) } }) else { return [:] }
        let full = input.uprightSize
        let pixels = Double(full.width * full.height)
        let ratio = pixels / Double(max(1, small.width * small.height))
        let fullColour = input.hasFullColourDetail
        func measured(_ format: OutputFormat) -> Int64? {
            autoreleasepool {
                encoded(small, as: format, quality: OutputPolicy().quality(for: format), fullColour: fullColour).map { Int64(Double($0) * ratio) }
            }
        }
        let needsJPEG = formats.contains { $0 != .png && $0 != .bmp && $0 != .tiff }
        let jpg = needsJPEG ? measured(.jpg) : nil
        // HEIC, AVIF and GIF don't keep a 4:4:4 JPEG's extra colour detail, so theirs builds on an ordinary JPEG.
        let plain = needsJPEG && fullColour
            ? (try? ImageOps.encode(small, as: .jpg, quality: OutputPolicy().quality(for: .jpg))).map { Int64(Double($0.count) * ratio) } : jpg
        let png = formats.contains(.png) || formats.contains(.gif) ? measured(.png) : nil
        let channels = Double(ImageOps.hasAlpha(small) ? 4 : 3)
        var result: [OutputFormat: Int64] = [:]
        for format in formats where format == .pdf || format == .bmp || support.canWrite(format) {
            switch format {
            case .jpg: result[format] = jpg
            case .png: result[format] = png
            case .pdf: result[format] = jpg.map { $0 + 2_000 }
            case .bmp: result[format] = Int64(pixels * 3) + 54
            case .tiff: result[format] = Int64(pixels * channels) + 8_000 // uncompressed
            case .gif:
                // 256 colours: about 1.4–1.9× a JPEG for photos, never more than PNG for flat graphics.
                if let plain, let png { result[format] = min(png, Int64(Double(plain) * 2)) } else { result[format] = png }
            default:
                if let plain, let k = Self.ratio(format, jpegBitsPerPixel: Double(plain) * 8 / pixels) { result[format] = Int64(Double(plain) * k) }
            }
        }
        return result
    }

    public static func describe(_ bytes: Int64) -> String {
        "about " + ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

/// Small, upright thumbnails straight from ImageIO (no QuickLook needed for images).
public enum Thumbnails {
    public static func image(_ url: URL, maxPixel: Int) -> CGImage? {
        try? ImageInput.open(url).upright(maxPixel: maxPixel)
    }
}

extension SizeEstimator {
    /// Estimated size of `url` encoded as `format` at `quality`, optionally
    /// resized to `pixels` (upright). Used by the Compress and Resize dialogs.
    public static func estimate(_ url: URL, format: OutputFormat, quality: Double, pixels: CGSize? = nil) -> Int64? {
        guard let input = try? ImageInput.open(url) else { return nil }
        let full = input.uprightSize
        let target = pixels ?? full
        if format == .bmp { return Int64(target.width * target.height * 3) + 54 }
        // Smaller: measured at the new size. (Enlarging adds no detail, so that stays a rough guide.)
        let scale = full.width > 0 && full.height > 0 ? Double(max(target.width / full.width, target.height / full.height)) : 1
        guard let small = autoreleasepool(invoking: { decoded(input, scale: scale, pixels: dialogPixels).flatMap { sample($0) } }) else { return nil }
        let ratio = Double(target.width * target.height) / Double(max(1, small.width * small.height))
        let encodeAs: OutputFormat = format == .pdf ? .jpg : format
        guard let count = encoded(small, as: encodeAs, quality: quality,
                                  fullColour: target == full && input.hasFullColourDetail) else { return nil } // resizing makes it an ordinary JPEG
        return Int64(Double(count) * ratio)
    }
}

extension Thumbnails {
    /// Pixel size after EXIF orientation, without decoding the image.
    public static func pixelSize(_ url: URL) -> CGSize? {
        guard let input = try? ImageInput.open(url) else { return nil }
        let size = input.uprightSize
        return size.width > 0 ? size : nil
    }

    /// The first page of a PDF and its size in points.
    public static func pdfPage(_ url: URL, maxPixel: CGFloat) -> (image: CGImage, size: CGSize)? {
        guard let doc = try? PDFBackend.open(url), let page = doc.page(at: 1) else { return nil }
        let size = PDFBackend.displaySize(page)
        guard let image = try? PDFBackend.render(page, scale: maxPixel / max(size.width, size.height)) else { return nil }
        return (image, size)
    }

    public static func pdfPageCount(_ url: URL) -> Int {
        (try? PDFBackend.open(url))?.numberOfPages ?? 0
    }
}

extension ConversionEngine {
    /// The format Compress saves an image as (lossless sources become JPG, or
    /// HEIC when they have transparency).
    public static func compressedFormat(for url: URL, support: FormatSupport = .current) -> OutputFormat {
        let input = try? ImageInput.open(url)
        let alpha = (try? input?.upright(maxPixel: 64)).flatMap { $0 }.map(ImageOps.hasAlpha) ?? false
        return ImageBackend.compressedFormat(for: imageFormat(of: type(of: url)), hasAlpha: alpha, support: support)
    }

    /// The format Resize/Crop keep (the source format when it can be written).
    public static func sameFormat(for url: URL, support: FormatSupport = .current) -> OutputFormat {
        if let f = imageFormat(of: type(of: url)), support.canWrite(f) { return f }
        return .png
    }
}
