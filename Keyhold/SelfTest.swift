#if DEBUG
import AppKit
import CoreGraphics
import SwiftUI

/// End-to-end self-test, debug builds only.
///
/// Keyhold posts synthetic key events into the system and watches, with a second
/// listen-only tap at the far end of the event stream, which of them survive its
/// own blocking tap. That exercises the real tap, lock, window and timers; the only
/// part it cannot cover is the physical keyboard.
///
/// Run with `Scripts/e2e.sh`. The probe key is F19, which no app acts on.
@MainActor
enum SelfTest {
    private static let probeKey: CGKeyCode = 80 // F19
    private static let shiftKey: CGKeyCode = 56
    private static let command: UInt64 = 0x0010_0000
    private static let shift: UInt64 = 0x0002_0000
    private static let leftBit: UInt64 = 0x08
    private static let rightBit: UInt64 = 0x10

    static func runIfRequested(controller: AppController) {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--self-test"), index + 2 < arguments.count else { return }
        let mode = arguments[index + 1]
        let output = URL(fileURLWithPath: arguments[index + 2])

        // Whatever happens, never leave the machine locked: quitting frees the keyboard.
        DispatchQueue.main.asyncAfter(deadline: .now() + 40) { exit(3) }

        Task {
            let run = Run(controller: controller, output: output)
            switch mode {
            case "snapshot":
                Snapshots.write(controller: controller, to: output)
                exit(0)
            case "crash": await run.crashWhileLocked()
            case "after-crash": await run.afterCrash()
            default: await run.full()
            }
            run.finish()
        }
    }

    @MainActor
    private final class Run {
        let controller: AppController
        let output: URL
        let observer = Observer()
        var lines: [String] = []
        var failures = 0

        var lock: KeyboardLock { controller.lock }

        init(controller: AppController, output: URL) {
            self.controller = controller
            self.output = output
        }

        // MARK: Scenarios

        func full() async {
            guard await prepare() else { return }
            lock.autoUnlockDelay = nil

            await pressProbe()
            check("unlocked: key reaches apps", observer.probeDowns == 1)

            // Lock with the chord.
            holdCommands()
            await wait(0.2)
            check("both ⌘ keys show as pressed", lock.leftCommandDown && lock.rightCommandDown)
            await wait(1.3)
            check("chord: not locked before 2 s", !lock.isLocked)
            await wait(0.7)
            check("chord: locked after holding both ⌘", lock.isLocked)
            releaseCommands()
            await wait(0.2)
            check("keys show as released", !lock.leftCommandDown && !lock.rightCommandDown)
            await wait(0.3)
            check("window comes forward while locked",
                  controller.lockWindow?.isVisible == true && controller.lockWindow?.level == .floating,
                  windowReport)

            // Keys are swallowed.
            observer.reset()
            let before = lock.blockedCount
            for _ in 0..<3 { await pressProbe() }
            check("locked: keys do not reach apps", observer.probeDowns == 0 && observer.probeUps == 0,
                  "downs \(observer.probeDowns), ups \(observer.probeUps)")
            check("locked: blocked counter counts presses", lock.blockedCount - before == 3,
                  "counted \(lock.blockedCount - before)")
            postModifier(shiftKey, flags: shift | 0x02)
            await wait(0.1)
            postModifier(shiftKey, flags: 0)
            await wait(0.1)
            check("locked: modifier keys do not reach apps", !observer.sawShift)

            // Things that must not unlock.
            holdCommands()
            await wait(1.0)
            releaseCommands()
            await wait(1.3)
            check("locked: a short ⌘ + ⌘ tap does not unlock", lock.isLocked)

            holdCommands()
            await wait(0.1)
            await pressProbe(flags: command | leftBit | rightBit)
            await wait(2.2)
            check("locked: ⌘ + ⌘ with another key does not unlock", lock.isLocked)
            releaseCommands()
            await wait(0.5)

            // Unlock with the chord.
            holdCommands()
            await wait(2.2)
            check("chord: unlocked after holding both ⌘", !lock.isLocked)
            releaseCommands()
            await wait(0.6)
            check("window returns to normal after unlock", controller.lockWindow?.level == .normal, windowReport)
            observer.reset()
            await pressProbe()
            check("unlocked again: key reaches apps", observer.probeDowns == 1)

            // Menu item, then the Unlock button.
            controller.toggleLock()
            await wait(0.4)
            check("locks without the hold when asked directly", lock.isLocked)
            if let button = controller.lockWindow?.contentView.flatMap({ Self.findButton(in: $0, depth: 0) }) {
                _ = button.accessibilityPerformPress()
                await wait(0.3)
                check("window: Unlock button unlocks", !lock.isLocked)
            } else {
                note("SKIP window: Unlock button (click it once by hand; the test cannot press it)")
            }
            lock.unlock()

            // Auto-unlock timer.
            lock.autoUnlockDelay = 1
            controller.toggleLock()
            await wait(0.3)
            check("timer: locked", lock.isLocked)
            check("timer: countdown is shown", lock.secondsRemaining != nil)
            await wait(1.3)
            check("timer: unlocked by itself", !lock.isLocked)
            lock.autoUnlockDelay = controller.preferences.autoUnlock.delay

            // Nothing left held down.
            await wait(0.2)
            let flags = CGEventSource.flagsState(.combinedSessionState).rawValue
            check("no modifier left stuck down", flags & (command | shift) == 0, "flags \(flags)")
            observer.reset()
            await pressProbe()
            check("end: key reaches apps", observer.probeDowns == 1)
        }

        func crashWhileLocked() async {
            guard await prepare() else { return }
            controller.toggleLock()
            await wait(0.4)
            await pressProbe()
            check("locked before crash", lock.isLocked && observer.probeDowns == 0)
            write()
            kill(getpid(), SIGKILL)
        }

        func afterCrash() async {
            guard await prepare() else { return }
            await pressProbe()
            check("after a crash while locked: key reaches apps", observer.probeDowns == 1)
        }

        // MARK: Plumbing

        /// What the app's windows look like, for explaining a failed window check.
        private var windowReport: String {
            let all = NSApp.windows.map {
                "\(type(of: $0)) visible=\($0.isVisible) level=\($0.level.rawValue) main=\($0.canBecomeMain)"
            }
            return "reported=\(controller.mainWindow != nil) chosen=\(controller.lockWindow != nil) all=[\(all.joined(separator: "; "))]"
        }

        private func prepare() async -> Bool {
            for _ in 0..<30 where !controller.isTapRunning { await wait(0.1) }
            guard controller.isTapRunning else {
                check("event tap running (needs Accessibility access)", false)
                return false
            }
            guard observer.start() else {
                check("observer tap created", false)
                return false
            }
            return true
        }

        func finish() {
            releaseCommands()
            lock.unlock()
            write()
            exit(failures == 0 ? 0 : 1)
        }

        private func write() {
            let text = (lines + ["RESULT \(failures == 0 ? "PASS" : "FAIL") (\(failures) failed)"])
                .joined(separator: "\n") + "\n"
            try? text.write(to: output, atomically: true, encoding: .utf8)
        }

        private func check(_ name: String, _ passed: Bool, _ detail: String = "") {
            if !passed { failures += 1 }
            lines.append("\(passed ? "PASS" : "FAIL") \(name)\(passed || detail.isEmpty ? "" : " — \(detail)")")
        }

        private func note(_ text: String) { lines.append(text) }

        private func wait(_ seconds: Double) async {
            try? await Task.sleep(for: .seconds(seconds))
        }

        private func pressProbe(flags: UInt64 = 0) async {
            postKey(SelfTest.probeKey, down: true, flags: flags)
            await wait(0.05)
            postKey(SelfTest.probeKey, down: false, flags: flags)
            await wait(0.1)
        }

        private func holdCommands() {
            postModifier(CommandKeyCode.left, flags: SelfTest.command | SelfTest.leftBit)
            postModifier(CommandKeyCode.right, flags: SelfTest.command | SelfTest.leftBit | SelfTest.rightBit)
        }

        private func releaseCommands() {
            postModifier(CommandKeyCode.right, flags: SelfTest.command | SelfTest.leftBit)
            postModifier(CommandKeyCode.left, flags: 0)
        }

        private func postKey(_ code: CGKeyCode, down: Bool, flags: UInt64) {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) else { return }
            event.flags = CGEventFlags(rawValue: flags)
            event.post(tap: .cghidEventTap)
        }

        private func postModifier(_ code: CGKeyCode, flags: UInt64) {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true) else { return }
            event.type = .flagsChanged
            event.flags = CGEventFlags(rawValue: flags)
            event.post(tap: .cghidEventTap)
        }

        private static func findButton(in element: Any, depth: Int) -> NSAccessibilityProtocol? {
            guard depth < 12, let node = element as? NSAccessibilityProtocol else { return nil }
            if node.accessibilityRole() == .button { return node }
            for child in node.accessibilityChildren() ?? [] {
                if let found = findButton(in: child, depth: depth + 1) { return found }
            }
            return nil
        }
    }

    /// Renders the app's views to PNG files so their layout, colour and copy
    /// can be reviewed without screen recording. Glass is not captured.
    @MainActor
    private enum Snapshots {
        static func write(controller: AppController, to directory: URL) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let lock = controller.lock
            for (suffix, name) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                let appearance = NSAppearance(named: name)
                render(MainView(controller: controller, forcedScreen: .setup), appearance, directory.appending(path: "1-setup-\(suffix).png"))
                render(MainView(controller: controller, forcedScreen: .ready), appearance, directory.appending(path: "2-ready-\(suffix).png"))
            }
            lock.autoUnlockDelay = 102
            lock.lock()
            for _ in 0..<128 { _ = lock.handle(.keyDown(code: 0, isRepeat: false)) }
            for (suffix, name) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                render(MainView(controller: controller, forcedScreen: .locked), NSAppearance(named: name), directory.appending(path: "3-locked-\(suffix).png"))
            }
            render(SettingsView(preferences: controller.preferences), NSAppearance(named: .aqua), directory.appending(path: "4-settings-light.png"))
        }

        private static func render(_ view: some View, _ appearance: NSAppearance?, _ url: URL) {
            let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
            host.appearance = appearance
            let size = host.fittingSize
            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless],
                backing: .buffered, defer: false
            )
            window.appearance = appearance
            window.contentView = host
            host.frame = NSRect(origin: .zero, size: size)
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
            host.cacheDisplay(in: host.bounds, to: bitmap)
            try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
        }
    }

    /// Listen-only tap at the end of the session event stream: it sees only
    /// what Keyhold's blocking tap let through.
    @MainActor
    private final class Observer {
        private(set) var probeDowns = 0
        private(set) var probeUps = 0
        private(set) var sawShift = false
        private var port: CFMachPort?

        func reset() {
            probeDowns = 0
            probeUps = 0
            sawShift = false
        }

        func start() -> Bool {
            let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
                | (1 << CGEventType.keyUp.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
            guard
                let port = CGEvent.tapCreate(
                    tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
                    eventsOfInterest: mask, callback: Self.callback,
                    userInfo: Unmanaged.passUnretained(self).toOpaque()
                ),
                let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
            else { return false }
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            CGEvent.tapEnable(tap: port, enable: true)
            self.port = port
            return true
        }

        private func record(type: CGEventType, code: CGKeyCode, flags: UInt64) {
            switch type {
            case .keyDown where code == SelfTest.probeKey: probeDowns += 1
            case .keyUp where code == SelfTest.probeKey: probeUps += 1
            case .flagsChanged where flags & SelfTest.shift != 0: sawShift = true
            default: break
            }
        }

        private static let callback: CGEventTapCallBack = { _, type, event, userInfo in
            if let userInfo {
                let observer = Unmanaged<Observer>.fromOpaque(userInfo).takeUnretainedValue()
                let code = CGKeyCode(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
                let flags = event.flags.rawValue
                MainActor.assumeIsolated { observer.record(type: type, code: code, flags: flags) }
            }
            return Unmanaged.passUnretained(event)
        }
    }
}
#endif
