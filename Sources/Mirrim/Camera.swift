@preconcurrency import AVFoundation

@MainActor
final class Camera {
    enum State {
        case loading, live, denied, restricted, unavailable
    }

    // A quick reopen must wait for the previous session to finish stopping.
    private static let queue = DispatchQueue(label: "Mirrim.camera", qos: .userInitiated)
    private let session = AVCaptureSession()
    private var observers: [NSObjectProtocol] = []
    private var active = false

    let previewLayer: AVCaptureVideoPreviewLayer
    var onStateChange: ((State) -> Void)?
    private(set) var isRequestingAccess = false

    init() {
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
    }

    func start(mirrored: Bool) {
        guard !active else { return }
        active = true
        onStateChange?(.loading)

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure(mirrored: mirrored)
        case .notDetermined:
            isRequestingAccess = true
            Task { [weak self] in
                let granted = await AVCaptureDevice.requestAccess(for: .video)
                guard let self, self.active else { return }
                self.isRequestingAccess = false
                if granted {
                    self.configure(mirrored: mirrored)
                } else {
                    let status = AVCaptureDevice.authorizationStatus(for: .video)
                    self.onStateChange?(status == .restricted ? .restricted : .denied)
                }
            }
        case .restricted:
            onStateChange?(.restricted)
        default:
            onStateChange?(.denied)
        }
    }

    func stop() {
        active = false
        onStateChange = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        previewLayer.removeFromSuperlayer()
        Self.queue.async { [session, self] in
            session.stopRunning()
            session.inputs.forEach(session.removeInput)
            DispatchQueue.main.async {
                self.previewLayer.session = nil
            }
        }
    }

    func setMirrored(_ mirrored: Bool) {
        guard let connection = previewLayer.connection else { return }
        if connection.isVideoMirroringSupported {
            previewLayer.setAffineTransform(.identity)
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = mirrored
        } else {
            previewLayer.setAffineTransform(CGAffineTransform(scaleX: mirrored ? -1 : 1, y: 1))
        }
    }

    private nonisolated static func prepareInput(in session: AVCaptureSession) -> AVCaptureDevice? {
        guard let device = AVCaptureDevice.default(for: .video), device.isConnected,
            let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input)
        else { return nil }

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.addInput(input)
        if session.canSetSessionPreset(.hd1920x1080) {
            session.sessionPreset = .hd1920x1080
        }
        return device
    }

    private func configure(mirrored: Bool) {
        Self.queue.async { [weak self, session] in
            let device = Self.prepareInput(in: session)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.active else { return }
                guard let device, self.previewLayer.connection != nil else {
                    self.onStateChange?(.unavailable)
                    return
                }
                self.observeSession(device: device)
                self.setMirrored(mirrored)
                Self.queue.async { session.startRunning() }
            }
        }
    }

    private func observeSession(device: AVCaptureDevice) {
        func observe(_ name: Notification.Name, from object: AnyObject, state: State) {
            let observer = NotificationCenter.default.addObserver(forName: name, object: object, queue: nil) {
                [weak self] _ in
                DispatchQueue.main.async { [weak self] in
                    self?.onStateChange?(state)
                }
            }
            observers.append(observer)
        }
        observe(AVCaptureSession.didStartRunningNotification, from: session, state: .live)
        observe(AVCaptureSession.interruptionEndedNotification, from: session, state: .live)
        observe(AVCaptureSession.wasInterruptedNotification, from: session, state: .unavailable)
        observe(AVCaptureSession.runtimeErrorNotification, from: session, state: .unavailable)
        observe(AVCaptureSession.didStopRunningNotification, from: session, state: .unavailable)
        observe(AVCaptureDevice.wasDisconnectedNotification, from: device, state: .unavailable)
    }
}
