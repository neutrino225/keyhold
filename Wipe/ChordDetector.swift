import Foundation

/// Detects the "hold both ⌘ keys" gesture. Pure logic: time is passed in.
struct ChordDetector {
    static let holdDuration: TimeInterval = 2

    private enum State: Equatable {
        case idle
        case arming(since: TimeInterval)
        /// Fired or spoiled; both ⌘ keys must be released before it can arm again.
        case spent
    }

    private var state = State.idle
    /// Whether each ⌘ key is physically held, for showing the keys on screen.
    private(set) var leftDown = false
    private(set) var rightDown = false
    private var otherModifierDown = false
    private var heldKeys: Set<UInt16> = []

    var isArming: Bool {
        if case .arming = state { true } else { false }
    }

    /// How far through the hold we are, from 0 to 1.
    func progress(at time: TimeInterval) -> Double {
        guard case let .arming(since) = state else { return 0 }
        return min(max((time - since) / Self.holdDuration, 0), 1)
    }

    mutating func handle(_ event: KeyEvent, at time: TimeInterval) {
        var spoils = false
        switch event {
        case let .keyDown(code, _):
            heldKeys.insert(code)
            spoils = true
        case let .keyUp(code):
            heldKeys.remove(code)
        case let .mediaKey(isDown):
            spoils = isDown
        case let .modifiers(modifiers, keyCode):
            updateCommands(modifiers, keyCode: keyCode)
            otherModifierDown = !modifiers.isDisjoint(with: [.shift, .control, .option, .function])
            // A change to any key other than ⌘ (including Caps Lock) spoils the hold.
            spoils = keyCode != CommandKeyCode.left && keyCode != CommandKeyCode.right
            // Self-heal: if a key-up was ever missed, releasing all modifiers
            // forgets the stale key so the chord can never stay blocked.
            if modifiers.isDisjoint(with: .held) { heldKeys.removeAll() }
        }
        advance(spoiled: spoils, at: time)
    }

    /// Returns `true` exactly once when both ⌘ keys have been held long enough.
    mutating func fire(at time: TimeInterval) -> Bool {
        guard case let .arming(since) = state, time - since >= Self.holdDuration else { return false }
        state = .spent
        return true
    }

    /// Forgets everything; used when events may have been missed.
    mutating func reset() {
        self = ChordDetector()
    }

    private mutating func updateCommands(_ modifiers: Modifiers, keyCode: UInt16) {
        if !modifiers.contains(.command) {
            leftDown = false
            rightDown = false
        } else if !modifiers.isDisjoint(with: [.leftCommand, .rightCommand]) {
            leftDown = modifiers.contains(.leftCommand)
            rightDown = modifiers.contains(.rightCommand)
        } else if keyCode == CommandKeyCode.left {
            // No side bits (some remappers strip them): fall back to the key code.
            leftDown.toggle()
        } else if keyCode == CommandKeyCode.right {
            rightDown.toggle()
        }
    }

    private mutating func advance(spoiled: Bool, at time: TimeInterval) {
        let anyCommand = leftDown || rightDown
        let chordHeld = leftDown && rightDown && heldKeys.isEmpty && !otherModifierDown

        if !anyCommand {
            state = .idle
        } else if spoiled {
            state = .spent
        } else if chordHeld, state == .idle {
            state = .arming(since: time)
        } else if !chordHeld, isArming {
            state = .idle
        }
    }
}
