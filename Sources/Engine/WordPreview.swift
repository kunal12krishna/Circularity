import AppKit
import Foundation

/// Word (DOCX, DOC) → PDF from Quick Look's reading of the document, which keeps
/// its pictures, headings, lists, tables, and header and footer text. textutil,
/// used before, drops every picture and flattens headings; it stays as the way
/// back when Quick Look can't read the file or any of its text is missing.
enum WordPreview {
    /// False when the document should go through textutil instead.
    static func printPDF(_ input: URL, workDir: URL, to output: URL) async throws -> Bool {
        do {
            async let preview = QuickLookExport.render(input, workDir: workDir)
            async let plain = plainText(input, workDir: workDir)
            let folder = try await preview
            let html = try DocumentBackend.read(folder.appendingPathComponent("Preview.html"))
            let words = try await plain
            // Pictures are never worth losing words for.
            guard Double(letters(text(of: html))) >= Double(letters(words)) * 0.99 else { return false }
            let document = input.pathExtension.lowercased() == "docx" ? await Document.read(input, workDir: workDir) : nil
            let paper = page(html, document: document)
            let body = withTables(withPageBreaks(html, document: document), document: document)
            try await HTMLPrinter.printPDF(html: OfficeBackend.printable(OfficeBackend.withFontFallbacks(flowing(body, document: document))), baseDirectory: folder,
                                           workDir: workDir, page: paper.size, margins: paper.margins, to: output)
            return true
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try Task.checkCancellation()
            try? FileManager.default.removeItem(at: output)
            return false
        }
    }

    // MARK: Text

    private static func plainText(_ input: URL, workDir: URL) async throws -> String {
        let txt = workDir.appendingPathComponent("\(UUID().uuidString).txt")
        try await TextUtil.convert(input, to: .txt, output: txt)
        return try DocumentBackend.read(txt)
    }

    /// The words of the page, without its styles, title and tags.
    static func text(of html: String) -> String {
        var s = html
        for pattern in ["(?s)<style.*?</style>", "(?s)<title.*?</title>", "<[^>]+>"] {
            s = s.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        return Table.unescape(s)
    }

    static func letters(_ s: String) -> Int { s.unicodeScalars.reduce(0) { $0 + (CharacterSet.alphanumerics.contains($1) ? 1 : 0) } }

    // MARK: Page breaks

    /// Quick Look leaves a form feed where the document starts a new page. A section's
    /// footer text comes after it; that belongs to the page before.
    static func withPageBreaks(_ html: String, document: Document?) -> String {
        let parts = html.components(separatedBy: "\u{0C}")
        guard parts.count > 1 else { return html }
        let footers = document?.footers ?? []
        let kinds = document.flatMap { $0.breaks.count == parts.count - 1 ? $0.breaks : nil }
        let newPage = #"<span style="display: block; height: 0; break-before: page"></span>"#
        var out = parts[0]
        for (k, part) in parts.dropFirst().enumerated() {
            // A continuous section carries on down the same page.
            if let kinds, !kinds[k] { out += part; continue }
            let last = k == parts.count - 2
            if last, letters(text(of: part)) == 0, part.range(of: "<img", options: .caseInsensitive) == nil { out += part; continue } // no empty last page
            // The rest of the break's own paragraph, then the footer's paragraphs, then the new page.
            guard let close = part.range(of: "</p>") else { out += newPage + part; continue }
            var footer = "", rest = String(part[close.upperBound...])
            if letters(text(of: String(part[..<close.lowerBound]))) == 0 {
                while let p = rest.range(of: #"^\s*(<style.*?</style>\s*)*<p[^>]*>.*?</p>"#, options: .regularExpression),
                      footers.contains(key(text(of: String(rest[p])))) {
                    footer += rest[p]
                    rest.removeSubrange(p)
                }
                out += part[..<close.upperBound] + footer + newPage + rest
            } else {
                out += newPage + part
            }
        }
        return out
    }

    /// Text reduced to its letters, to recognise a paragraph whatever its page number or spacing.
    static func key(_ s: String) -> String { String(String.UnicodeScalarView(s.unicodeScalars.filter { CharacterSet.letters.contains($0) })) }

    // MARK: Tables

    /// Quick Look draws the lines a table has of its own, not the ones its style gives it
    /// (most Word tables), and makes every table as narrow as its text.
    static func withTables(_ html: String, document: Document?) -> String {
        let pieces = html.components(separatedBy: "<table")
        guard pieces.count > 1 else { return html }
        let known = document.flatMap { $0.tables.count == pieces.count - 1 ? $0.tables : nil }
        var out = pieces[0]
        for (k, piece) in pieces.dropFirst().enumerated() {
            guard let end = piece.range(of: ">") else { out += "<table" + piece; continue }
            let ownLines = piece[..<end.lowerBound].contains("border-style")
            // Without the document's own word on it (DOC, or tables in a header), light lines, as before.
            let lines = ownLines ? nil : (known != nil ? known![k].lines : "#BFBFBF")
            let classes = lines.map { _ in "class=\"word-lines\" " } ?? ""
            let style = (lines.map { "--line: \($0); " } ?? "") + (known?[k].width.map { "width: \(Int($0))px; max-width: 100%; " } ?? "")
            var tag = String(piece[..<end.lowerBound])
            if let s = tag.range(of: "style=\"") { tag.replaceSubrange(s, with: "style=\"" + style) } else { tag += " style=\"\(style)\"" }
            out += "<table \(classes)" + tag.trimmingCharacters(in: .whitespaces) + piece[end.lowerBound...]
        }
        return out
    }

    /// What Quick Look leaves out, from the DOCX itself.
    struct Document {
        struct Lines { var lines: String?; var width: CGFloat? }
        var papers: [CGSize] = []
        var tables: [Lines] = []
        var footers: Set<String> = []
        /// Each form feed Quick Look writes, in order: true for a new page, false for a continuous section.
        var breaks: [Bool] = []
        var font: String?, fontSize: Double?

        static func read(_ input: URL, workDir: URL) async -> Document? {
            let dir = workDir.appendingPathComponent("word-\(UUID().uuidString)", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let link = dir.appendingPathComponent("source.docx") // a plain name: unzip reads [ and * as patterns
            guard (try? FileManager.default.createSymbolicLink(at: link, withDestinationURL: input)) != nil else { return nil }
            // unzip reports missing parts (no footer, say) as an error: what matters is what arrived.
            try? await Tool.run("/usr/bin/unzip", ["-q", "-o", link.path, "word/document.xml", "word/styles.xml", "word/theme/theme1.xml", "word/footer*.xml", "-d", dir.path], timeout: 30)
            let word = dir.appendingPathComponent("word", isDirectory: true)
            guard let xml = try? DocumentBackend.read(word.appendingPathComponent("document.xml")) else { return nil }
            let styles = (try? DocumentBackend.read(word.appendingPathComponent("styles.xml"))) ?? ""
            var result = Document()
            result.papers = OfficeBackend.matches(#"<w:pgSz([^>]*)>"#, in: xml).compactMap { tag in
                guard let w = attribute("w", in: tag[0]), let h = attribute("h", in: tag[0]) else { return nil }
                return CGSize(width: w / 20, height: h / 20)
            }
            result.tables = xml.components(separatedBy: "<w:tbl>").dropFirst().map { piece in
                let end = piece.range(of: "</w:tblPr>")?.lowerBound ?? piece.startIndex
                let own = String(piece[..<end])
                let grid = piece.range(of: "</w:tblGrid>").map { String(piece[..<$0.lowerBound]) } ?? ""
                let width = OfficeBackend.matches(#"<w:gridCol([^>]*)>"#, in: grid).compactMap { attribute("w", in: $0[0]) }.reduce(0, +) / 20
                let style = OfficeBackend.matches(#"<w:tblStyle w:val="([^"]+)""#, in: own).first?[0]
                return Lines(lines: borders(in: own) ?? style.flatMap { lines(style: $0, in: styles) }, width: width > 20 ? width : nil)
            }
            let marks = OfficeBackend.matches(#"(<w:br [^>]*w:type="page"[^>]*>|<w:sectPr.*?</w:sectPr>)"#, in: xml).map { $0[0] }
            let sections = marks.filter { $0.hasPrefix("<w:sectPr") }
            var section = 0
            for mark in marks {
                guard mark.hasPrefix("<w:sectPr") else { result.breaks.append(true); continue }
                section += 1 // the section that follows says how it starts; the last one ends the document
                if section < sections.count { result.breaks.append(!sections[section].contains(#"<w:type w:val="continuous""#)) }
            }
            if let defaults = OfficeBackend.matches(#"<w:docDefaults>(.*?)</w:docDefaults>"#, in: styles).first?[0] {
                let theme = (try? DocumentBackend.read(word.appendingPathComponent("theme/theme1.xml"))) ?? ""
                let part = defaults.contains("asciiTheme=\"major") ? "major" : "minor"
                let name = OfficeBackend.matches(#"<w:rFonts[^>]* ?w:ascii="([^"]+)""#, in: defaults).first?[0]
                    ?? (defaults.contains("asciiTheme=") ? OfficeBackend.matches("<a:\(part)Font>\\s*<a:latin typeface=\"([^\"]+)\"", in: theme).first?[0] : nil)
                result.font = name.flatMap { $0.contains(where: { "\"<>\\;{}".contains($0) }) ? nil : $0 }
                result.fontSize = OfficeBackend.matches(#"<w:sz w:val="([0-9.]+)""#, in: defaults).first.flatMap { Double($0[0]) }.map { $0 / 2 }
            }
            for file in (try? FileManager.default.contentsOfDirectory(at: word, includingPropertiesForKeys: nil)) ?? [] where file.lastPathComponent.hasPrefix("footer") {
                for p in OfficeBackend.matches(#"<w:p[ >](.*?)</w:p>"#, in: (try? DocumentBackend.read(file)) ?? "") {
                    let words = key(OfficeBackend.matches(#"<w:t(?: [^>]*)?>([^<]*)</w:t>"#, in: p[0]).map { Table.unescape($0[0]) }.joined())
                    result.footers.insert(words)
                }
            }
            return result
        }

        private static func attribute(_ name: String, in tag: String) -> CGFloat? {
            OfficeBackend.matches("w:\(name)=\"([0-9.]+)\"", in: tag).first.flatMap { Double($0[0]) }.map { CGFloat($0) }
        }

        /// The colour of the lines in `<w:tblBorders>`, or nil without any.
        private static func borders(in xml: String) -> String? {
            guard let block = OfficeBackend.matches(#"<w:tblBorders>(.*?)</w:tblBorders>"#, in: xml).first?[0] else { return nil }
            for side in OfficeBackend.matches(#"<w:(?:top|left|start|bottom|right|end|insideH|insideV) ([^>]*)>"#, in: block) {
                let kind = OfficeBackend.matches(#"w:val="([^"]+)""#, in: side[0]).first?[0] ?? "nil"
                guard kind != "nil", kind != "none" else { continue }
                let colour = OfficeBackend.matches(#"w:color="([0-9A-Fa-f]{6})""#, in: side[0]).first?[0]
                return colour.map { "#" + $0 } ?? "#000000"
            }
            return nil
        }

        /// The table style's lines, or those of the style it builds on.
        private static func lines(style id: String, in styles: String) -> String? {
            var next: String? = id
            for _ in 0..<6 {
                guard let name = next,
                      let start = styles.range(of: "w:styleId=\"\(name)\""),
                      let end = styles.range(of: "</w:style>", range: start.upperBound..<styles.endIndex) else { return nil }
                let block = String(styles[start.upperBound..<end.lowerBound])
                // Not the parts that only apply to a header row or a banded column.
                let whole = block.components(separatedBy: "<w:tblStylePr").first ?? block
                if let colour = borders(in: whole) { return colour }
                next = OfficeBackend.matches(#"<w:basedOn w:val="([^"]+)""#, in: whole).first?[0]
            }
            return nil
        }
    }

    // MARK: Page

    /// Quick Look draws one long sheet with the margins as padding. On paper the
    /// margins belong to every page, so the padding goes and the text flows.
    /// WebKit lays a printed page out 1.25 times as wide and shrinks it to fit; Quick
    /// Look's sizes are points already, so the zoom brings 12 pt text out at 12 pt.
    static func flowing(_ html: String, document: Document? = nil) -> String {
        // Quick Look names a font and size only where they differ from the document's defaults.
        let font = document?.font.map { "body { font-family: \"\($0)\"; }" } ?? "", size = document?.fontSize.map { "body, table { font-size: \($0)px !important; }" } ?? ""
        let css = """
        <style>html, body { margin: 0 !important; padding: 0 !important; background: none !important; }
        body > div { width: auto !important; min-height: 0 !important; padding: 0 !important; margin: 0 !important; overflow: visible !important; zoom: 1.25; }
        \(font) \(size)
        td { padding: 0 5.4px; } table.word-lines, table.word-lines > * > tr > td { border: 0.5px solid var(--line) !important; }
        img { max-width: 100% !important; break-inside: avoid; } tr { break-inside: avoid; }</style>
        """
        if let head = html.range(of: "</head>", options: .caseInsensitive) { return html.replacingCharacters(in: head, with: css + "</head>") }
        return css + html
    }

    /// The document's own paper and margins, in points.
    static func page(_ html: String, document: Document?) -> (size: CGSize, margins: NSEdgeInsets) {
        func number(_ pattern: String, in s: String) -> CGFloat? { OfficeBackend.matches(pattern, in: s).first.flatMap { Double($0[0]) }.map { CGFloat($0) } }
        let width = number(#"name="viewport" content="width=([0-9.]+)"#, in: html) ?? PaperSize.regional.size.width
        var size = CGSize(width: width, height: knownHeights[Int(width.rounded())] ?? (width * 1.4142).rounded())
        // The section Quick Look laid the page out for.
        if let exact = document?.papers.first(where: { abs($0.width - width) <= 2 && $0.height > 100 }) { size = exact }
        let sheet = OfficeBackend.matches(#"\{([^{}]*padding-left:[^{}]*padding-right:[^{}]*)\}"#, in: html).first?[0] ?? ""
        func side(_ name: String, _ fallback: CGFloat, of length: CGFloat) -> CGFloat {
            min(max(number("padding-\(name): ?([0-9.]+)", in: sheet) ?? fallback, 18), length / 3)
        }
        return (size, NSEdgeInsets(top: side("top", 72, of: size.height), left: side("left", 72, of: size.width),
                                   bottom: side("bottom", 72, of: size.height), right: side("right", 72, of: size.width)))
    }

    /// Letter, A4, A5, B5 and Executive, upright and sideways.
    private static let knownHeights: [Int: CGFloat] = [612: 792, 792: 612, 595: 842, 842: 595, 420: 595, 499: 709, 516: 729, 522: 756]
}
