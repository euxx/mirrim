import XCTest

@testable import Mirrim

final class PreferencesTests: XCTestCase {
    func testUserCanDisableMirroringAndRestoreWindowAfterRelaunch() throws {
        let suite = "MirrimTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = Preferences(defaults: defaults)
        XCTAssertTrue(first.mirrored)
        XCTAssertNil(first.frame)

        let frame = CGRect(x: -1100, y: 350, width: 512, height: 384)
        first.frame = frame
        first.mirrored = false
        let reopened = Preferences(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertEqual(reopened.frame, frame)
        XCTAssertFalse(reopened.mirrored)
    }
}
