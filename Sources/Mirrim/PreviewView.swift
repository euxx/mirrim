import AppKit
import Symbols

@MainActor
final class PreviewView: NSView {
    var onMirror: (() -> Void)?
    var onDragEnd: (() -> Void)?
    var ignoresOutsideClicks: Bool { isPinned || drag != nil }

    private weak var cameraLayer: CALayer?
    private let mirrorButton = NSButton()
    private let pinButton = NSButton()
    private let resizeHandle = NSView()
    private let symbol = NSImageView()
    private let title = NSTextField(labelWithString: "")
    private let detail = NSTextField(wrappingLabelWithString: "")
    private let message = NSStackView()
    private let grip: CGFloat = 9
    private var isPinned = false
    private var drag: (frame: CGRect, start: CGPoint, edges: Set<CGRectEdge>, screen: CGRect)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 16
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.backgroundColor = NSColor(white: 0.095, alpha: 1).cgColor

        symbol.contentTintColor = .lightGray
        symbol.symbolConfiguration = .init(pointSize: 24, weight: .regular)
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.textColor = .white
        detail.font = .systemFont(ofSize: 12)
        detail.textColor = NSColor(white: 0.8, alpha: 1)
        detail.alignment = .center
        message.orientation = .vertical
        message.alignment = .centerX
        message.spacing = 7
        for view in [symbol, title, detail] { message.addArrangedSubview(view) }
        message.translatesAutoresizingMaskIntoConstraints = false
        addSubview(message)
        NSLayoutConstraint.activate([
            message.centerXAnchor.constraint(equalTo: centerXAnchor),
            message.centerYAnchor.constraint(equalTo: centerYAnchor),
            message.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.86),
        ])

        for button in [mirrorButton, pinButton] {
            button.isBordered = false
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleNone
            button.contentTintColor = .white
            button.wantsLayer = true
            button.layer?.cornerRadius = 17
            button.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
            button.layer?.borderWidth = 0.75
            button.layer?.borderColor = NSColor.white.withAlphaComponent(0.28).cgColor
            button.alphaValue = 0
            button.target = self
            addSubview(button)
        }
        mirrorButton.action = #selector(toggleMirror)
        pinButton.action = #selector(togglePin)
        updatePinButton()

        resizeHandle.wantsLayer = true
        resizeHandle.layer?.cornerRadius = 2
        resizeHandle.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.8).cgColor
        resizeHandle.layer?.borderWidth = 0.5
        resizeHandle.layer?.borderColor = NSColor.black.withAlphaComponent(0.35).cgColor
        resizeHandle.alphaValue = 0
        addSubview(resizeHandle)
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect, .enabledDuringMouseDrag],
                owner: self
            ))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func attach(_ cameraLayer: CALayer) {
        self.cameraLayer = cameraLayer
        cameraLayer.frame = bounds
        layer?.insertSublayer(cameraLayer, at: 0)
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        cameraLayer?.frame = bounds
        CATransaction.commit()
        mirrorButton.frame = CGRect(x: bounds.width - 46, y: 12, width: 34, height: 34)
        pinButton.frame = CGRect(x: bounds.width - 46, y: bounds.height - 46, width: 34, height: 34)
        resizeHandle.frame = CGRect(x: bounds.midX - 20, y: 3, width: 40, height: 4)
    }

    func display(_ state: Camera.State) {
        stopLoadingAnimation()
        cameraLayer?.isHidden = state != .live
        message.isHidden = state == .live
        title.isHidden = state == .loading
        detail.isHidden = state == .loading
        mirrorButton.isHidden = state != .live
        resizeHandle.isHidden = state != .live
        switch state {
        case .loading:
            symbol.image = NSImage(systemSymbolName: "camera.aperture", accessibilityDescription: "Starting camera")
            if #available(macOS 15, *), !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                symbol.addSymbolEffect(.rotate, options: .repeat(.periodic).speed(0.6))
            }
        case .denied:
            symbol.image = NSImage(systemSymbolName: "lock", accessibilityDescription: nil)
            title.stringValue = "Allow Camera Access"
            detail.stringValue = "In System Settings, go to Privacy & Security → Camera and turn on Mirrim."
        case .restricted:
            symbol.image = NSImage(systemSymbolName: "lock", accessibilityDescription: nil)
            title.stringValue = "Camera Restricted"
            detail.stringValue = "System restrictions block access to the camera."
        case .unavailable:
            symbol.image = NSImage(systemSymbolName: "video.slash", accessibilityDescription: nil)
            title.stringValue = "Camera Unavailable"
            detail.stringValue = "Check your camera connection and reopen the preview."
        case .live:
            break
        }
        updateHover()
    }

    func endPreview() {
        endDrag()
        stopLoadingAnimation()
        if isPinned {
            isPinned = false
            updatePinButton()
        }
    }

    private func stopLoadingAnimation() {
        if #available(macOS 15, *) {
            symbol.removeAllSymbolEffects(animated: false)
        }
    }

    @objc private func toggleMirror() {
        onMirror?()
    }

    @objc private func togglePin() {
        isPinned.toggle()
        updatePinButton()
        updateHover()
    }

    private func updatePinButton() {
        let label = isPinned ? "Unpin Preview" : "Pin Preview"
        setIcon(isPinned ? "pin.fill" : "pin", label: label, on: pinButton)
    }

    func updateMirrorButton(mirrored: Bool) {
        let name = "arrow.left.and.right.righttriangle.left.righttriangle.right" + (mirrored ? ".fill" : "")
        let label = mirrored ? "Turn Off Mirroring" : "Turn On Mirroring"
        setIcon(name, label: label, on: mirrorButton)
    }

    private func setIcon(_ name: String, label: String, on button: NSButton) {
        button.image = NSImage(systemSymbolName: name, accessibilityDescription: label)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .medium))
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    override func mouseEntered(with event: NSEvent) { updateHover() }
    override func mouseExited(with event: NSEvent) { updateHover() }

    private func updateHover() {
        let inside = window.map { bounds.contains(convert($0.mouseLocationOutsideOfEventStream, from: nil)) } ?? false
        let show = inside && drag == nil
        pinButton.isHidden = !message.isHidden && !isPinned
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            mirrorButton.animator().alphaValue = show ? 1 : 0
            resizeHandle.animator().alphaValue = show ? 1 : 0
            pinButton.animator().alphaValue = show ? 1 : (isPinned ? 0.6 : 0)
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let view = super.hitTest(point) else { return nil }
        return view === mirrorButton || view === pinButton ? view : self
    }

    override func mouseDown(with event: NSEvent) {
        guard let window, let screen = window.screen else { return }
        let location = convert(event.locationInWindow, from: nil)
        var edges: Set<CGRectEdge> = []
        if location.x < grip { edges.insert(.minXEdge) }
        if location.x > bounds.maxX - grip { edges.insert(.maxXEdge) }
        if location.y < grip { edges.insert(.minYEdge) }
        if location.y > bounds.maxY - grip { edges.insert(.maxYEdge) }
        drag = (window.frame, window.convertPoint(toScreen: event.locationInWindow), edges, screen.visibleFrame)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let drag else { return }
        let point = window.convertPoint(toScreen: event.locationInWindow)
        let delta = CGPoint(x: point.x - drag.start.x, y: point.y - drag.start.y)
        if drag.edges.isEmpty {
            window.setFrameOrigin(CGPoint(x: drag.frame.minX + delta.x, y: drag.frame.minY + delta.y))
        } else {
            let frame = PreviewGeometry.resized(drag.frame, edges: drag.edges, delta: delta, visibleFrame: drag.screen)
            window.setFrame(frame, display: true)
        }
    }

    override func mouseUp(with event: NSEvent) { endDrag() }

    private func endDrag() {
        guard drag != nil else { return }
        drag = nil
        onDragEnd?()
        updateHover()
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        let xs = [0, grip, bounds.width - grip, bounds.width]
        let ys = [0, grip, bounds.height - grip, bounds.height]
        let cursors: [[NSCursor?]]
        if #available(macOS 15, *) {
            func resize(_ position: NSCursor.FrameResizePosition) -> NSCursor {
                .frameResize(position: position, directions: .all)
            }
            cursors = [
                [resize(.bottomLeft), resize(.bottom), resize(.bottomRight)],
                [resize(.left), nil, resize(.right)],
                [resize(.topLeft), resize(.top), resize(.topRight)],
            ]
        } else {
            let side = NSCursor.resizeLeftRight
            let vertical = NSCursor.resizeUpDown
            cursors = [[side, vertical, side], [side, nil, side], [side, vertical, side]]
        }
        for (y, row) in cursors.enumerated() {
            for (x, cursor) in row.enumerated() {
                guard let cursor else { continue }
                let rect = CGRect(x: xs[x], y: ys[y], width: xs[x + 1] - xs[x], height: ys[y + 1] - ys[y])
                addCursorRect(rect, cursor: cursor)
            }
        }
    }
}
