import AppKit
import UniformTypeIdentifiers

/// "Tap ⇧ to convert", beside the pointer when it rests during a file drag, for people new to the gesture.
/// The label never takes the mouse, keyboard or a drop, and nothing about the file is read: only the
/// names the drag already carries.
final class GestureHint {
    private let settings: SettingsStore
    private var panel: NSPanel?
    private var label: HintLabel?
    private var pause = PauseDetector()
    /// This drag may still show it.
    private var waiting = false
    private var shownAt: TimeInterval?

    init(settings: SettingsStore) {
        self.settings = settings
        if settings.value(SettingsKeys.hintConversions) == GestureHintRules.notCounted {
            let uses = settings.value(SettingsKeys.wheelUsage).values.reduce(0, +)
            settings.set(GestureHintRules.startingCount(wheelUses: uses), for: SettingsKeys.hintConversions)
        }
    }

    var isShowing: Bool { shownAt != nil }

    /// A file drag the wheel is allowed to answer (not paused, not in an excluded app).
    func dragBegan(_ pasteboard: NSPasteboard, key: String?) {
        end()
        pause = PauseDetector()
        guard GestureHintRules.mayShow(enabled: settings.value(SettingsKeys.hintEnabled), drags: settings.value(SettingsKeys.hintDrags),
                                       conversions: settings.value(SettingsKeys.hintConversions), key: key), let key else { return }
        let paths = pasteboard.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String] ?? []
        // Photos, Mail and browsers promise a file instead: they say its type, but it has no name yet.
        let promised = (pasteboard.pasteboardItems ?? []).compactMap {
            $0.string(forType: NSPasteboard.PasteboardType("com.apple.pasteboard.promised-file-content-type")).flatMap { UTType($0) }
        }
        guard GestureHintRules.canConvert(paths.isEmpty ? promised : GestureHintRules.types(ofPaths: paths)),
              !paths.contains(where: Self.isPractice) else { return } // the tutorial has its own words
        self.key = key
        waiting = true
    }

    private var key = "shift"

    /// By name only: the disk isn't asked about a file that hasn't been dropped.
    private static func isPractice(_ path: String) -> Bool {
        let path = path.hasPrefix("/private/") ? String(path.dropFirst("/private".count)) : path
        return PracticeFiles.folders.contains { path.hasPrefix($0.path + "/") }
    }

    /// Every sample while the drag waits for a key.
    func moved(to point: CGPoint, time: TimeInterval) {
        if let shownAt {
            if time - shownAt >= GestureHintRules.lifetime { end() } else { place(at: point) }
        } else if waiting, pause.rests(at: point, time: time) {
            show(at: point, time: time)
        }
    }

    /// The wheel opened or the drag ended; not again in this drag.
    func end() {
        waiting = false
        guard shownAt != nil else { return }
        shownAt = nil
        guard let panel else { return }
        guard !Motion.reduceMotion else { panel.orderOut(nil); return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated { if self?.shownAt == nil { self?.panel?.orderOut(nil) } }
        })
    }

    private func show(at point: CGPoint, time: TimeInterval) {
        waiting = false
        shownAt = time
        let shown = settings.value(SettingsKeys.hintDrags) + 1
        settings.set(shown, for: SettingsKeys.hintDrags)
        let mode = TriggerMode(rawValue: settings.value(SettingsKeys.triggerMode)) ?? .tap
        let panel = self.panel ?? makePanel()
        label?.configure(GestureHintRules.text(key: key, mode: mode), accent: Appearance.accentNS(settings))
        panel.setContentSize(label?.fittingSize ?? .zero)
        place(at: point)
        panel.alphaValue = Motion.reduceMotion ? 1 : 0
        panel.orderFrontRegardless()
        if !Motion.reduceMotion {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                panel.animator().alphaValue = 1
            }
        }
        Log.gesture.notice("Hint shown (\(shown, privacy: .public) of \(GestureHintRules.maxDrags, privacy: .public))")
    }

    /// Above and to the right of the pointer: the dragged icon hangs below it.
    private func place(at point: CGPoint) {
        guard let panel else { return }
        let size = panel.frame.size
        let screen = (NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? NSScreen.main)?.visibleFrame ?? .zero
        var origin = CGPoint(x: point.x + 18, y: point.y + 20)
        if origin.x + size.width > screen.maxX - 6 { origin.x = point.x - size.width - 18 }
        if origin.y + size.height > screen.maxY - 6 { origin.y = point.y - size.height - 26 }
        panel.setFrameOrigin(origin)
    }

    private func makePanel() -> NSPanel {
        let panel = HintPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.ignoresMouseEvents = true // the pointer and the drag go straight through it
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        let label = HintLabel(frame: .zero)
        panel.contentView = label
        self.label = label
        self.panel = panel
        return panel
    }

    // MARK: For tests

    var panelForTests: NSPanel? { panel }
    var textForTests: String? { isShowing ? label?.accessibilityLabel() : nil }
}

private final class HintPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// A dark pill with the key drawn as a keycap.
private final class HintLabel: NSView {
    private var parts: (before: String, key: String, after: String) = ("", "", "")
    private var accent = NSColor.systemPink
    private static let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
    private static let capFont = NSFont.systemFont(ofSize: 13, weight: .bold)
    private static let height: CGFloat = 32, cap: CGFloat = 22, side: CGFloat = 12, gap: CGFloat = 7

    func configure(_ parts: (before: String, key: String, after: String), accent: NSColor) {
        self.parts = parts
        self.accent = accent
        setAccessibilityLabel("\(parts.before) \(parts.key) \(parts.after)")
        needsDisplay = true
    }

    private func width(_ text: String) -> CGFloat { ceil((text as NSString).size(withAttributes: [.font: Self.font]).width) }

    override var fittingSize: NSSize {
        NSSize(width: Self.side * 2 + width(parts.before) + Self.gap * 2 + Self.cap + width(parts.after), height: Self.height)
    }

    override func draw(_ dirtyRect: NSRect) {
        let pill = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 11, yRadius: 11)
        NSColor(srgbRed: 0.09, green: 0.10, blue: 0.13, alpha: 0.97).setFill()
        pill.fill()
        accent.setStroke()
        pill.lineWidth = 1.5
        pill.stroke()
        var x = Self.side
        func text(_ s: String, _ font: NSFont, _ color: NSColor, in box: CGRect? = nil) {
            let a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color], size = (s as NSString).size(withAttributes: a)
            let origin = box.map { CGPoint(x: $0.midX - size.width / 2, y: $0.midY - size.height / 2) } ?? CGPoint(x: x, y: bounds.midY - size.height / 2)
            (s as NSString).draw(at: origin, withAttributes: a)
        }
        text(parts.before, Self.font, .white)
        x += width(parts.before) + Self.gap
        let cap = CGRect(x: x, y: bounds.midY - Self.cap / 2, width: Self.cap, height: Self.cap)
        accent.setFill()
        NSBezierPath(roundedRect: cap, xRadius: 6, yRadius: 6).fill()
        let c = accent.usingColorSpace(.sRGB) ?? .systemPink
        let bright = 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent > 0.45
        text(parts.key, Self.capFont, bright ? .black : .white, in: cap)
        x += Self.cap + Self.gap
        text(parts.after, Self.font, .white)
    }
}
