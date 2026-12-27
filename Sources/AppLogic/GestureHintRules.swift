import CoreGraphics
import Foundation
import UniformTypeIdentifiers

/// When the "Tap ⇧ to convert" label may appear. It teaches the gesture to someone new, then stops for good.
nonisolated enum GestureHintRules {
    static let pause: TimeInterval = 0.4
    static let lifetime: TimeInterval = 2
    static let maxDrags = 5
    static let maxConversions = 2
    /// `conversions` before anything was counted: the app may be new, or just updated.
    static let notCounted = -1

    static func mayShow(enabled: Bool, drags: Int, conversions: Int, key: String?) -> Bool {
        enabled && key != nil && drags < maxDrags && conversions < maxConversions
    }

    /// Someone who used the wheel before this version knows the gesture already.
    static func startingCount(wheelUses: Int) -> Int { min(wheelUses, maxConversions) }

    static func text(key: String, mode: TriggerMode) -> (before: String, key: String, after: String) {
        (mode == .hold ? "Hold" : "Tap", WheelKeyMap.symbol(key), "to convert")
    }

    /// The types a drag's own file names suggest. Nothing is looked up on disk, so nothing can prompt.
    static func types(ofPaths paths: [String]) -> [UTType] {
        paths.map { UTType(filenameExtension: ($0 as NSString).pathExtension) ?? .data }
    }

    /// Whether the Convert wheel would have a button for these.
    static func canConvert(_ types: [UTType]) -> Bool {
        !types.isEmpty && SlotProvider.menu(for: types, canWrite: { _ in true }).ring.contains { $0 != nil && $0?.action != .more }
    }
}

/// Notices a pointer that rests during a drag. A hand is never quite still, so a few points don't count.
nonisolated struct PauseDetector: Sendable {
    static let slack: CGFloat = 6
    private var spot: (point: CGPoint, since: TimeInterval)?

    init() {}

    /// True once the pointer has stayed around one spot for `pause`.
    mutating func rests(at point: CGPoint, time: TimeInterval, for pause: TimeInterval = GestureHintRules.pause) -> Bool {
        guard let spot, hypot(point.x - spot.point.x, point.y - spot.point.y) <= Self.slack else {
            spot = (point, time)
            return false
        }
        return time - spot.since >= pause
    }
}
