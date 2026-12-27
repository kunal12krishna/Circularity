import AppKit
import Security
import UniformTypeIdentifiers

/// Whether the wheel may open a file before it is dropped (for its picture, sizes and close-ups).
/// macOS has no quiet way to ask "is this folder allowed?": FileManager.isReadableFile says yes even
/// when reading would prompt. So the app keeps its own record and reads nothing it isn't sure about.
final class PreviewAccess {
    private let settings: SettingsStore
    private let identity: String
    /// Replaced in tests.
    var place: @MainActor (URL) -> PreviewPlace? = PreviewAccess.place(of:)
    /// Reads a folder once, which is when macOS asks. Replaced in tests.
    var ask: @Sendable (URL) async -> Bool = { folder in
        await Task.detached { (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) != nil }.value
    }

    init(settings: SettingsStore, identity: String = PreviewAccess.appIdentity) {
        self.settings = settings
        self.identity = identity
    }

    func mayRead(_ url: URL) -> Bool {
        guard let place = place(url) else { return true }
        return isOn(place) && FileManager.default.isReadableFile(atPath: url.path) // false once it's turned off in System Settings
    }

    func isOn(_ place: PreviewPlace) -> Bool { PreviewRecord.isOn(records[place.id], identity: identity) }

    /// After a conversion: the place to offer previews for, if it hasn't been answered.
    func offer(after input: URL) -> PreviewPlace? {
        guard let place = place(input), place.canAsk, PreviewRecord.shouldOffer(records[place.id], identity: identity) else { return nil }
        records[place.id] = PreviewRecord.offered(records[place.id])
        return place
    }

    func turnOff(_ place: PreviewPlace) { records[place.id] = PreviewRecord.off }

    /// Only ever from a click: this is the one place that lets macOS show its prompt.
    func turnOn(_ place: PreviewPlace) async -> Bool {
        let allowed = await ask(place.root)
        records[place.id] = allowed ? PreviewRecord.on(identity) : PreviewRecord.off
        Log.app.notice("Previews for \(place.id, privacy: .public): \(allowed ? "on" : "not allowed", privacy: .public)")
        return allowed
    }

    /// Desktop, Documents and Downloads, then anything else that was answered.
    var listed: [PreviewPlace] {
        let standard = PreviewPlace.standard(home: FileManager.default.homeDirectoryForCurrentUser)
        let others = records.keys.filter { id in !standard.contains { $0.id == id } && !(records[id] ?? "").hasPrefix("asked ") }.sorted()
        return standard + others.map { id in
            PreviewPlace(id: id, name: id == "external" ? "external drives" : id == "network" ? "network drives" : id.replacingOccurrences(of: "cloud:", with: ""),
                         root: Self.root(ofRecorded: id))
        }
    }

    private var records: [String: String] {
        get { settings.value(SettingsKeys.previewPlaces) }
        set { settings.set(newValue, for: SettingsKeys.previewPlaces) }
    }

    // MARK: Files the user has already handed over

    /// Dropped, opened or made by the app since it started: reading these never prompts.
    private static var handed: Set<String> = []
    static func handOver(_ urls: [URL]) { handed.formUnion(urls.map(\.standardizedFileURL.path)) }
    static func wasHandedOver(_ url: URL) -> Bool { handed.contains(url.standardizedFileURL.path) }

    /// The menu bar panel's pictures (it can open during a drag, too).
    static func mayShow(_ url: URL) -> Bool { wasHandedOver(url) || (shared?.mayRead(url) ?? (place(of: url) == nil)) }
    static var shared: PreviewAccess?

    // MARK: Where a file is (only its path and its disk; nothing is opened)

    static func place(of url: URL) -> PreviewPlace? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let (volume, root) = disk(of: url)
        let direct = PreviewPlace.of(url.standardizedFileURL.path, home: home, volume: volume, volumeRoot: root)
        // An alias folder can lead into a guarded one.
        return direct ?? PreviewPlace.of(url.resolvingSymlinksInPath().path, home: home, volume: volume, volumeRoot: root)
    }

    private static func disk(of url: URL) -> (PreviewPlace.Volume?, URL?) {
        guard let v = try? url.resourceValues(forKeys: [.volumeIsLocalKey, .volumeIsInternalKey, .volumeIsRemovableKey, .volumeIsEjectableKey, .volumeURLKey]) else {
            return (nil, nil)
        }
        if v.volumeIsLocal == false { return (.network, v.volume) }
        if let path = v.volume?.path, path == "/" || path.hasPrefix("/System/Volumes/") { return (.startup, v.volume) }
        let builtIn = v.volumeIsInternal == true && v.volumeIsRemovable != true && v.volumeIsEjectable != true
        return (builtIn ? .startup : .external, v.volume)
    }

    private static func root(ofRecorded id: String) -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        if id == "cloud:iCloud Drive" { return home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true) }
        if id.hasPrefix("cloud:") { return home.appendingPathComponent("Library/CloudStorage", isDirectory: true) }
        // The first disk of that kind, if one is connected.
        let wanted: PreviewPlace.Volume = id == "network" ? .network : .external
        let disks = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? []
        return disks.first { disk(of: $0).0 == wanted } ?? URL(fileURLWithPath: "/Volumes", isDirectory: true)
    }

    /// Who macOS thinks this is: the team for a Developer ID app, this exact build for an unsigned one.
    static let appIdentity: String = {
        var code: SecCode?, staticCode: SecStaticCode?, info: CFDictionary?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code, SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
              SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let info = info as? [String: Any] else { return "unknown" }
        if let team = info[kSecCodeInfoTeamIdentifier as String] as? String { return "team:\(team)" }
        return "build:" + ((info[kSecCodeInfoUnique as String] as? Data)?.map { String(format: "%02x", $0) }.joined() ?? "unknown")
    }()

    // MARK: Instead of the picture

    /// The file type's icon on an empty square, for the wheel's centre. By type only: the file isn't opened.
    static func typeIcon(for url: URL, side: CGFloat, scale: CGFloat) -> CGImage? {
        let icon = NSWorkspace.shared.icon(for: url.hasDirectoryPath ? .folder : DraggedFiles.type(of: url))
        return renderImage(size: CGSize(width: side, height: side), scale: scale) { ctx in
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            icon.draw(in: CGRect(x: side * 0.17, y: side * 0.17, width: side * 0.66, height: side * 0.66))
            NSGraphicsContext.restoreGraphicsState()
        }
    }
}
