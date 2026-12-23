import AppKit
import CoreGraphics

/// A thin wrapper around `CGEventTap`. It translates events into `KeyEvent`
/// values and asks the handler whether to deliver them. It knows nothing about UI.
///
/// The tap is serviced by the main run loop: the callback only updates a few
/// values, and reading media-key events through `NSEvent` is only safe there.
@MainActor
final class EventTap {
    /// Returns whether the event should reach the system.
    private let handler: (KeyEvent) -> Bool
    /// Called after macOS disabled the tap, since events may have been missed.
    private let onInterruption: () -> Void

    private var port: CFMachPort?
    private var source: CFRunLoopSource?

    var isRunning: Bool { port != nil }

    init(handler: @escaping (KeyEvent) -> Bool, onInterruption: @escaping () -> Void) {
        self.handler = handler
        self.onInterruption = onInterruption
    }

    /// Creates the tap. Returns `false` if macOS refuses (no Accessibility access).
    /// The owner must keep this object alive until `stop()`.
    func start() -> Bool {
        guard port == nil else { return true }
        // 14 is NX_SYSDEFINED (media keys), which `CGEventType` does not name.
        let types: [UInt32] = [
            CGEventType.keyDown.rawValue,
            CGEventType.keyUp.rawValue,
            CGEventType.flagsChanged.rawValue,
            14,
        ]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1) }
        guard
            let newPort = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: Self.callback,
                userInfo: Unmanaged.passUnretained(self).toOpaque()
            )
        else { return false }
        guard let newSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newPort, 0) else {
            CFMachPortInvalidate(newPort)
            return false
        }
        // Common modes keep the tap serviced while menus are tracking.
        CFRunLoopAddSource(CFRunLoopGetMain(), newSource, .commonModes)
        CGEvent.tapEnable(tap: newPort, enable: true)
        port = newPort
        source = newSource
        return true
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let port {
            CGEvent.tapEnable(tap: port, enable: false)
            CFMachPortInvalidate(port)
        }
        port = nil
        source = nil
    }

    private func recover() {
        // Re-enabling a tap after Accessibility was revoked can stall all input,
        // so tear it down instead; the permission monitor recreates it later.
        if let port, Permissions.isTrusted {
            CGEvent.tapEnable(tap: port, enable: true)
        } else {
            stop()
        }
        onInterruption()
    }

    private static let callback: CGEventTapCallBack = { _, type, event, userInfo in
        let passThrough = Unmanaged.passUnretained(event)
        guard let userInfo else { return passThrough }
        let tap = Unmanaged<EventTap>.fromOpaque(userInfo).takeUnretainedValue()

        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            MainActor.assumeIsolated { tap.recover() }
            return passThrough
        }
        guard let keyEvent = KeyEvent(type: type, event: event) else { return passThrough }
        let deliver = MainActor.assumeIsolated { tap.handler(keyEvent) }
        return deliver ? passThrough : nil
    }
}

private extension KeyEvent {
    /// `nil` for events the lock has no interest in, which always pass through.
    init?(type: CGEventType, event: CGEvent) {
        let code = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
        switch type {
        case .keyDown:
            self = .keyDown(code: code, isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
        case .keyUp:
            self = .keyUp(code: code)
        case .flagsChanged:
            self = .modifiers(Modifiers(rawValue: event.flags.rawValue), keyCode: code)
        default:
            // Only subtype 8 (NX_SUBTYPE_AUX_CONTROL_BUTTONS) is a keyboard key;
            // other system-defined events are left alone.
            guard type.rawValue == 14, let systemEvent = NSEvent(cgEvent: event),
                  systemEvent.subtype.rawValue == 8
            else { return nil }
            // data1 holds the key in the high word and 0x0A (down) / 0x0B (up) next.
            self = .mediaKey(isDown: (systemEvent.data1 & 0xFF00) >> 8 == 0x0A)
        }
    }
}
