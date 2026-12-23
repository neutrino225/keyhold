import AppKit
import SwiftUI

@main
struct WipeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(controller: delegate.controller)
        } label: {
            MenuBarIcon(isLocked: delegate.controller.lock.isLocked)
        }

        Window("Welcome to Wipe", id: OnboardingView.windowID) {
            OnboardingView(controller: delegate.controller)
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        .defaultLaunchBehavior(delegate.controller.isTrusted ? .suppressed : .presented)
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
}

private struct MenuBarIcon: View {
    let isLocked: Bool

    var body: some View {
        if isLocked, let image = Self.lockedImage {
            Image(nsImage: image)
                .accessibilityLabel("Wipe, keyboard locked")
        } else {
            Image(systemName: isLocked ? "lock.fill" : "keyboard")
                .accessibilityLabel(isLocked ? "Wipe, keyboard locked" : "Wipe")
        }
    }

    /// Menu bar images are templates by default, which would discard the tint.
    private static var lockedImage: NSImage? {
        let tint = NSImage.SymbolConfiguration(paletteColors: [.controlAccentColor])
        let image = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: "Keyboard locked")?
            .withSymbolConfiguration(tint)
        image?.isTemplate = false
        return image
    }
}
