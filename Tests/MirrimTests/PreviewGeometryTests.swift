import AppKit
import XCTest

@testable import Mirrim

final class PreviewGeometryTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 40, width: 1200, height: 840)
    private let secondary = CGRect(x: -1440, y: -100, width: 1440, height: 900)
    private let initial = CGRect(x: 400, y: 300, width: 400, height: 300)

    func testFirstOpenCentersBelowMenuBarOnPreferredScreen() {
        let visible = secondary.divided(atDistance: 80, from: .minXEdge).remainder
        let frame = PreviewGeometry.restored(nil, visibleFrames: [visible, screen], initialCenterX: secondary.midX)
        XCTAssertEqual(frame.size, CGSize(width: 400, height: 300))
        XCTAssertEqual(frame.midX, secondary.midX)
        XCTAssertEqual(frame.maxY, secondary.maxY - 8)
    }

    func testSavedFrameSurvivesUntilDisplayIsDisconnected() {
        let saved = CGRect(x: -1100, y: 240, width: 480, height: 360)
        XCTAssertEqual(PreviewGeometry.restored(saved, visibleFrames: [screen, secondary]), saved)
        let recovered = PreviewGeometry.restored(saved, visibleFrames: [screen])
        XCTAssertTrue(screen.contains(recovered))
        XCTAssertEqual(recovered.size, saved.size)
    }

    func testWindowStraddlingDisplaysMovesToLargerIntersection() {
        let saved = CGRect(x: -300, y: 240, width: 400, height: 300)
        let frame = PreviewGeometry.restored(saved, visibleFrames: [screen, secondary])
        XCTAssertEqual(frame, saved.offsetBy(dx: -100, dy: 0))
    }

    func testResolutionChangeFitsOversizedPreviewWithoutStretching() {
        let saved = CGRect(x: 20, y: 10, width: 1600, height: 1200)
        let frame = PreviewGeometry.restored(saved, visibleFrames: [screen])
        XCTAssertTrue(screen.contains(frame))
        XCTAssertEqual(frame.size, CGSize(width: 1120, height: 840))
    }

    func testCornerDragKeepsOppositeCornerFixedAtMinimumSize() {
        let frame = PreviewGeometry.resized(
            initial, edges: [.minXEdge, .maxYEdge], delta: CGPoint(x: 500, y: -500), visibleFrame: screen
        )
        XCTAssertEqual(frame, CGRect(x: 600, y: 300, width: 200, height: 150))
    }

    func testSideDragKeepsOppositeEdgeAndVerticalCenter() {
        let frame = PreviewGeometry.resized(
            initial, edges: [.maxXEdge], delta: CGPoint(x: 120, y: 50), visibleFrame: screen
        )
        XCTAssertEqual(frame, CGRect(x: 400, y: 255, width: 520, height: 390))
    }

    func testBottomDragStopsAtScreenEdge() {
        for bottom in [40, 41, 42] {
            let visible = CGRect(x: 0, y: bottom, width: 1200, height: 840)
            let frame = PreviewGeometry.resized(
                initial, edges: [.minYEdge], delta: CGPoint(x: 0, y: -900), visibleFrame: visible
            )
            XCTAssertEqual(frame.minY, 42)
            XCTAssertEqual(frame.maxY, initial.maxY)
            XCTAssertEqual(frame.midX, initial.midX)
            XCTAssertEqual(frame.width * 3, frame.height * 4)
            XCTAssertTrue(visible.contains(frame))
        }
    }

    func testBottomDragStopsAtNearestSideWithoutMovingTopCenter() {
        for x in [secondary.minX + 40, secondary.maxX - 440] {
            let start = CGRect(x: x, y: 300, width: 400, height: 300)
            let frame = PreviewGeometry.resized(
                start, edges: [.minYEdge], delta: CGPoint(x: 80, y: -150), visibleFrame: secondary
            )
            XCTAssertEqual(frame.size, CGSize(width: 480, height: 360))
            XCTAssertEqual(frame.midX, start.midX)
            XCTAssertEqual(frame.maxY, start.maxY)
            XCTAssertTrue(secondary.contains(frame))
        }
    }

    func testBottomDragShrinksToMinimumWithoutMovingTopCenter() {
        let frame = PreviewGeometry.resized(
            initial, edges: [.minYEdge], delta: CGPoint(x: -100, y: 250), visibleFrame: screen
        )
        XCTAssertEqual(frame, CGRect(x: 500, y: 450, width: 200, height: 150))
    }

    @MainActor
    func testRepeatedBottomDragsPreserveTopCenterAfterWindowRounding() async {
        _ = NSApplication.shared
        let panel = PreviewPanel()
        panel.setFrame(initial, display: false)

        for _ in 0..<10 {
            for dy in [-20, 20] {
                let frame = PreviewGeometry.resized(
                    panel.frame, edges: [.minYEdge], delta: CGPoint(x: 0, y: dy), visibleFrame: screen
                )
                panel.setFrame(frame, display: false)
                let fitted = PreviewGeometry.restored(panel.frame, visibleFrames: [screen])
                panel.setFrame(fitted, display: false)
                XCTAssertEqual(panel.frame.midX, initial.midX)
                XCTAssertEqual(panel.frame.maxY, initial.maxY)
                XCTAssertEqual(panel.frame.width * 3, panel.frame.height * 4)
                if dy < 0 { XCTAssertGreaterThan(panel.frame.width, initial.width) }
            }
            XCTAssertEqual(panel.frame, initial)
        }
    }
}
