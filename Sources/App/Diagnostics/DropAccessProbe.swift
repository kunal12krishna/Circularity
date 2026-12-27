#if DEBUG
import Foundation

/// Testing only (scripts/drop-access-test.sh): does a drop on the wheel let the app read the file
/// without macOS asking for the folder? With CIRCULARITY_DROP_PROBE=1 the wheel reads no file
/// contents while dragging, and each drop is then tried for real and logged.
///
/// A read that waits for a dialog takes seconds, so the time each step takes tells whether macOS asked.
enum DropAccessProbe {
    static let isOn = ProcessInfo.processInfo.environment["CIRCULARITY_DROP_PROBE"] == "1"

    static func run(_ urls: [URL], route: String) {
        guard isOn else { return }
        log("DROP by \(route): \(urls.count) item(s)")
        for url in urls {
            var isFolder: ObjCBool = false
            FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder)
            if isFolder.boolValue {
                step("list folder \(url.lastPathComponent)") { try "\(FileManager.default.contentsOfDirectory(atPath: url.path).count) inside" }
                let inside = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil))?.first { !$0.hasDirectoryPath }
                if let inside { step("read \(url.lastPathComponent)/\(inside.lastPathComponent)") { try firstBytes(inside) } }
            } else {
                step("read \(url.lastPathComponent)") { try firstBytes(url) }
            }
        }
        // Saving next to the original, the way Staging does it: a finished file is moved in, then removed again.
        guard let folder = urls.first?.deletingLastPathComponent() else { return }
        let name = "circularity-probe-\(UUID().uuidString).txt"
        let staged = FileManager.default.temporaryDirectory.appendingPathComponent(name), final = folder.appendingPathComponent(name)
        step("save a new file in \(folder.lastPathComponent)") {
            try Data("probe".utf8).write(to: staged)
            try FileManager.default.moveItem(at: staged, to: final)
            try FileManager.default.removeItem(at: final)
            return "saved"
        }
        try? FileManager.default.removeItem(at: staged)
    }

    private static func firstBytes(_ url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return "\(try handle.read(upToCount: 16)?.count ?? 0) bytes"
    }

    private static func step(_ what: String, _ body: () throws -> String) {
        let start = Date()
        let result: String
        do { result = "OK, " + (try body()) } catch { result = "REFUSED: \((error as NSError).domain) \((error as NSError).code)" }
        log(String(format: "%@: %@ (%.0f ms)", what, result, Date().timeIntervalSince(start) * 1000))
    }

    private static func log(_ line: String) { Log.wheel.notice("PROBE \(line, privacy: .public)") }
}
#endif
