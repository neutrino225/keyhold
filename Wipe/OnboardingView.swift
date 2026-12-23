import AppKit
import SwiftUI

/// Explains why Wipe needs Accessibility access and reports when it is granted.
struct OnboardingView: View {
    static let windowID = "onboarding"

    let controller: AppController
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        VStack(spacing: 20) {
            header
            permissionRow
            reassurances
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(32)
        .frame(width: 440)
        .onAppear { NSApp.activate() }
        .task(id: controller.isTrusted) {
            guard controller.isTrusted else { return }
            // Leave the green check on screen long enough to be read.
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            dismissWindow(id: Self.windowID)
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "keyboard")
                .symbolRenderingMode(.hierarchical)
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)

            Text("Set Up Wipe")
                .font(.title2.bold())

            Text("Hold both ⌘ keys to lock the keyboard, and again to unlock it. Your mouse and trackpad keep working.")
                .multilineTextAlignment(.center)
        }
    }

    private var permissionRow: some View {
        GroupBox {
            HStack(spacing: 12) {
                Image(systemName: "accessibility")
                    .symbolRenderingMode(.hierarchical)
                    .font(.title)
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Accessibility")
                        .font(.headline)
                    Text("Lets Wipe block keys while locked.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)

                Spacer(minLength: 8)

                if controller.isTrusted {
                    Label {
                        Text("Granted")
                    } icon: {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                    .font(.headline)
                } else {
                    Button("Open Settings") {
                        Permissions.requestAccess()
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityLabel("Open Accessibility settings")
                }
            }
            .padding(8)
        }
    }

    private var reassurances: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                "Why it's needed: to see ⌘ + ⌘ and block keys. Nothing is recorded or sent.",
                systemImage: "questionmark.circle"
            )
            Label(
                "You're in control: remove access any time in System Settings.",
                systemImage: "hand.raised"
            )
        }
        .symbolRenderingMode(.hierarchical)
        .font(.callout)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
