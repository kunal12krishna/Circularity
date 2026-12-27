import UniformTypeIdentifiers
import XCTest

final class GestureHintTests: XCTestCase {
    private func mayShow(enabled: Bool = true, drags: Int = 0, conversions: Int = 0, key: String? = "shift") -> Bool {
        GestureHintRules.mayShow(enabled: enabled, drags: drags, conversions: conversions, key: key)
    }

    func testAtMostFiveDrags() {
        XCTAssertTrue(mayShow(drags: 4))
        XCTAssertFalse(mayShow(drags: 5))
    }

    func testStopsForGoodAfterTwoConversions() {
        XCTAssertTrue(mayShow(conversions: 1))
        XCTAssertFalse(mayShow(conversions: 2))
        XCTAssertFalse(mayShow(drags: 0, conversions: 9))
    }

    func testOffAndNoKey() {
        XCTAssertFalse(mayShow(enabled: false))
        XCTAssertFalse(mayShow(key: nil))
    }

    func testPeopleWhoAlreadyUseTheWheelNeverSeeIt() {
        XCTAssertFalse(mayShow(conversions: GestureHintRules.startingCount(wheelUses: 40)))
        XCTAssertTrue(mayShow(conversions: GestureHintRules.startingCount(wheelUses: 0)))
    }

    func testTheWordsFollowTheUsersKeyAndStyle() {
        func line(_ key: String, _ mode: TriggerMode) -> String { let t = GestureHintRules.text(key: key, mode: mode); return "\(t.before) \(t.key) \(t.after)" }
        XCTAssertEqual(line("shift", .tap), "Tap ⇧ to convert")
        XCTAssertEqual(line("option", .tap), "Tap ⌥ to convert")
        XCTAssertEqual(line("command", .hold), "Hold ⌘ to convert")
    }

    func testOnlyForFilesTheWheelCanConvert() {
        func can(_ paths: String...) -> Bool { GestureHintRules.canConvert(GestureHintRules.types(ofPaths: paths)) }
        XCTAssertTrue(can("/a/photo.heic"))
        XCTAssertTrue(can("/a/photo.heic", "/a/other.png"))
        XCTAssertTrue(can("/a/clip.mov"))
        XCTAssertTrue(can("/a/report.pdf"))
        XCTAssertTrue(can("/a/letter.docx"))
        XCTAssertFalse(can("/a/Some folder"))
        XCTAssertFalse(can("/a/archive.zip"))
        XCTAssertFalse(can("/a/Thing.app"))
        XCTAssertFalse(can())
    }

    func testAPauseIsFourTenthsOfASecondInOnePlace() {
        var p = PauseDetector()
        XCTAssertFalse(p.rests(at: CGPoint(x: 100, y: 100), time: 0))
        XCTAssertFalse(p.rests(at: CGPoint(x: 103, y: 101), time: 0.39))
        XCTAssertTrue(p.rests(at: CGPoint(x: 98, y: 102), time: 0.4), "a trembling hand still rests")
    }

    func testMovingStartsThePauseAgain() {
        var p = PauseDetector()
        for i in 0..<60 { XCTAssertFalse(p.rests(at: CGPoint(x: CGFloat(i) * 8, y: 0), time: Double(i) * 0.016)) }
        XCTAssertFalse(p.rests(at: CGPoint(x: 472, y: 0), time: 59 * 0.016 + 0.3))
        XCTAssertTrue(p.rests(at: CGPoint(x: 472, y: 0), time: 59 * 0.016 + 0.41))
    }

    /// Slow, steady movement isn't a pause, even though each step is tiny.
    func testCreepingIsNotResting() {
        var p = PauseDetector()
        var rested = false
        for i in 0..<200 { rested = p.rests(at: CGPoint(x: CGFloat(i) * 0.6, y: 0), time: Double(i) * 0.016) || rested }
        XCTAssertFalse(rested)
    }
}
