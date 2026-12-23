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
        VStack(spacing: 12) {
            symbol

            VStack(spacing: 4) {
                Text("Keyboard Locked")
                    .font(.title2.bold())
                Text("Hold both ⌘ keys to unlock")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 4) {
                Text(blockedText)
                if let seconds = lock.secondsRemaining {
                    Text("Unlocks in \(countdown(seconds))")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.body.monospacedDigit())

            Button("Unlock") { lock.unlock() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 4)
                .accessibilityLabel("Unlock keyboard")
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(width: 320)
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
                .trim(from: 0, to: lock.phase == .disarming ? lock.holdProgress : 0)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))

            Image(systemName: "lock.fill")
                .symbolRenderingMode(.hierarchical)
                .font(.largeTitle)
                .foregroundStyle(Color.accentColor)
                // A constant value never triggers the bounce.
                .symbolEffect(.bounce, value: reduceMotion ? 0 : lock.blockedCount)
        }
        .frame(width: 72, height: 72)
        .accessibilityHidden(true)
    }

    private var blockedText: AttributedString {
        AttributedString(localized: "^[\(lock.blockedCount) keystroke](inflect: true) blocked")
    }

    private func countdown(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }
}
