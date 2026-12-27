import XCTest

final class PreviewPlaceTests: XCTestCase {
    private let home = URL(fileURLWithPath: "/Users/me", isDirectory: true)
    private func id(_ path: String, _ volume: PreviewPlace.Volume? = .startup) -> String? {
        PreviewPlace.of(path, home: home, volume: volume, volumeRoot: nil)?.id
    }

    func testGuardedFoldersAndEverythingInThem() {
        XCTAssertEqual(id("/Users/me/Desktop/a.png"), "desktop")
        XCTAssertEqual(id("/Users/me/Documents/Work/2026/a.pdf"), "documents")
        XCTAssertEqual(id("/Users/me/Downloads"), "downloads")
        XCTAssertEqual(id("/users/ME/desktop/a.png"), "desktop", "macOS disks ignore case")
    }

    func testPlacesThatNeverPromptAreFree() {
        for path in ["/Users/me/Pictures/a.png", "/Users/me/Movies/a.mov", "/Users/me/Code/a.png", "/Users/me/DesktopOld/a.png",
                     "/Users/me/Downloads2/a.png", "/private/var/folders/x/T/a.png", "/Users/Shared/a.png"] {
            XCTAssertNil(id(path), path)
        }
    }

    func testOtherDisksAndTheCloud() {
        XCTAssertEqual(id("/Volumes/USB/a.png", .external), "external")
        XCTAssertEqual(id("/Volumes/NAS/a.png", .network), "network")
        XCTAssertEqual(id("/Users/me/Library/Mobile Documents/com~apple~CloudDocs/a.png"), "cloud:iCloud Drive")
        XCTAssertEqual(id("/Users/me/Library/CloudStorage/GoogleDrive-me@example.com/My Drive/a.png"), "cloud:GoogleDrive")
    }

    /// Other apps' files (Mail attachments, say) and disks we can't identify: never read early, never offered.
    func testInDoubtMeansPrivate() {
        for path in ["/Users/me/Library/Containers/com.apple.mail/Data/a.pdf", "/Users/me/Pictures/Photos Library.photoslibrary/originals/a.heic", "/Users/me/.Trash/a.png"] {
            XCTAssertEqual(PreviewPlace.of(path, home: home, volume: .startup, volumeRoot: nil)?.canAsk, false, path)
        }
        XCTAssertEqual(id("/Users/me/Desktop/a.png", nil), "desktop", "its path is enough to know")
        XCTAssertEqual(id("/Users/me/Pictures/a.png", nil), "private")
        XCTAssertEqual(PreviewPlace.of("/anything", home: home, volume: nil, volumeRoot: nil)?.canAsk, false)
    }

    func testTheQuestionReadsNaturally() {
        XCTAssertEqual(PreviewPlace.of("/Users/me/Desktop/a.png", home: home, volume: .startup, volumeRoot: nil)?.question, "Show previews for files in Desktop?")
        XCTAssertEqual(PreviewPlace.of("/Volumes/USB/a.png", home: home, volume: .external, volumeRoot: nil)?.question, "Show previews for files on external drives?")
    }

    func testAnswersAreRemembered() {
        XCTAssertTrue(PreviewRecord.shouldOffer(nil, identity: "A"))
        XCTAssertFalse(PreviewRecord.shouldOffer(PreviewRecord.off, identity: "A"), "a no is final")
        XCTAssertFalse(PreviewRecord.shouldOffer(PreviewRecord.on("A"), identity: "A"))
        XCTAssertTrue(PreviewRecord.isOn(PreviewRecord.on("A"), identity: "A"))
        XCTAssertFalse(PreviewRecord.isOn(nil, identity: "A"))
    }

    /// macOS may have forgotten the access after an update, so reading could prompt mid-drag again.
    func testAnotherBuildsYesDoesNotCount() {
        XCTAssertFalse(PreviewRecord.isOn(PreviewRecord.on("A"), identity: "B"))
        XCTAssertTrue(PreviewRecord.shouldOffer(PreviewRecord.on("A"), identity: "B"))
    }

    func testAnUnansweredQuestionStopsAfterThreeTimes() {
        var record: String?
        for _ in 0..<PreviewRecord.maxOffers {
            XCTAssertTrue(PreviewRecord.shouldOffer(record, identity: "A"))
            record = PreviewRecord.offered(record)
        }
        XCTAssertFalse(PreviewRecord.shouldOffer(record, identity: "A"))
        XCTAssertFalse(PreviewRecord.isOn(record, identity: "A"))
    }

    func testPreviewAnswersAreNotImportedFromAnotherMac() {
        XCTAssertTrue(SettingsKeys.all.contains { $0.name == SettingsKeys.previewPlaces.name })
    }
}
