import AppKit

@MainActor
final class PreviewPanel: NSPanel {
    private let preferences = Preferences()
    private var camera: Camera?
    private let preview = PreviewView()
    private var outsideMonitor: Any?

    override var canBecomeKey: Bool { true }

    init() {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        title = "Mirrim"
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        contentView = preview
        preview.onMirror = { [weak self] in
            guard let self else { return }
            let mirrored = !preferences.mirrored
            preferences.mirrored = mirrored
            preview.updateMirrorButton(mirrored: mirrored)
            camera?.setMirrored(mirrored)
        }
        preview.onDragEnd = { [weak self] in self?.fitToScreens() }
    }

    func show() {
        guard camera == nil else { return }
        setFrame(restoredFrame(preferences.frame), display: true)
        let camera = Camera()
        self.camera = camera
        preview.attach(camera.previewLayer)
        camera.onStateChange = { [weak self] state in
            self?.preview.display(state)
        }
        let mirrored = preferences.mirrored
        preview.updateMirrorButton(mirrored: mirrored)
        camera.start(mirrored: mirrored)
        makeKeyAndOrderFront(nil)

        // Clicks on the status item and preview are local, so they bypass this monitor.
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            guard let self, self.camera?.isRequestingAccess == false, !self.preview.ignoresOutsideClicks else { return }
            self.dismiss()
        }
    }

    func dismiss() {
        guard let camera else { return }
        if let outsideMonitor {
            NSEvent.removeMonitor(outsideMonitor)
            self.outsideMonitor = nil
        }
        preview.endPreview()
        orderOut(nil)
        camera.stop()
        self.camera = nil
    }

    override func cancelOperation(_ sender: Any?) {
        dismiss()
    }

    func fitToScreens() {
        guard isVisible else { return }
        setFrame(restoredFrame(frame), display: true)
        preferences.frame = frame
    }

    private func restoredFrame(_ saved: CGRect?) -> CGRect {
        let screens = NSScreen.screens
        let builtIn = screens.first { screen in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            else { return false }
            return CGDisplayIsBuiltin(id) != 0
        }
        guard let preferred = builtIn ?? NSScreen.main ?? screens.first else { return saved ?? .zero }
        let frames = [preferred.visibleFrame] + screens.filter { $0 != preferred }.map(\.visibleFrame)
        // A side Dock can offset the usable area from the physical camera.
        return PreviewGeometry.restored(
            saved, visibleFrames: frames, initialCenterX: saved == nil ? preferred.frame.midX : nil
        )
    }
}
