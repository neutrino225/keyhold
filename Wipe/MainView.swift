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

    @ViewBuilder
    private var hero: some View {
        switch screen {
        case .setup, .ready:
            KeycapPair(size: 64, isPressed: lock.phase == .arming)
        case .locked:
            lockBadge
        }
    }

    private var lockBadge: some View {
        ZStack {
            Circle()
                .fill(Theme.wash)
            Circle()
                .trim(from: 0, to: lock.phase == .disarming ? lock.holdProgress : 0)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "lock.fill")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                // A constant value never triggers the bounce.
                .symbolEffect(.bounce, value: reduceMotion ? 0 : lock.blockedCount)
        }
        .frame(width: 76, height: 76)
        .accessibilityHidden(true)
    }

    // MARK: - Heading

    private var heading: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.friendlyTitle)
            Text(message)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
    }

    private var title: String {
        switch screen {
        case .setup: "Welcome to Wipe"
        case .ready: "Ready when you are"
        case .locked: "Keyboard locked"
        }
    }

    private var message: String {
        switch screen {
        case .setup: "Lock your keyboard, give it a proper clean, and pick up right where you left off."
        case .ready: "Hold both ⌘ keys to lock your keyboard. Hold them again when you're done."
        case .locked: "Clean away. Hold both ⌘ keys when you're done."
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
                    Text("Wipe needs Accessibility access to pause your keys while you clean.")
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
        return VStack(spacing: 14) {
            primaryButton("Lock Keyboard") { controller.toggleLock() }

            Picker("Unlock automatically", selection: $preferences.autoUnlock) {
                ForEach(AutoUnlock.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .font(.callout)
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
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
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
            "Wipe never records or sends what you type. You can turn access off at any time in System Settings."
        case .ready, .locked:
            "Your mouse and trackpad keep working, so you can always unlock from this window. Quitting Wipe unlocks too."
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
            onChange(window)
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
