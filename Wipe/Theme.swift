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

/// The two ⌘ keys side by side: the one gesture the app has.
struct KeycapPair: View {
    var size: CGFloat = 60
    var isPressed = false

    var body: some View {
        HStack(spacing: size * 0.2) {
            Keycap(size: size, isPressed: isPressed)
            Keycap(size: size, isPressed: isPressed)
        }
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
