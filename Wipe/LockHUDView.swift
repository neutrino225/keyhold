import Observation
import SwiftUI

/// Whether the HUD should currently be visible; drives its entrance and exit.
@MainActor
@Observable
final class HUDPresentation {
    var isPresented = false
}

struct LockHUDView: View {
    let lock: KeyboardLock
    let presentation: HUDPresentation

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    private static let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)

    var body: some View {
        card
            .opacity(presentation.isPresented ? 1 : 0)
            .scaleEffect(presentation.isPresented || reduceMotion ? 1 : 0.85)
            .animation(animation, value: presentation.isPresented)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var animation: Animation {
        if presentation.isPresented, !reduceMotion {
            .spring(duration: 0.4, bounce: 0.3)
        } else {
            .easeOut(duration: 0.2)
        }
    }

    private var card: some View {
        VStack(spacing: 18) {
            symbol

            VStack(spacing: 6) {
                Text("Keyboard locked")
                    .font(.friendlyHeadline)
                Text("Clean away.\nHold both ⌘ keys when you're done.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let status {
                Text(status)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }

            Button {
                lock.unlock()
            } label: {
                Text("Unlock")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
            .accessibilityLabel("Unlock keyboard")
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 28)
        .padding(.top, 30)
        .padding(.bottom, 24)
        .frame(width: 300)
        .glassEffect(.regular, in: Self.shape)
        .overlay {
            if contrast == .increased {
                Self.shape.strokeBorder(.primary, lineWidth: 1)
            }
        }
    }

    private var symbol: some View {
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

    /// "128 key presses caught · unlocks in 1:42", with whichever parts apply.
    private var status: String? {
        var parts: [String] = []
        let count = lock.blockedCount
        if count > 0 {
            parts.append(count == 1 ? "1 key press caught" : "\(count) key presses caught")
        }
        if let seconds = lock.secondsRemaining {
            let phrase = "unlocks in \(countdown(seconds))"
            parts.append(parts.isEmpty ? phrase.prefix(1).uppercased() + phrase.dropFirst() : phrase)
        }
        return parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
    }

    private func countdown(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }
}
