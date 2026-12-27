import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// An opened image: ImageIO for everything it reads, NSImage for SVG
/// (rendered locally; never fetches external resources) (PLAN.md §3.1).
struct ImageInput {
    let url: URL
    private let source: CGImageSource?
    private let raster: CGImage?
    let index: Int
    let properties: [CFString: Any]

    static func open(_ url: URL) throws -> ImageInput {
        let type = UTType(filenameExtension: url.pathExtension)
        if let type, type.conforms(to: .svg) {
            guard let image = SVGRasterizer.rasterize(url) else { throw JobError.unreadable(url.lastPathComponent) }
            return ImageInput(url: url, source: nil, raster: image, index: 0, properties: [:])
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0 else { throw JobError.unreadable(url.lastPathComponent) }
        let index = CGImageSourceGetPrimaryImageIndex(source)
        let props = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] ?? [:]
        return ImageInput(url: url, source: source, raster: nil, index: index, properties: props)
    }

    var frameCount: Int { source.map(CGImageSourceGetCount) ?? 1 }
    var sourceType: String? { source.flatMap { CGImageSourceGetType($0) as String? } }
    var orientation: Int { properties[kCGImagePropertyOrientation] as? Int ?? 1 }

    /// Pixel size after applying EXIF orientation.
    var uprightSize: CGSize {
        if let raster { return CGSize(width: raster.width, height: raster.height) }
        let w = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let h = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        return (5...8).contains(orientation) ? CGSize(width: h, height: w) : CGSize(width: w, height: h)
    }

    /// The image the right way up, optionally downsampled so its long edge is
    /// at most `maxPixel` (ImageIO decodes straight to that size: no full-size copy).
    func upright(maxPixel: Int? = nil) throws -> CGImage {
        if let raster {
            guard let maxPixel, CGFloat(maxPixel) < max(uprightSize.width, uprightSize.height) else { return raster }
            let s = CGFloat(maxPixel) / max(uprightSize.width, uprightSize.height)
            return try ImageOps.scaled(raster, to: CGSize(width: uprightSize.width * s, height: uprightSize.height * s))
        }
        guard let source else { throw JobError.unreadable(url.lastPathComponent) }
        let longEdge = Int(max(uprightSize.width, uprightSize.height))
        // Full size and already upright: decode directly. The thumbnail API at
        // full size made extra copies (a 100 MP PNG → JPG peaked at 1.2 GB
        // instead of 0.4 GB; docs/PERF-REPORT.md).
        if orientation == 1, maxPixel.map({ $0 >= longEdge }) ?? true {
            guard let image = CGImageSourceCreateImageAtIndex(source, index, [kCGImageSourceShouldCacheImmediately: false] as CFDictionary) else {
                throw JobError.unreadable(url.lastPathComponent)
            }
            return image
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: min(maxPixel ?? longEdge, max(longEdge, 1)),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) else {
            throw JobError.unreadable(url.lastPathComponent)
        }
        return image
    }

    /// `upright`, decoded once into memory, for reading many parts of it: ImageIO's
    /// own image decodes the whole file again for every part that is drawn.
    func decoded(maxPixel: Int) throws -> CGImage {
        let image = try upright(maxPixel: maxPixel)
        guard source != nil, orientation == 1, maxPixel >= Int(max(uprightSize.width, uprightSize.height)) else { return image }
        guard let ctx = ImageOps.canvas(like: image, width: image.width, height: image.height) else { throw JobError.unreadable(url.lastPathComponent) }
        ctx.interpolationQuality = .none
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let copy = ctx.makeImage() else { throw JobError.unreadable(url.lastPathComponent) }
        return copy
    }

    /// A JPEG that keeps colour at full detail (4:4:4, as cameras and photo editors export).
    /// ImageIO keeps that when it saves the picture again, which makes the file bigger.
    var hasFullColourDetail: Bool {
        guard sourceType == UTType.jpeg.identifier, let file = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? file.close() }
        var at: UInt64 = 2
        for _ in 0..<200 { // marker by marker: FF, kind, length
            guard (try? file.seek(toOffset: at)) != nil, let head = try? file.read(upToCount: 13), head.count == 13, head[0] == 0xFF else { return false }
            let kind = head[1]
            if (0xC0...0xCF).contains(kind), kind != 0xC4, kind != 0xC8, kind != 0xCC { return head[9] == 3 && head[11] == 0x11 }
            at += 2 + UInt64(head[2]) << 8 + UInt64(head[3])
        }
        return false
    }

    /// Metadata to carry into the output under `policy`, with orientation reset
    /// (pixels are always written upright).
    func outputProperties(policy: MetadataPolicy) -> [CFString: Any] {
        var props: [CFString: Any] = [:]
        for key in [kCGImagePropertyDPIWidth, kCGImagePropertyDPIHeight] { props[key] = properties[key] }
        if policy != .stripAll {
            for key in [kCGImagePropertyExifDictionary, kCGImagePropertyIPTCDictionary, kCGImagePropertyTIFFDictionary,
                        kCGImagePropertyGPSDictionary] {
                props[key] = properties[key]
            }
            if policy == .stripGPS { props[kCGImagePropertyGPSDictionary] = nil }
            if var tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
                tiff[kCGImagePropertyTIFFOrientation] = 1
                props[kCGImagePropertyTIFFDictionary] = tiff
            }
        }
        props[kCGImagePropertyOrientation] = 1
        return props
    }

    var dpi: CGFloat { CGFloat(properties[kCGImagePropertyDPIWidth] as? Double ?? 72) }

    /// Animated GIF → GIF keeps every frame.
    func copyFrames(to destination: CGImageDestination) -> Bool {
        guard let source else { return false }
        // Keep the file-level loop count (no entry = play once; GIFs usually loop forever).
        let fileProps = CGImageSourceCopyProperties(source, nil) as? [CFString: Any]
        let gif = fileProps?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let loops = gif?[kCGImagePropertyGIFLoopCount] ?? 0
        CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: loops]] as CFDictionary)
        for i in 0..<CGImageSourceGetCount(source) {
            CGImageDestinationAddImageFromSource(destination, source, i, nil)
        }
        return true
    }
}

enum ImageOps {
    static func hasAlpha(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: false
        default: true
        }
    }

    private static func context(width: Int, height: Int) throws -> CGContext {
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw JobError.encodeFailed("a \(width) × \(height) image")
        }
        ctx.interpolationQuality = .high
        return ctx
    }

    /// Transparent pixels onto white, for formats without alpha (JPG, BMP).
    static func flattened(_ image: CGImage) throws -> CGImage {
        let ctx = try context(width: image.width, height: image.height)
        ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let out = ctx.makeImage() else { throw JobError.encodeFailed("the flattened image") }
        return out
    }

    static func scaled(_ image: CGImage, to size: CGSize) throws -> CGImage {
        let w = max(1, Int(size.width.rounded())), h = max(1, Int(size.height.rounded()))
        if w == image.width, h == image.height { return image }
        let ctx = try context(width: w, height: h)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let out = ctx.makeImage() else { throw JobError.encodeFailed("the resized image") }
        return out
    }

    static func typeIdentifier(_ format: OutputFormat) throws -> CFString {
        guard let id = format.imageTypeIdentifier else { throw JobError.unsupported("\(format.displayName) as an image") }
        return id as CFString
    }

    /// An 8-bit bitmap in the image's own colours (sRGB when they aren't RGB).
    static func canvas(like image: CGImage, width: Int, height: Int) -> CGContext? {
        let space = image.colorSpace.flatMap { $0.model == .rgb && $0.supportsOutput ? $0 : nil } ?? CGColorSpace(name: CGColorSpace.sRGB)!
        return CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                         bitmapInfo: (hasAlpha(image) ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)
    }

    static func encodeProperties(_ format: OutputFormat, quality: Double, extra: [CFString: Any]) -> CFDictionary {
        var props = extra
        if format.isLossy { props[kCGImageDestinationLossyCompressionQuality] = quality }
        return props as CFDictionary
    }

    static func write(_ image: CGImage, as format: OutputFormat, quality: Double, properties: [CFString: Any], to url: URL) throws {
        let image = format.supportsAlpha || !hasAlpha(image) ? image : try flattened(image)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, try typeIdentifier(format), 1, nil) else {
            throw JobError.encodeFailed(format.displayName)
        }
        CGImageDestinationAddImage(dest, image, encodeProperties(format, quality: quality, extra: properties))
        guard CGImageDestinationFinalize(dest) else { throw JobError.encodeFailed(format.displayName) }
    }

    static func encode(_ image: CGImage, as format: OutputFormat, quality: Double, properties: [CFString: Any] = [:]) throws -> Data {
        let image = format.supportsAlpha || !hasAlpha(image) ? image : try flattened(image)
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, try typeIdentifier(format), 1, nil) else {
            throw JobError.encodeFailed(format.displayName)
        }
        CGImageDestinationAddImage(dest, image, encodeProperties(format, quality: quality, extra: properties))
        guard CGImageDestinationFinalize(dest) else { throw JobError.encodeFailed(format.displayName) }
        return data as Data
    }

    /// Draws images as PDF pages at their physical size (pixels at their dpi).
    /// Opaque images are embedded as JPEG so the PDF stays small.
    static func writePDF(pages: [(image: CGImage, dpi: CGFloat)], to url: URL) throws {
        guard let ctx = CGContext(url as CFURL, mediaBox: nil, nil) else { throw JobError.encodeFailed("PDF") }
        for page in pages {
            let scale = 72 / max(page.dpi, 1)
            var box = CGRect(x: 0, y: 0, width: CGFloat(page.image.width) * scale, height: CGFloat(page.image.height) * scale)
            ctx.beginPage(mediaBox: &box)
            ctx.draw(pdfEmbeddable(page.image), in: box)
            ctx.endPage()
        }
        ctx.closePDF()
    }

    static func pdfEmbeddable(_ image: CGImage) -> CGImage {
        guard !hasAlpha(image), let data = try? encode(image, as: .jpg, quality: 0.85),
              let provider = CGDataProvider(data: data as CFData),
              let jpeg = CGImage(jpegDataProviderSource: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return image }
        return jpeg
    }
}

/// Image operations; each writes exactly one file into `output` (a staging path).
enum ImageBackend {
    static func convert(_ input: ImageInput, to format: OutputFormat, policy: OutputPolicy, output: URL) throws {
        if format == .pdf {
            try ImageOps.writePDF(pages: [(try input.upright(), input.dpi)], to: output)
            return
        }
        if format == .gif, input.frameCount > 1, input.sourceType == "com.compuserve.gif" {
            guard let dest = CGImageDestinationCreateWithURL(output as CFURL, try ImageOps.typeIdentifier(.gif),
                                                             input.frameCount, nil),
                  input.copyFrames(to: dest), CGImageDestinationFinalize(dest) else { throw JobError.encodeFailed("GIF") }
            return
        }
        try ImageOps.write(try input.upright(), as: format, quality: policy.quality(for: format),
                           properties: input.outputProperties(policy: policy.metadata), to: output)
    }

    static func resize(_ input: ImageInput, spec: ResizeSpec, format: OutputFormat, policy: OutputPolicy, output: URL) throws {
        let source = input.uprightSize
        let target = ResizeMath.targetSize(source: source, spec: spec)
        let downscale = target.width <= source.width && target.height <= source.height
        // Decode straight at (about) the target size when shrinking. The decode
        // keeps the aspect, so size it for the axis that needs the most pixels
        // (a stretch to another ratio would otherwise upscale the other axis).
        let k = max(target.width / max(1, source.width), target.height / max(1, source.height))
        let decodeEdge = Int((max(source.width, source.height) * k).rounded(.up))
        var image = try input.upright(maxPixel: downscale ? decodeEdge : nil)
        image = try ImageOps.scaled(image, to: target)
        try ImageOps.write(image, as: format, quality: policy.quality(for: format),
                           properties: input.outputProperties(policy: policy.metadata), to: output)
    }

    static func crop(_ input: ImageInput, rect: CGRect, format: OutputFormat, policy: OutputPolicy, output: URL) throws {
        let image = try input.upright()
        let r = rect.standardized.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        let pixels = CGRect(x: (r.minX * CGFloat(image.width)).rounded(), y: (r.minY * CGFloat(image.height)).rounded(),
                            width: max(1, (r.width * CGFloat(image.width)).rounded()),
                            height: max(1, (r.height * CGFloat(image.height)).rounded()))
        guard !r.isEmpty, let cropped = image.cropping(to: pixels) else { throw JobError.encodeFailed("the crop") }
        try ImageOps.write(cropped, as: format, quality: policy.quality(for: format),
                           properties: input.outputProperties(policy: policy.metadata), to: output)
    }

    enum CompressOutcome: Equatable {
        /// Written; `shrunkTo` is set when the image had to be made smaller to fit.
        case written(shrunkTo: CGSize?)
        case notSmaller
        case alreadyUnderTarget
    }

    static func compress(_ input: ImageInput, _ compression: ImageCompression, format: OutputFormat, policy: OutputPolicy,
                         originalBytes: Int64, output: URL, progress: (Double) -> Void) throws -> CompressOutcome {
        let props = input.outputProperties(policy: policy.metadata)
        switch compression {
        case let .quality(q):
            let data = try ImageOps.encode(try input.upright(), as: format, quality: q, properties: props)
            guard Int64(data.count) < originalBytes else { return .notSmaller }
            try data.write(to: output)
            return .written(shrunkTo: nil)
        case let .targetBytes(target):
            guard originalBytes > target else { return .alreadyUnderTarget }
            var current = try input.upright()
            var shrunk = false
            for step in 0..<20 {
                try Task.checkCancellation()
                progress(min(0.95, Double(step + 1) / 8))
                if let best = try highestQualityThatFits(current, format: format, target: target, properties: props) {
                    try best.write(to: output)
                    return .written(shrunkTo: shrunk ? CGSize(width: current.width, height: current.height) : nil)
                }
                // Even the lowest quality is too big: shrink by the factor the
                // bytes suggest (bytes scale with pixel count), then try again.
                let floorBytes = try ImageOps.encode(current, as: format, quality: minimumQuality, properties: props).count
                let factor = min(0.85, max(0.2, (Double(target) / Double(max(1, floorBytes))).squareRoot() * 0.92))
                let next = CGSize(width: (CGFloat(current.width) * factor).rounded(), height: (CGFloat(current.height) * factor).rounded())
                guard max(next.width, next.height) >= 16 else { break }
                current = try ImageOps.scaled(current, to: next)
                shrunk = true
            }
            throw JobError.targetUnreachable(target)
        }
    }

    static let minimumQuality = 0.3

    /// Binary search over encoder quality (≤ 8 encodes); nil if even the minimum is too big.
    static func highestQualityThatFits(_ image: CGImage, format: OutputFormat, target: Int64,
                                       properties: [CFString: Any]) throws -> Data? {
        let top = try ImageOps.encode(image, as: format, quality: 0.95, properties: properties)
        if top.count <= target { return top }
        let floor = try ImageOps.encode(image, as: format, quality: minimumQuality, properties: properties)
        guard floor.count <= target else { return nil }
        var low = minimumQuality, high = 0.95, best = floor
        for _ in 0..<6 {
            try Task.checkCancellation()
            let mid = (low + high) / 2
            let data = try ImageOps.encode(image, as: format, quality: mid, properties: properties)
            if data.count <= target { best = data; low = mid } else { high = mid }
        }
        return best
    }

    /// Compressing a lossless file means re-encoding it in a lossy format.
    static func compressedFormat(for source: OutputFormat?, hasAlpha: Bool, support: FormatSupport) -> OutputFormat {
        if let source, source.isLossy, support.canWrite(source) { return source }
        if hasAlpha, support.canWrite(.heic) { return .heic }
        return .jpg
    }
}

/// SVG → bitmap with AppKit's own renderer (no network). Small icons are scaled
/// up to 1024 px on the long edge; everything is capped at 4096 px.
enum SVGRasterizer {
    static func rasterize(_ url: URL) -> CGImage? {
        let work = {
            guard let image = NSImage(contentsOf: url), image.size.width > 0, image.size.height > 0 else { return nil as CGImage? }
            let long = max(image.size.width, image.size.height)
            let targetLong = min(max(long, 1024), 4096)
            let s = targetLong / long
            let w = Int((image.size.width * s).rounded()), h = Int((image.size.height * s).rounded())
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            image.draw(in: CGRect(x: 0, y: 0, width: w, height: h))
            NSGraphicsContext.restoreGraphicsState()
            return ctx.makeImage()
        }
        if Thread.isMainThread { return work() }
        return DispatchQueue.main.sync(execute: work)
    }
}
