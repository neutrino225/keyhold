import Foundation
import Observation
import ServiceManagement

/// How long the keyboard stays locked before unlocking itself.
enum AutoUnlock: Int, CaseIterable, Identifiable {
    case off = 0
    case thirtySeconds = 30
    case oneMinute = 60
    case twoMinutes = 120
    case fiveMinutes = 300

    var id: Int { rawValue }

    var delay: TimeInterval? { self == .off ? nil : TimeInterval(rawValue) }

    var title: String {
        switch self {
        case .off: "Off"
        case .thirtySeconds: "30 Seconds"
        case .oneMinute: "1 Minute"
        case .twoMinutes: "2 Minutes"
        case .fiveMinutes: "5 Minutes"
        }
    }
}

/// User preferences, persisted in `UserDefaults`, plus the login item.
@MainActor
@Observable
final class Preferences {
    private enum Key {
        static let autoUnlock = "autoUnlockSeconds"
        static let playSounds = "playSounds"
    }

    var autoUnlock: AutoUnlock {
        didSet {
            UserDefaults.standard.set(autoUnlock.rawValue, forKey: Key.autoUnlock)
            onAutoUnlockChange?(autoUnlock)
        }
    }

    var playSounds: Bool {
        didSet { UserDefaults.standard.set(playSounds, forKey: Key.playSounds) }
    }

    private(set) var launchesAtLogin = SMAppService.mainApp.status == .enabled

    @ObservationIgnored var onAutoUnlockChange: ((AutoUnlock) -> Void)?

    init() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: [
            Key.autoUnlock: AutoUnlock.twoMinutes.rawValue,
            Key.playSounds: true,
        ])
        autoUnlock = AutoUnlock(rawValue: defaults.integer(forKey: Key.autoUnlock)) ?? .twoMinutes
        playSounds = defaults.bool(forKey: Key.playSounds)
    }

    /// Registers or removes the login item.
    func setLaunchesAtLogin(_ enabled: Bool) throws {
        defer { launchesAtLogin = SMAppService.mainApp.status == .enabled }
        if enabled {
            try SMAppService.mainApp.register()
            // macOS can require the user to approve the item by hand.
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
