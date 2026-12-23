import SwiftUI

/// Shared visual pieces. The look is monochrome: system surfaces, ink that is
/// near-black in light mode and near-white in dark mode, and a keycap motif.
enum Theme {
    /// The one strong colour: text colour, so it flips with the appearance.
    static let ink = Color.primary
    /// What sits on top of ink.
    static let onInk = Color(nsColor: .windowBackgroundColor)
    /// Soft tint used behind symbols and inside cards.
    static let wash = Color.primary.opacity(0.07)
}

/// The one solid button of a screen. It dims under the pointer and sinks when pressed.
struct SolidButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration)
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false

        var body: some View {
            let fill = configuration.isPressed ? 0.72 : isHovered && isEnabled ? 0.86 : 1
            configuration.label
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.onInk)
                .padding(.vertical, 8)
                .background(Theme.ink.opacity(fill), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .opacity(isEnabled ? 1 : 0.4)
                .scaleEffect(configuration.isPressed ? 0.98 : 1)
                .animation(.snappy(duration: 0.15), value: configuration.isPressed)
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
                .animation(.easeOut(duration: 0.12), value: isHovered)
        }
    }
}

extension Font {
    /// Headings are bold system type; body text stays standard.
    static let friendlyTitle = Font.system(.title, weight: .bold)
    static let friendlyHeadline = Font.system(.title2, weight: .bold)
}

/// A single ⌘ key, drawn the way it looks on the keyboard. When pressed it
/// sinks onto its edge and fills with ink.
struct Keycap: View {
    var size: CGFloat = 60
    var isPressed = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        let travel = size * 0.07
        ZStack {
            // The key's edge, peeking out below its top face.
            shape
                .fill(Theme.ink.opacity(0.22))
                .offset(y: travel)
            ZStack {
                shape
                    .fill(isPressed ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(Color(nsColor: .controlBackgroundColor)))
                shape
                    .strokeBorder(Theme.ink.opacity(0.3), lineWidth: 1)
                Image(systemName: "command")
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(isPressed ? AnyShapeStyle(Theme.onInk) : AnyShapeStyle(Theme.ink))
            }
            .offset(y: isPressed ? travel : 0)
        }
        .frame(width: size, height: size)
        .padding(.bottom, travel)
        .animation(.snappy(duration: 0.15), value: isPressed)
        .accessibilityHidden(true)
    }
}

/// The two ⌘ keys inside a ring. Each key sinks as it is held; with both held
/// the ring fills, and a full ring means the keyboard is locked.
struct CommandRing: View {
    var leftPressed = false
    var rightPressed = false
    /// How much of the ring is drawn, from 0 to 1.
    var progress = 0.0
    var isLocked = false

    private let diameter: CGFloat = 172
    private let lineWidth: CGFloat = 5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ZStack {
                Circle()
                    .stroke(Theme.wash, lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Theme.ink, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            // The ring swells and settles once as the lock engages or lets go.
            .phaseAnimator([false, true, false], trigger: isLocked) { ring, swollen in
                ring.scaleEffect(swollen && !reduceMotion ? 1.05 : 1)
            } animation: { swollen in
                swollen ? .snappy(duration: 0.12) : .spring(duration: 0.4, bounce: 0.35)
            }

            HStack(spacing: 12) {
                Keycap(size: 54, isPressed: leftPressed)
                Keycap(size: 54, isPressed: rightPressed)
            }

            if isLocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.onInk)
                    .frame(width: 30, height: 30)
                    .background(Theme.ink, in: Circle())
                    .overlay(Circle().strokeBorder(Color(nsColor: .windowBackgroundColor), lineWidth: 3))
                    .offset(y: diameter / 2)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(width: diameter, height: diameter)
        .padding(.bottom, 12)
        .accessibilityHidden(true)
    }
}

/// A symbol on a soft circular wash.
struct SymbolBadge: View {
    let systemName: String
    var diameter: CGFloat = 40
    var tint = Color.primary

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: diameter * 0.45, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: diameter, height: diameter)
            .background(tint.opacity(0.14), in: Circle())
            .accessibilityHidden(true)
    }
}
