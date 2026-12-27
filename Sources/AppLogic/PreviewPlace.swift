import Foundation

/// A place macOS guards with a "would like to access files in…" prompt. Reading a file there before it
/// is dropped would put that prompt in the middle of the drag, so the wheel doesn't until it's allowed.
/// (Dropping a file is permission to read that file, so conversions never need this.)
nonisolated struct PreviewPlace: Hashable, Sendable {
    /// Which disk a file is on.
    enum Volume: Sendable { case startup, external, network }

    let id: String
    /// "Desktop", "external drives": fits "Show previews for files in/on …?".
    let name: String
    /// Reading this folder is what makes macOS ask.
    let root: URL

    /// Other apps' data and the like: never read before a drop, and never offered.
    var canAsk: Bool { id != Self.privateID }
    var question: String { "Show previews for files \(id == "external" || id == "network" ? "on" : "in") \(name)?" }

    static let privateID = "private"
    /// Always listed in Settings, asked or not.
    static func standard(home: URL) -> [PreviewPlace] {
        ["Desktop", "Documents", "Downloads"].map {
            PreviewPlace(id: $0.lowercased(), name: $0, root: home.appendingPathComponent($0, isDirectory: true))
        }
    }

    /// The guarded place a path is in; nil when reading it never prompts. When in doubt: private.
    static func of(_ path: String, home: URL, volume: Volume?, volumeRoot: URL?) -> PreviewPlace? {
        switch volume {
        case .external: return PreviewPlace(id: "external", name: "external drives", root: volumeRoot ?? URL(fileURLWithPath: path).deletingLastPathComponent())
        case .network: return PreviewPlace(id: "network", name: "network drives", root: volumeRoot ?? URL(fileURLWithPath: path).deletingLastPathComponent())
        case .startup, nil: break
        }
        func inside(_ folder: String) -> Bool {
            let p = path.lowercased(), f = (home.path + "/" + folder).lowercased()
            return p == f || p.hasPrefix(f + "/")
        }
        if let place = standard(home: home).first(where: { inside($0.name) }) { return place }
        if inside("Library/Mobile Documents") {
            return PreviewPlace(id: "cloud:iCloud Drive", name: "iCloud Drive",
                                root: home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true))
        }
        if inside("Library/CloudStorage") {
            let depth = home.pathComponents.count + 2, parts = URL(fileURLWithPath: path).pathComponents
            if parts.count > depth { // "GoogleDrive-me@example.com" → "GoogleDrive"
                let name = String(parts[depth].split(separator: "-").first ?? "the cloud")
                return PreviewPlace(id: "cloud:\(name)", name: name,
                                    root: home.appendingPathComponent("Library/CloudStorage/\(parts[depth])", isDirectory: true))
            }
        }
        if inside("Library") || inside(".Trash") || inside("Music/Music") || inside("Music/iTunes") || path.lowercased().contains(".photoslibrary") {
            return PreviewPlace(id: privateID, name: "", root: URL(fileURLWithPath: path))
        }
        // Not even macOS says which disk it's on: leave it alone.
        return volume == nil ? PreviewPlace(id: privateID, name: "", root: URL(fileURLWithPath: path)) : nil
    }
}

/// What was decided for a place, as stored in Settings: "on <app identity>", "off" or "asked <times>".
nonisolated enum PreviewRecord {
    /// A question left unanswered comes back, but not for ever.
    static let maxOffers = 3

    static func on(_ identity: String) -> String { "on \(identity)" }
    static let off = "off"

    /// macOS ties an unsigned app's access to that exact build, so an "on" from another build doesn't
    /// count: reading could bring the prompt back in the middle of a drag.
    static func isOn(_ record: String?, identity: String) -> Bool { record == on(identity) }

    static func shouldOffer(_ record: String?, identity: String) -> Bool {
        guard let record else { return true }
        if record == off || isOn(record, identity: identity) { return false }
        if record.hasPrefix("asked ") { return times(record) < maxOffers }
        return true // it was on, for another build
    }

    static func offered(_ record: String?) -> String { "asked \(times(record) + 1)" }

    private static func times(_ record: String?) -> Int {
        guard let record, record.hasPrefix("asked ") else { return 0 }
        return Int(record.dropFirst(6)) ?? 0
    }
}
