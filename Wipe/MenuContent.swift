import AppKit
import SwiftUI

/// The items of the menu bar menu.
struct MenuContent: View {
    let controller: AppController
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var preferences = controller.preferences

        Button(controller.lock.isLocked ? "Unlock Keyboard" : "Lock Keyboard") {
            controller.toggleLock()
        }
        .badge(Text("⌘ + ⌘"))
        .disabled(!controller.isTrusted)

        Divider()

        Picker("Auto-Unlock", selection: $preferences.autoUnlock) {
            ForEach(AutoUnlock.allCases) { option in
                Text(option.title).tag(option)
            }
        }
        .pickerStyle(.menu)

        Toggle("Play Sounds", isOn: $preferences.playSounds)

        Toggle(
            "Launch at Login",
            isOn: Binding(
                get: { preferences.launchesAtLogin },
                set: { setLaunchesAtLogin($0) }
            )
        )

        Divider()

        if !controller.isTrusted {
            Button("Accessibility Access…") {
                NSApp.activate()
                openWindow(id: OnboardingView.windowID)
            }
        }

        Button("About Wipe", action: showAbout)

        Button("Quit Wipe") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func setLaunchesAtLogin(_ enabled: Bool) {
        do {
            try controller.preferences.setLaunchesAtLogin(enabled)
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }

    private func showAbout() {
        let limits = """
            Hold both ⌘ keys to lock or unlock the keyboard.

            Some input can't be blocked by any app: the Touch ID / power button, \
            and keys typed while macOS secure input is on, such as in password fields.
            """
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let credits = NSAttributedString(
            string: limits,
            attributes: [
                .font: NSFont.preferredFont(forTextStyle: .subheadline),
                .foregroundColor: NSColor.secondaryLabelColor,
                .paragraphStyle: paragraph,
            ]
        )
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }
}
