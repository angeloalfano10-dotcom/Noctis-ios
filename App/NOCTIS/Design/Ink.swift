import SwiftUI

extension Color {
    /// 0xRRGGBB, in sRGB.
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

/// The offhours.tech palette, value for value (its CSS custom properties).
enum Ink {
    static let night = Color(hex: 0x0B0A0C)          // --bg
    static let tile = Color(hex: 0x16131A)           // --tile
    static let pebble = Color(hex: 0x2A2529)         // selected card
    static let cream = Color(hex: 0xF5F2EC)          // --fg
    static let button = Color(hex: 0xF6EFE6)         // primary button
    static let buttonInk = Color(hex: 0x140E0B)      // text on the primary button
    static let muted = Color(hex: 0x9D958D)          // --muted
    static let mutedStrong = Color(hex: 0xC9C2BA)    // muted text with Increase Contrast on
    static let ash = Color(hex: 0x8C847C)            // icons and placeholders
    static let rule = Color(hex: 0xF5EBE1, alpha: 0.12)
    static let hair = Color(hex: 0xF5EBE1, alpha: 0.14)
    static let lift = Color(hex: 0xFFF0E1, alpha: 0.06)       // card rim
    static let control = Color(hex: 0xF5EBE1, alpha: 0.10)
    static let controlOn = Color(hex: 0xF5EBE1, alpha: 0.16)
    static let amber = Color(hex: 0xFFB36B)          // accent
    static let dawn = Color(hex: 0xFFD2A2)           // section labels
    static let error = Color(hex: 0xFF7A6E)
    static let ok = Color(hex: 0x9FD8A8)
    static let sunBlue = Color(hex: 0x6F8CFF)
}

/// The sun gradient: `linear-gradient(95deg, #6f8cff 0%, #9fb1ff 30%, #ffd2a2 62%, #ffb36b 82%, #ff9d48 100%)`.
/// One phrase per screen, never as decoration.
extension LinearGradient {
    static let sun = LinearGradient(
        stops: [.init(color: Color(hex: 0x6F8CFF), location: 0), .init(color: Color(hex: 0x9FB1FF), location: 0.30),
                .init(color: Color(hex: 0xFFD2A2), location: 0.62), .init(color: Color(hex: 0xFFB36B), location: 0.82),
                .init(color: Color(hex: 0xFF9D48), location: 1)],
        startPoint: .leading, endPoint: .trailing)
}

/// Which ink a piece of text is set in. Muted text gets lighter when Increase Contrast is on.
enum InkRole {
    case cream, muted, ash, dawn, amber, error, buttonInk
    /// The sun gradient: one phrase per screen.
    case sun
    case custom(Color)

    func style(highContrast: Bool) -> AnyShapeStyle {
        switch self {
        case .cream: return AnyShapeStyle(Ink.cream)
        case .muted: return AnyShapeStyle(highContrast ? Ink.mutedStrong : Ink.muted)
        case .ash: return AnyShapeStyle(highContrast ? Ink.muted : Ink.ash)
        case .dawn: return AnyShapeStyle(Ink.dawn)
        case .amber: return AnyShapeStyle(Ink.amber)
        case .error: return AnyShapeStyle(Ink.error)
        case .buttonInk: return AnyShapeStyle(Ink.buttonInk)
        case .sun: return AnyShapeStyle(LinearGradient.sun)
        case .custom(let c): return AnyShapeStyle(c)
        }
    }

    func color(highContrast: Bool) -> Color {
        switch self {
        case .cream: return Ink.cream
        case .muted: return highContrast ? Ink.mutedStrong : Ink.muted
        case .ash: return highContrast ? Ink.muted : Ink.ash
        case .dawn: return Ink.dawn
        case .amber: return Ink.amber
        case .error: return Ink.error
        case .buttonInk: return Ink.buttonInk
        case .sun: return Ink.amber
        case .custom(let c): return c
        }
    }
}

/// Distances used everywhere.
enum Metric {
    static let margin: CGFloat = 20          // the page's side margins
    static let cardRadius: CGFloat = 18      // --r-card
    static let cardPadding: CGFloat = 20
    static let rowPadding: CGFloat = 18      // inside a card that holds rows
    static let fieldRadius: CGFloat = 14
    static let controlHeight: CGFloat = 54
}
