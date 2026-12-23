/// Decides whether each event reaches the system.
///
/// While locked everything is swallowed with one exception: the *release* of a
/// key or modifier whose press was already delivered. Swallowing those would
/// leave apps believing the key is still held (for instance turning every click
/// into a ⌘-click after locking with the chord).
struct KeyGate {
    private var deliveredKeys: Set<UInt16> = []
    private var deliveredModifiers: Modifiers = []

    mutating func shouldDeliver(_ event: KeyEvent, isLocked: Bool) -> Bool {
        switch event {
        case let .keyDown(code, _):
            if isLocked { return false }
            deliveredKeys.insert(code)
            return true
        case let .keyUp(code):
            let wasDown = deliveredKeys.remove(code) != nil
            return !isLocked || wasDown
        case let .modifiers(modifiers, _):
            let held = modifiers.intersection(.held)
            if isLocked, !held.isStrictSubset(of: deliveredModifiers) { return false }
            deliveredModifiers = held
            return true
        case .mediaKey:
            return !isLocked
        }
    }
}
