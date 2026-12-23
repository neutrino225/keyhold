/// Synthetic keyboard events, laid out like the ones macOS sends.
enum Keys {
    static let none = KeyEvent.modifiers([], keyCode: CommandKeyCode.left)

    static func commands(left: Bool, right: Bool, changed: UInt16) -> KeyEvent {
        var flags: Modifiers = []
        if left { flags.formUnion([.command, .leftCommand]) }
        if right { flags.formUnion([.command, .rightCommand]) }
        return .modifiers(flags, keyCode: changed)
    }

    static let leftDown = commands(left: true, right: false, changed: CommandKeyCode.left)
    static let rightDownAfterLeft = commands(left: true, right: true, changed: CommandKeyCode.right)
    static let leftUpRightHeld = commands(left: false, right: true, changed: CommandKeyCode.left)
    static let rightUpLeftHeld = commands(left: true, right: false, changed: CommandKeyCode.right)

    static let a: UInt16 = 0
    static let aDown = KeyEvent.keyDown(code: a, isRepeat: false)
    static let aRepeat = KeyEvent.keyDown(code: a, isRepeat: true)
    static let aUp = KeyEvent.keyUp(code: a)
}
