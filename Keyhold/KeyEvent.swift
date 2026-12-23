/// A keyboard event reduced to the plain values the lock logic needs.
enum KeyEvent: Equatable, Sendable {
    case keyDown(code: UInt16, isRepeat: Bool)
    case keyUp(code: UInt16)
    /// A modifier changed. `modifiers` is the complete state *after* the change.
    case modifiers(Modifiers, keyCode: UInt16)
    /// A media / brightness / volume key.
    case mediaKey(isDown: Bool)
}

/// Modifier state, using the same bit layout as `CGEventFlags`.
struct Modifiers: OptionSet, Hashable, Sendable {
    let rawValue: UInt64

    static let shift = Modifiers(rawValue: 0x0002_0000)
    static let control = Modifiers(rawValue: 0x0004_0000)
    static let option = Modifiers(rawValue: 0x0008_0000)
    static let command = Modifiers(rawValue: 0x0010_0000)
    static let function = Modifiers(rawValue: 0x0080_0000)

    /// Device-dependent bits that tell the two ⌘ keys apart.
    static let leftCommand = Modifiers(rawValue: 0x08)
    static let rightCommand = Modifiers(rawValue: 0x10)
    /// Device-dependent bits for the left and right Shift, Control and Option keys.
    private static let otherSides = Modifiers(rawValue: 0x01 | 0x02 | 0x04 | 0x20 | 0x40 | 0x2000)

    /// Every bit that means "a key is physically held". Caps Lock is left out
    /// because it is a toggle that stays set, and would otherwise block the chord.
    static let held: Modifiers = [
        .shift, .control, .option, .command, .function, .leftCommand, .rightCommand, .otherSides,
    ]
}

/// Virtual key codes of the two ⌘ keys.
enum CommandKeyCode {
    static let left: UInt16 = 55
    static let right: UInt16 = 54
}
