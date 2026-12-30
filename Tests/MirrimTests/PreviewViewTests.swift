import AppKit
import XCTest

@testable import Mirrim

final class PreviewViewTests: XCTestCase {
    @MainActor
    func testPinIgnoresOutsideClicksOnlyUntilUnpinnedOrDismissed() async throws {
        _ = NSApplication.shared
        let view = PreviewView(frame: CGRect(x: 0, y: 0, width: 400, height: 300))
        view.display(.live)
        let buttons = view.subviews.compactMap { $0 as? NSButton }
        let pin = try XCTUnwrap(buttons.first { $0.toolTip == "Pin Preview" })
        XCTAssertFalse(view.ignoresOutsideClicks)

        pin.performClick(nil)
        XCTAssertTrue(view.ignoresOutsideClicks)
        XCTAssertEqual(pin.toolTip, "Unpin Preview")
        pin.performClick(nil)
        XCTAssertFalse(view.ignoresOutsideClicks)

        pin.performClick(nil)
        XCTAssertTrue(view.ignoresOutsideClicks)
        view.endPreview()
        view.display(.loading)
        view.display(.live)
        XCTAssertFalse(view.ignoresOutsideClicks)
        XCTAssertEqual(pin.toolTip, "Pin Preview")
    }
}
