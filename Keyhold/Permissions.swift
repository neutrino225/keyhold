import AppKit
import ApplicationServices

/// Accessibility access, which the event tap requires.
enum Permissions {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Adds Keyhold to the Accessibility list and opens that settings pane.
    @MainActor
    static func requestAccess() {
        // The literal value of `kAXTrustedCheckOptionPrompt`, whose imported
        // global is not concurrency-safe in Swift 6.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)

        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: pane) {
            NSWorkspace.shared.open(url)
        }
    }
}
