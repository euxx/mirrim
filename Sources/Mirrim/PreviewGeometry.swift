import CoreGraphics

enum PreviewGeometry {
    private static let heightPerWidth: CGFloat = 3.0 / 4.0
    private static let minimumWidth: CGFloat = 200

    static func restored(_ saved: CGRect?, visibleFrames: [CGRect], initialCenterX: CGFloat? = nil) -> CGRect {
        guard var screen = visibleFrames.first else { return saved ?? .zero }
        var overlap: CGFloat = 0
        if let saved {
            for candidate in visibleFrames {
                let intersection = candidate.intersection(saved)
                let area = intersection.width * intersection.height
                if area > overlap {
                    screen = candidate
                    overlap = area
                }
            }
        }

        let width = min(max(saved?.width ?? 400, minimumWidth), screen.width, screen.height / heightPerWidth)
        let height = width * heightPerWidth
        let origin = overlap > 0 ? saved?.origin : nil
        let x = origin?.x ?? (initialCenterX ?? screen.midX) - width / 2
        let y = origin?.y ?? screen.maxY - height - 8
        return clamped(CGRect(x: x, y: y, width: width, height: height), to: screen)
    }

    static func resized(
        _ initial: CGRect, edges: Set<CGRectEdge>, delta: CGPoint, visibleFrame screen: CGRect
    ) -> CGRect {
        let x: CGFloat = edges.contains(.minXEdge) ? -1 : edges.contains(.maxXEdge) ? 1 : 0
        let y: CGFloat = edges.contains(.minYEdge) ? -1 : edges.contains(.maxYEdge) ? 1 : 0
        guard x != 0 || y != 0 else { return initial }

        // Project the drag onto the allowed resize direction for a fixed aspect ratio.
        let dy = y * heightPerWidth
        var change = (delta.x * x + delta.y * dy) / (x * x + dy * dy)
        var available = screen.size
        if x == 0 && y < 0 {
            // Grow by 2 pt per side and 3 pt down so AppKit rounding cannot move the top center.
            let sideRoom = min(initial.minX - screen.minX, screen.maxX - initial.maxX)
            let bottomRoom = initial.minY - screen.minY
            let maxSteps = min(sideRoom / 2, bottomRoom / 3).rounded(.down)
            change = 4 * min((change / 4).rounded(), maxSteps)
        }
        if x < 0 { available.width = initial.maxX - screen.minX }
        if x > 0 { available.width = screen.maxX - initial.minX }
        if y < 0 { available.height = initial.maxY - screen.minY }
        if y > 0 { available.height = screen.maxY - initial.minY }
        let width = min(max(initial.width + change, minimumWidth), available.width, available.height / heightPerWidth)
        let height = width * heightPerWidth
        let frame = CGRect(
            x: initial.minX + (initial.width - width) * (1 - x) / 2,
            y: initial.minY + (initial.height - height) * (1 - y) / 2,
            width: width, height: height
        )
        return clamped(frame, to: screen)
    }

    private static func clamped(_ frame: CGRect, to screen: CGRect) -> CGRect {
        CGRect(
            x: min(max(frame.minX, screen.minX), screen.maxX - frame.width),
            y: min(max(frame.minY, screen.minY), screen.maxY - frame.height),
            width: frame.width, height: frame.height
        )
    }
}
