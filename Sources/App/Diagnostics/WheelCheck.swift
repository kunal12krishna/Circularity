import AppKit
import CircularityEngine
import UniformTypeIdentifiers

/// Part of `--check-themes`: the wheel draws what its size and look call for,
/// every time it opens, and the centre never cuts its longer lines.
@MainActor
enum WheelCheck {
    static func run() -> Bool {
        var problems: [String] = []
        let suite = ThemeCheck.scratchSuite
        guard let defaults = UserDefaults(suiteName: suite) else { print("check-wheels: no scratch defaults"); return false }
        defaults.removePersistentDomain(forName: suite)
        defer { ThemeCheck.discard(defaults, suite) }
        let store = SettingsStore(defaults: defaults, suiteName: suite)
        let photo = menus(for: [.heic]), menu = photo[0]
        let content = OrbContent(fileLine: "IMG_2041.HEIC · 3.2 MB", title: "IMG_2041.HEIC", detail: "3.2 MB", count: 1, thumbnail: nil, clickMode: false)

        // The same wheel, opened again and again while its size and look change, closed each time with a button lit.
        var shapes = 0
        for (kind, style) in [(WheelLayoutKind.halo, SectorRenderer.Style.halo), (.ring, .ring)] {
            let renderer = SectorRenderer(style: style)
            for (size, gap, corners) in [(1.0, 3.0, 0.0), (1.0, 3.0, 0.0), (1.15, 3.0, 0.0), (0.8, 6.0, 0.0), (0.8, 6.0, 1.0), (1.0, 3.0, 0.0)] {
                store.set(size, for: SettingsKeys.wheelScale); store.set(gap, for: SettingsKeys.segmentGap); store.set(corners, for: SettingsKeys.corners)
                renderer.configure(menu: menu, orb: content, style: Appearance.wheelStyle(store, layout: kind), geometry: Appearance.geometry(store, layout: kind), contentsScale: 2)
                shapes += 1
                if !renderer.staleSegments.isEmpty { problems.append("\(kind) at \(size), gap \(gap), corners \(corners): buttons \(renderer.staleSegments) kept an old shape") }
                renderer.apply(WheelVisualState(hover: .segment(0)), animated: false)
                if !renderer.staleSegments.isEmpty { problems.append("\(kind) at \(size), lit: buttons \(renderer.staleSegments) have the wrong shape") }
            }
        }

        // Every description the centre can show, at every wheel size: as many lines drawn as it was broken into.
        store.remove(SettingsKeys.segmentGap.name); store.remove(SettingsKeys.corners.name)
        var texts = 0
        for (kind, style) in [(WheelLayoutKind.halo, SectorRenderer.Style.halo), (.ring, .ring)] {
            let renderer = SectorRenderer(style: style)
            for step in 0...14 {
                let size = 0.7 + Double(step) * 0.05
                store.set(size, for: SettingsKeys.wheelScale)
                for menu in photo + menus(for: [.mpeg4Movie]) + menus(for: [.pdf]) {
                    renderer.configure(menu: menu, orb: content, style: Appearance.wheelStyle(store, layout: kind), geometry: Appearance.geometry(store, layout: kind), contentsScale: 2)
                    for i in 0..<WheelGeometry.segmentCount where menu.ring[i] != nil && i != menu.moreIndex {
                        renderer.apply(WheelVisualState(hover: .segment(i)), animated: false)
                        let (layer, width) = renderer.orbForTests.detailForTests
                        guard let text = layer.string as? NSAttributedString, text.length > 0 else { continue }
                        let lines = text.string.components(separatedBy: "\n").count
                        texts += 1
                        if lines > 1, rowsDrawn(layer) < lines { problems.append("\(kind) at \(size): “\(text.string)” drew \(rowsDrawn(layer)) of \(lines) lines") }
                        if text.size().width > width + 2 { problems.append("\(kind) at \(size): “\(text.string)” is wider than the centre") }
                    }
                }
            }
        }

        // Small print and switches on the light panel stand out from what's behind them.
        let field = RGB(hex: 0xFFFFFF), keycap = RGB(hex: 0x000000).over(field, alpha: 0.07)
        if RGB(hex: PanelPalette.lightKeycap).contrast(with: keycap) < 4.5 { problems.append("light panel: ⌘K is too faint") }
        if RGB(hex: PanelPalette.lightSwitchOff).contrast(with: RGB(hex: 0xF1EEE8)) < 3 { problems.append("light panel: the Pause switch is too faint") }

        for p in problems.prefix(12) { print("FAIL \(p)") }
        print("check-wheels: \(shapes) wheels and \(texts) centre texts, \(problems.count) problem(s)")
        return problems.isEmpty && texts > 0
    }

    private static func menus(for types: [UTType]) -> [WheelMenu] {
        [SlotProvider.menu(for: types, canWrite: { FormatSupport.current.canWrite($0) }), SlotProvider.toolsMenu(for: types),
         SlotProvider.actionsMenu(count: types.count)]
    }

    /// Rows of ink in a text layer.
    private static func rowsDrawn(_ layer: CATextLayer) -> Int {
        let scale: CGFloat = 2, w = Int(layer.bounds.width * scale) + 4, h = Int(layer.bounds.height * scale) + 4
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        ctx.scaleBy(x: scale, y: scale)
        layer.setNeedsDisplay(); layer.displayIfNeeded(); layer.render(in: ctx)
        return withExtendedLifetime(ctx) {
            guard let data = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return 0 }
            var rows = 0, inside = false
            for y in 0..<h {
                let ink = (0..<w).contains { data[(y * w + $0) * 4 + 3] > 60 }
                if ink, !inside { rows += 1 }
                inside = ink
            }
            return rows
        }
    }
}
