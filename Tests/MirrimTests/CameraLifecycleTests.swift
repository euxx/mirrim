import AVFoundation
import XCTest

@testable import Mirrim

final class CameraLifecycleTests: XCTestCase {
    @MainActor
    func testStoppingDetachesLayerAndReleasesSessionWithoutAffectingNextPreview() async throws {
        let container = CALayer()
        var first: Camera? = Camera()
        let oldLayer = try XCTUnwrap(first?.previewLayer)
        let sessionReleased = { [weak session = oldLayer.session] in session == nil }
        XCTAssertFalse(sessionReleased())
        container.addSublayer(oldLayer)

        first?.stop()
        first = nil
        XCTAssertNil(oldLayer.superlayer)

        let next = Camera()
        container.addSublayer(next.previewLayer)
        defer { next.stop() }
        for _ in 0..<100 {
            if sessionReleased() { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }

        XCTAssertNil(oldLayer.session)
        XCTAssertTrue(sessionReleased())
        XCTAssertTrue(next.previewLayer.superlayer === container)
        XCTAssertNotNil(next.previewLayer.session)
    }
}
