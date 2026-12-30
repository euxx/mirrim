import CoreGraphics
import Foundation

struct Preferences {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: ["mirrored": true])
    }

    var mirrored: Bool {
        get { defaults.bool(forKey: "mirrored") }
        nonmutating set { defaults.set(newValue, forKey: "mirrored") }
    }

    var frame: CGRect? {
        get {
            guard let string = defaults.string(forKey: "previewFrame") else { return nil }
            let rect = NSRectFromString(string)
            return rect.isEmpty ? nil : rect
        }
        nonmutating set { defaults.set(newValue.map(NSStringFromRect), forKey: "previewFrame") }
    }
}
