import Foundation

/// How big Rolla is on screen, in points. Whole multiples of the 48 px art keep it sharp.
enum PetSize: Int, CaseIterable {
    case small = 48, medium = 96, large = 144

    var title: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }
}

/// User preferences, saved in UserDefaults so they survive a restart.
/// (Start at login is not stored here: macOS itself keeps that, see AppDelegate.)
final class Settings {
    private let defaults = UserDefaults.standard

    private enum Key {
        static let visible = "visible", paused = "paused", size = "size"
        static let followCursor = "followCursor", walkOnWindows = "walkOnWindows", barkSound = "barkSound"
    }

    init() {
        defaults.register(defaults: [
            Key.visible: true, Key.paused: false, Key.size: PetSize.medium.rawValue,
            Key.followCursor: true, Key.walkOnWindows: true, Key.barkSound: true,
        ])
    }

    var isVisible: Bool {
        get { defaults.bool(forKey: Key.visible) }
        set { defaults.set(newValue, forKey: Key.visible) }
    }
    var isPaused: Bool {
        get { defaults.bool(forKey: Key.paused) }
        set { defaults.set(newValue, forKey: Key.paused) }
    }
    var size: PetSize {
        get { PetSize(rawValue: defaults.integer(forKey: Key.size)) ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: Key.size) }
    }
    var followCursor: Bool {
        get { defaults.bool(forKey: Key.followCursor) }
        set { defaults.set(newValue, forKey: Key.followCursor) }
    }
    var walkOnWindows: Bool {
        get { defaults.bool(forKey: Key.walkOnWindows) }
        set { defaults.set(newValue, forKey: Key.walkOnWindows) }
    }
    var barkSound: Bool {
        get { defaults.bool(forKey: Key.barkSound) }
        set { defaults.set(newValue, forKey: Key.barkSound) }
    }
}
