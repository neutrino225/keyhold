import AppKit
import Observation

/// Connects the lock to the event tap, the window, sounds and permission changes.
@MainActor
@Observable
final class AppController {
    let preferences: Preferences
    let lock: KeyboardLock
    private(set) var isTrusted = Permissions.isTrusted

    @ObservationIgnored private let sounds = Sounds(holdDuration: ChordDetector.holdDuration)
    @ObservationIgnored private var tap: EventTap?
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
        tap = EventTap(
            handler: { [lock] in lock.handle($0) },
            onInterruption: { [lock] in lock.resetChord() }
        )
        lock.onPhaseChange = { [weak self] old, new in self?.phaseDidChange(from: old, to: new) }
        lock.onCommandPress = { [weak self] isLeft in
            // This runs inside the event tap callback, so the sound waits its turn.
            DispatchQueue.main.async {
                guard let self, self.preferences.playSounds else { return }
                self.sounds.keyDown(isLeft ? .left : .right)
            }
        }
        preferences.onAutoUnlockChange = { [lock] in lock.autoUnlockDelay = $0.delay }
        unlockWhenSessionLeaves()
        monitorPermission()
    }

    /// Locks or unlocks without the ⌘ + ⌘ hold. The window only offers Unlock;
    /// this is otherwise used by the end-to-end test. Locking is refused unless
    /// the tap is running, so the window never lies.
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
    #endif

    /// The app's single window, handed over by `MainView` once it is on screen.
    /// The window the main view last reported being in. It can be stale or
    /// missing, so use `lockWindow` to act on the window.
    @ObservationIgnored weak var mainWindow: NSWindow?

    /// The window to bring forward when locking: the one the main view reported
    /// if it is still on screen or in the Dock, otherwise any ordinary window.
    var lockWindow: NSWindow? {
        func isUsable(_ window: NSWindow) -> Bool {
            (window.isVisible || window.isMiniaturized) && window.canBecomeMain
        }
        if let mainWindow, isUsable(mainWindow) { return mainWindow }
        return NSApp.windows.first(where: isUsable)
    }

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
        guard wasLocked != isLocked else {
            // The ring started or was let go early; a completed hold is handled below.
            DispatchQueue.main.async { [weak self] in
                guard let self, self.preferences.playSounds else { return }
                switch new {
                case .arming: self.sounds.holdBegan(unlocking: false)
                case .disarming: self.sounds.holdBegan(unlocking: true)
                case .idle, .locked: self.sounds.holdCancelled()
                }
            }
            return
        }
        // This can run inside the event tap callback, so defer the slow work.
        DispatchQueue.main.async { [weak self] in
            self?.presentLockState(isLocked)
        }
    }

    private func presentLockState(_ isLocked: Bool) {
        if let window = lockWindow {
            if isLocked {
                // The window is the way out, so bring it where it can be clicked.
                if window.isMiniaturized { window.deminiaturize(nil) }
                window.level = .floating
                NSApp.activate()
                window.makeKeyAndOrderFront(nil)
            } else {
                window.level = .normal
            }
        }
        // Felt only with a finger on the trackpad; harmless otherwise.
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        if preferences.playSounds { sounds.finished(locked: isLocked) }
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
        case .arming, .disarming: interval = 1.0 / 60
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
