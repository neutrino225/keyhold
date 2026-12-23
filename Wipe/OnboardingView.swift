import AppKit
import SwiftUI

/// Welcomes the user, explains the one gesture, and asks for Accessibility access.
struct OnboardingView: View {
    static let windowID = "onboarding"

    let controller: AppController
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        VStack(spacing: 28) {
            header
            card
            footnote
        }
        .padding(.horizontal, 36)
        .padding(.top, 40)
        .padding(.bottom, 28)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .animation(.snappy, value: controller.isTrusted)
        .onAppear { NSApp.activate() }
    }

    private var header: some View {
        VStack(spacing: 18) {
            KeycapPair(size: 64)

            VStack(spacing: 8) {
                Text("Welcome to Wipe")
                    .font(.friendlyTitle)
                Text("Lock your keyboard, give it a proper clean, and pick up right where you left off.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var card: some View {
        if controller.isTrusted {
            ready
        } else {
            permission
        }
    }

    /// Shown until access is granted.
    private var permission: some View {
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

            Button {
                Permissions.requestAccess()
            } label: {
                Text("Open Settings")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .accessibilityHint("Opens Accessibility in System Settings")
        }
        .padding(18)
        .background(Theme.wash, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    /// Shown once access is granted.
    private var ready: some View {
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                SymbolBadge(systemName: "checkmark", tint: .green)
                VStack(alignment: .leading, spacing: 3) {
                    Text("You're all set")
                        .font(.headline)
                    Text("Hold both ⌘ keys to lock your keyboard. Hold them again to unlock.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            Button {
                dismissWindow(id: Self.windowID)
            } label: {
                Text("Done")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .padding(18)
        .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var footnote: some View {
        Label {
            Text("Wipe never records or sends what you type. You can turn access off at any time in System Settings.")
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "lock.shield")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
