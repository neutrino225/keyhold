import AppKit
import Observation

/// Connects the lock to the event tap, the HUD, sounds and permission changes.
@MainActor
@Observable
final class AppController {
    let preferences: Preferences
    let lock: KeyboardLock
    private(set) var isTrusted = Permissions.isTrusted

    @ObservationIgnored private var tap: EventTap?
    @ObservationIgnored private var hud: LockHUDPanel?
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private var permissionMonitor: Task<Void, Never>?

    init() {
        let preferences = Preferences()
        self.preferences = preferences
        lock = KeyboardLock(autoUnlockDelay: preferences.autoUnlock.delay) {
            ProcessInfo.processInfo.systemUptime
        }
    }

    func start() {
        hud = LockHUDPanel(lock: lock)
        tap = EventTap(
            handler: { [lock] in lock.handle($0) },
            onInterruption: { [lock] in lock.resetChord() }
        )
        lock.onPhaseChange = { [weak self] old, new in self?.phaseDidChange(from: old, to: new) }
        preferences.onAutoUnlockChange = { [lock] in lock.autoUnlockDelay = $0.delay }
        unlockWhenSessionLeaves()
        monitorPermission()
    }

    /// Locking is refused unless the tap is running, so the HUD never lies.
    func toggleLock() {
        if lock.isLocked {
            lock.unlock()
        } else if tap?.isRunning == true {
            lock.lock()
        }
    }

    #if DEBUG
    /// State the end-to-end self-test inspects. Debug builds only.
    var isTapRunning: Bool { tap?.isRunning == true }
    var hudPanel: LockHUDPanel? { hud }
    #endif

    // MARK: - Permission

    private func monitorPermission() {
        permissionMonitor = Task { [weak self] in
            while !Task.isCancelled {
                self?.syncPermission()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// Creates the tap once access appears, and unlocks if it goes away.
    private func syncPermission() {
        let trusted = Permissions.isTrusted
        if trusted != isTrusted { isTrusted = trusted }
        guard let tap else { return }
        if trusted {
            if !tap.isRunning { _ = tap.start() }
        } else {
            tap.stop()
            lock.resetChord()
            lock.unlock()
        }
    }

    // MARK: - Lock effects

    private func phaseDidChange(from old: KeyboardLock.Phase, to new: KeyboardLock.Phase) {
        scheduleTicks(for: new)

        let wasLocked = old == .locked || old == .disarming
        let isLocked = lock.isLocked
        guard wasLocked != isLocked else { return }
        // This can run inside the event tap callback, so defer the slow work.
        DispatchQueue.main.async { [weak self] in
            self?.presentLockState(isLocked)
        }
    }

    private func presentLockState(_ isLocked: Bool) {
        if isLocked {
            hud?.show()
        } else {
            hud?.hide()
        }
        if preferences.playSounds {
            NSSound(named: isLocked ? "Tink" : "Pop")?.play()
        }
        NSAccessibility.post(
            element: NSApplication.shared,
            notification: .announcementRequested,
            userInfo: [
                .announcement: isLocked ? "Keyboard locked" : "Keyboard unlocked",
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ]
        )
    }

    /// Runs a timer only while something is time-dependent.
    private func scheduleTicks(for phase: KeyboardLock.Phase) {
        ticker?.invalidate()
        ticker = nil
        let interval: TimeInterval
        switch phase {
        case .idle: return
        case .arming, .disarming: interval = 1.0 / 30
        case .locked: interval = 0.25
        }
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.lock.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    /// Sleeping or switching user ends the lock, so nobody returns to a dead keyboard.
    private func unlockWhenSessionLeaves() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.lock.unlock() }
            }
        }
    }
}
