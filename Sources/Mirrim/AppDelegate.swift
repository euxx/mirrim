import AppKit
import ServiceManagement

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var preview: PreviewPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = statusItem.button else { return }
        button.image = Self.mirrorIcon()
        button.setAccessibilityLabel("Mirrim")
        button.target = self
        button.action = #selector(clickStatusItem)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(
                self, selector: #selector(sessionInactive(_:)), name: name, object: nil
            )
        }
    }

    @objc private func clickStatusItem() {
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            preview?.dismiss()
            statusItem.menu = makeStatusMenu()
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else if let preview, preview.isVisible {
            preview.dismiss()
        } else {
            if preview == nil { preview = PreviewPanel() }
            preview?.show()
        }
    }

    private func makeStatusMenu() -> NSMenu {
        let menu = NSMenu()
        let status = SMAppService.mainApp.status
        let login = menu.addItem(
            withTitle: status == .requiresApproval ? "Launch at Login…" : "Launch at Login",
            action: #selector(toggleLaunchAtLogin(_:)), keyEquivalent: ""
        )
        login.target = self
        login.state = status == .enabled ? .on : .off
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Mirrim", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        let service = SMAppService.mainApp
        let enable = sender.state != .on
        guard enable != (service.status == .enabled) else { return }
        do {
            if !enable {
                try service.unregister()
            } else if service.status != .requiresApproval {
                try service.register()
            }
        } catch {
            if service.status != .requiresApproval {
                let alert = NSAlert()
                alert.messageText = "Couldn’t Change Launch at Login"
                alert.informativeText = "Check Mirrim in System Settings → General → Login Items."
                alert.runModal()
                return
            }
        }

        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    @objc private func sessionInactive(_ notification: Notification) {
        preview?.dismiss()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        preview?.fitToScreens()
    }

    func applicationWillTerminate(_ notification: Notification) {
        preview?.dismiss()
    }

    private static func mirrorIcon() -> NSImage {
        let icon = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            let rim = NSBezierPath(
                roundedRect: NSRect(x: 3.25, y: 5.25, width: 11.5, height: 11.5),
                xRadius: 2.5, yRadius: 2.5
            )
            rim.lineWidth = 1.5
            rim.stroke()

            let handle = NSBezierPath()
            handle.lineCapStyle = .round
            handle.lineWidth = 2.5
            handle.move(to: NSPoint(x: 9, y: 4.5))
            handle.line(to: NSPoint(x: 9, y: 1.75))
            handle.stroke()

            let shine = NSBezierPath()
            shine.lineWidth = 1.25
            shine.lineCapStyle = .round
            shine.move(to: NSPoint(x: 6.5, y: 10))
            shine.line(to: NSPoint(x: 9.75, y: 13.75))
            shine.move(to: NSPoint(x: 8.5, y: 8.5))
            shine.line(to: NSPoint(x: 11.25, y: 11.75))
            shine.stroke()
            return true
        }
        icon.isTemplate = true
        return icon
    }
}
