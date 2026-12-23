import SwiftUI

/// Shared visual pieces. The look is deliberately quiet: system surfaces, one
/// accent colour, rounded type for headings, and a keycap motif.
enum Theme {
    /// Soft tint used behind symbols and inside cards.
    static let wash = Color.accentColor.opacity(0.12)
}

extension Font {
    /// Rounded headings give the app its friendly voice; body text stays standard.
    static let friendlyTitle = Font.system(.title, design: .rounded, weight: .semibold)
    static let friendlyHeadline = Font.system(.title2, design: .rounded, weight: .semibold)
}

/// A single ⌘ key, drawn the way it looks on the keyboard. When pressed it
/// sinks onto its edge and fills with the accent colour.
struct Keycap: View {
    var size: CGFloat = 60
    var isPressed = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        let travel = size * 0.07
        ZStack {
            // The key's edge, peeking out below its top face.
            shape
                .fill(Color.accentColor.opacity(0.28))
                .offset(y: travel)
            ZStack {
                shape
                    .fill(isPressed ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color(nsColor: .controlBackgroundColor)))
                shape
                    .strokeBorder(Color.accentColor.opacity(0.35), lineWidth: 1)
                Image(systemName: "command")
                    .font(.system(size: size * 0.36, weight: .semibold, design: .rounded))
                    .foregroundStyle(isPressed ? AnyShapeStyle(.white) : AnyShapeStyle(Color.accentColor))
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

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.wash, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))

            HStack(spacing: 12) {
                Keycap(size: 54, isPressed: leftPressed)
                Keycap(size: 54, isPressed: rightPressed)
            }

            if isLocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Color.accentColor, in: Circle())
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
    var tint = Color.accentColor

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: diameter * 0.45, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: diameter, height: diameter)
            .background(tint.opacity(0.14), in: Circle())
            .accessibilityHidden(true)
    }
}
