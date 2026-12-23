import AppKit
import SwiftUI

/// Wipe is an open-it, use-it, quit-it app: one window, no menu bar item,
/// nothing left running. Closing the window quits, which also frees the keyboard.
@main
struct WipeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Wipe", id: MainView.windowID) {
            MainView(controller: delegate.controller)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Keyboard") {
                Button(delegate.controller.lock.isLocked ? "Unlock Keyboard" : "Lock Keyboard") {
                    delegate.controller.toggleLock()
                }
                .keyboardShortcut("l")
                .disabled(!delegate.controller.isTrusted)
            }
        }

        Settings {
            SettingsView(preferences: delegate.controller.preferences)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = AppController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller.start()
        #if DEBUG
        SelfTest.runIfRequested(controller: controller)
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
