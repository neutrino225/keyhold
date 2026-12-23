import AppKit
import SwiftUI

/// The app's one window. It shows whichever of three screens applies:
/// asking for access, ready to lock, or locked.
struct MainView: View {
    static let windowID = "main"

    enum Screen { case setup, ready, locked }

    let controller: AppController
    /// Fixes the screen regardless of real state. Used for snapshots only.
    var forcedScreen: Screen?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var lock: KeyboardLock { controller.lock }

    private var screen: Screen {
        if let forcedScreen { return forcedScreen }
        if lock.isLocked { return .locked }
        return controller.isTrusted ? .ready : .setup
    }

    var body: some View {
        VStack(spacing: 26) {
            hero
            heading
            card
            footnote
        }
        .padding(.horizontal, 36)
        .padding(.top, 34)
        .padding(.bottom, 26)
        .frame(width: 400)
        .fixedSize(horizontal: false, vertical: true)
        .animation(reduceMotion ? nil : .snappy, value: screen)
        .background(WindowReader { controller.mainWindow = $0 })
    }

    // MARK: - Hero

    /// The ring fills while both keys are held to lock, and drains from full
    /// while they are held to unlock.
    private var hero: some View {
        let isLocked = screen == .locked
        let progress: Double = switch lock.phase {
        case .arming: lock.holdProgress
        case .disarming: 1 - lock.holdProgress
        case .locked: 1
        case .idle: isLocked ? 1 : 0
        }
        return CommandRing(
            leftPressed: lock.leftCommandDown,
            rightPressed: lock.rightCommandDown,
            progress: progress,
            isLocked: isLocked
        )
        .animation(reduceMotion ? nil : .snappy, value: isLocked)
        // Letting go early drains the ring from where it was instead of blanking it.
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: lock.phase == .idle)
    }

    // MARK: - Heading

    private var heading: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.friendlyTitle)
                .tracking(-0.4)
                .contentTransition(.opacity)
            Text(message)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
    }

    private var title: String {
        switch screen {
        case .setup: "Welcome to Keyhold"
        case .ready: "Ready when you are"
        case .locked: "Keyboard locked"
        }
    }

    private var message: String {
        switch screen {
        case .setup: "Lock your keyboard, give it a proper clean, and pick up right where you left off."
        case .ready: "Hold both ⌘ keys for two seconds to lock your keyboard. Do the same again when you're done."
        case .locked: "Clean away. Hold both ⌘ keys for two seconds to unlock."
        }
    }

    // MARK: - Card

    @ViewBuilder
    private var card: some View {
        switch screen {
        case .setup: setupCard
        case .ready: readyCard
        case .locked: lockedCard
        }
    }

    private var setupCard: some View {
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                SymbolBadge(systemName: "hand.raised.fill")
                VStack(alignment: .leading, spacing: 3) {
                    Text("One permission to get started")
                        .font(.headline)
                    Text("Keyhold needs Accessibility access to pause your keys while you clean.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            primaryButton("Open Settings") { Permissions.requestAccess() }
                .accessibilityHint("Opens Accessibility in System Settings")
        }
        .cardStyle()
    }

    private var readyCard: some View {
        @Bindable var preferences = controller.preferences
        return Picker("Unlock automatically", selection: $preferences.autoUnlock) {
            ForEach(AutoUnlock.allCases) { option in
                Text(option.title).tag(option)
            }
        }
        .cardStyle()
    }

    private var lockedCard: some View {
        VStack(spacing: 14) {
            if let status {
                Text(status)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            primaryButton("Unlock") { lock.unlock() }
                .accessibilityLabel("Unlock keyboard")
        }
        .cardStyle()
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(SolidButtonStyle())
        .keyboardShortcut(.defaultAction)
    }

    /// "128 key presses caught · unlocks in 1:42", with whichever parts apply.
    private var status: String? {
        var parts: [String] = []
        let count = lock.blockedCount
        if count > 0 {
            parts.append(count == 1 ? "1 key press caught" : "\(count) key presses caught")
        }
        if let seconds = lock.secondsRemaining {
            let time = Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
            parts.append(parts.isEmpty ? "Unlocks in \(time)" : "unlocks in \(time)")
        }
        return parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
    }

    // MARK: - Footnote

    private var footnote: some View {
        Label {
            Text(footnoteText)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: screen == .setup ? "lock.shield" : "cursorarrow.click")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footnoteText: String {
        switch screen {
        case .setup:
            "Keyhold never records or sends what you type. You can turn access off at any time in System Settings."
        case .ready, .locked:
            "Your mouse and trackpad keep working, so you can always unlock from this window. Quitting Keyhold unlocks too."
        }
    }
}

/// Reports the window a view ends up in. SwiftUI offers no direct way to reach
/// it, and the controller needs it to bring the window forward when locking.
private struct WindowReader: NSViewRepresentable {
    let onChange: @MainActor (NSWindow?) -> Void

    func makeNSView(context: Context) -> NSView { Probe(onChange: onChange) }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Probe: NSView {
        private let onChange: @MainActor (NSWindow?) -> Void

        init(onChange: @escaping @MainActor (NSWindow?) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("not used") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // Leaving a window is not news; the controller checks for staleness.
            if let window { onChange(window) }
        }
    }
}

private extension View {
    func cardStyle() -> some View {
        padding(18)
            .frame(maxWidth: .infinity)
            .background(Theme.wash, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Preferences that don't need to be on the main window.
struct SettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        Form {
            Picker("Unlock automatically", selection: $preferences.autoUnlock) {
                ForEach(AutoUnlock.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            Toggle("Play a sound when locking and unlocking", isOn: $preferences.playSounds)
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
    }
}
