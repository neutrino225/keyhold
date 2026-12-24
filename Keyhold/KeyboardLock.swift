import Foundation
import Observation

/// The lock state machine: idle → arming → locked → disarming.
///
/// It owns no timers and touches no system APIs. Events come in through
/// `handle(_:)`, time advances through `tick()`, and the clock is injected.
@MainActor
@Observable
final class KeyboardLock {
    enum Phase: Equatable {
        case idle
        /// Both ⌘ keys held while unlocked.
        case arming
        case locked
        /// Both ⌘ keys held while locked.
        case disarming
    }

    private(set) var phase = Phase.idle
    /// Presses swallowed during the current (or last) lock.
    private(set) var blockedCount = 0
    /// Whole seconds until auto-unlock, or `nil` when unlocked or the timer is off.
    private(set) var secondsRemaining: Int?
    /// Progress of the ⌘ + ⌘ hold, from 0 to 1.
    private(set) var holdProgress = 0.0

    /// Whether each ⌘ key is held right now, so the window can show it pressed.
    private(set) var leftCommandDown = false
    private(set) var rightCommandDown = false

    var isLocked: Bool { phase == .locked || phase == .disarming }

    /// Auto-unlock delay, or `nil` for never. Changing it while locked applies
    /// relative to the moment of locking.
    var autoUnlockDelay: TimeInterval? {
        didSet { refresh() }
    }

    @ObservationIgnored var onPhaseChange: ((_ old: Phase, _ new: Phase) -> Void)?
    /// Called when a ⌘ key goes down: `true` for the left one.
    @ObservationIgnored var onCommandPress: ((_ isLeft: Bool) -> Void)?

    @ObservationIgnored private let now: () -> TimeInterval
    @ObservationIgnored private var detector = ChordDetector()
    @ObservationIgnored private var gate = KeyGate()
    @ObservationIgnored private var lockedAt: TimeInterval?
    @ObservationIgnored private var heldModifiers: Modifiers = []

    init(autoUnlockDelay: TimeInterval? = nil, now: @escaping () -> TimeInterval) {
        self.autoUnlockDelay = autoUnlockDelay
        self.now = now
    }

    /// Processes one event. Returns whether it should reach the system.
    /// Called from the event tap, so it must stay cheap.
    func handle(_ event: KeyEvent) -> Bool {
        detector.handle(event, at: now())
        let deliver = gate.shouldDeliver(event, isLocked: isLocked)
        let isPress = registerPress(event)
        if !deliver, isPress { blockedCount += 1 }
        refresh()
        return deliver
    }

    /// Fires the chord and auto-unlock when due.
    func tick() {
        let time = now()
        if detector.fire(at: time) {
            if isLocked { unlock() } else { lock() }
        } else if let deadline, time >= deadline {
            unlock()
        }
        refresh()
    }

    func lock() {
        guard !isLocked else { return }
        lockedAt = now()
        blockedCount = 0
        refresh()
    }

    func unlock() {
        guard isLocked else { return }
        lockedAt = nil
        refresh()
    }

    /// Drops partially tracked chord state after events may have been lost.
    func resetChord() {
        detector.reset()
        refresh()
    }

    /// Whether the event is a fresh key press (not a release or autorepeat).
    private func registerPress(_ event: KeyEvent) -> Bool {
        switch event {
        case let .keyDown(_, isRepeat):
            return !isRepeat
        case .keyUp:
            return false
        case let .mediaKey(isDown):
            return isDown
        case let .modifiers(modifiers, _):
            let held = modifiers.intersection(.held)
            defer { heldModifiers = held }
            return !held.subtracting(heldModifiers).isEmpty
        }
    }

    private var deadline: TimeInterval? {
        guard let lockedAt, let autoUnlockDelay else { return nil }
        return lockedAt + autoUnlockDelay
    }

    /// Derives the published values, writing only what changed.
    private func refresh() {
        let time = now()

        if detector.leftDown != leftCommandDown {
            leftCommandDown = detector.leftDown
            if leftCommandDown { onCommandPress?(true) }
        }
        if detector.rightDown != rightCommandDown {
            rightCommandDown = detector.rightDown
            if rightCommandDown { onCommandPress?(false) }
        }

        let progress = detector.progress(at: time)
        if progress != holdProgress { holdProgress = progress }

        let remaining = deadline.map { max(Int(($0 - time).rounded(.up)), 0) }
        if remaining != secondsRemaining { secondsRemaining = remaining }

        let newPhase: Phase = switch (lockedAt != nil, detector.isArming) {
        case (false, false): .idle
        case (false, true): .arming
        case (true, false): .locked
        case (true, true): .disarming
        }
        if newPhase != phase {
            let oldPhase = phase
            phase = newPhase
            onPhaseChange?(oldPhase, newPhase)
        }
    }
}
