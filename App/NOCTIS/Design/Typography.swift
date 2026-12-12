import SwiftUI

/// Manrope, the one typeface. Five fixed weights cut from the variable font (see Tools/fonts), picked by name.
enum ManropeWeight: CaseIterable {
    case regular, medium, semibold, bold, extrabold

    var fontName: String {
        switch self {
        case .regular: return "Manrope-Regular"
        case .medium: return "Manrope-Medium"
        case .semibold: return "Manrope-SemiBold"
        case .bold: return "Manrope-Bold"
        case .extrabold: return "Manrope-ExtraBold"
        }
    }

    /// One step heavier, for Bold Text in Settings.
    var heavier: ManropeWeight {
        switch self {
        case .regular: return .semibold
        case .medium: return .semibold
        case .semibold: return .bold
        case .bold, .extrabold: return .extrabold
        }
    }

    static let fileNames = allCases.map { $0.fontName + ".ttf" }
}

/// One step of the type scale. Sizes and spacing are the Android app's (and the site's): tight headings, calm body.
struct TypeSpec {
    let size: CGFloat
    let weight: ManropeWeight
    /// In em: -0.05 means a twentieth of the size, tighter.
    let tracking: CGFloat
    /// Line height in points at the base size. Nil keeps the font's own.
    let lineHeight: CGFloat?
    /// The system style whose Dynamic Type curve this follows.
    let style: Font.TextStyle
    /// Large headings stop growing at this multiple of their size (the page would stop being readable); reading text never does.
    let maxScale: CGFloat

    static let display = TypeSpec(size: 44, weight: .bold, tracking: -0.035, lineHeight: 47, style: .largeTitle, maxScale: 1.45)
    static let title = TypeSpec(size: 30, weight: .bold, tracking: -0.025, lineHeight: 35, style: .title, maxScale: 1.6)
    static let headline = TypeSpec(size: 21, weight: .semibold, tracking: -0.015, lineHeight: 26, style: .title3, maxScale: 2.0)
    static let body = TypeSpec(size: 16, weight: .regular, tracking: -0.01, lineHeight: 23, style: .body, maxScale: 99)
    static let small = TypeSpec(size: 14, weight: .regular, tracking: -0.005, lineHeight: 20, style: .footnote, maxScale: 99)
    static let label = TypeSpec(size: 15, weight: .semibold, tracking: -0.01, lineHeight: 20, style: .subheadline, maxScale: 99)
    static let eyebrow = TypeSpec(size: 14, weight: .semibold, tracking: -0.005, lineHeight: 18, style: .footnote, maxScale: 99)
    static let button = TypeSpec(size: 16, weight: .semibold, tracking: -0.01, lineHeight: 20, style: .body, maxScale: 1.8)
    static let mark = TypeSpec(size: 19, weight: .bold, tracking: -0.035, lineHeight: nil, style: .title3, maxScale: 1.3)
    static let big = TypeSpec(size: 56, weight: .semibold, tracking: -0.03, lineHeight: 58, style: .largeTitle, maxScale: 1.3)
    static let code = TypeSpec(size: 30, weight: .bold, tracking: 0, lineHeight: nil, style: .title, maxScale: 1.4)

    /// Manrope's own line height (hhea ascent 2132, descent 600, on 2000 units).
    static let naturalLine: CGFloat = 1.366

    func scaled(_ size: CGFloat) -> CGFloat { min(size, self.size * maxScale) }
}

struct NoctisTextStyle: ViewModifier {
    let spec: TypeSpec
    let role: InkRole
    let tabular: Bool

    @Environment(\.legibilityWeight) private var legibility
    @Environment(\.colorSchemeContrast) private var contrast
    @ScaledMetric private var scaledSize: CGFloat

    init(_ spec: TypeSpec, role: InkRole, tabular: Bool) {
        self.spec = spec
        self.role = role
        self.tabular = tabular
        _scaledSize = ScaledMetric(wrappedValue: spec.size, relativeTo: spec.style)
    }

    func body(content: Content) -> some View {
        let size = spec.scaled(scaledSize)
        let weight = legibility == .bold ? spec.weight.heavier : spec.weight
        let natural = size * TypeSpec.naturalLine
        let target = spec.lineHeight.map { $0 / spec.size * size } ?? natural
        let font: Font = tabular ? Font.custom(weight.fontName, fixedSize: size).monospacedDigit() : Font.custom(weight.fontName, fixedSize: size)
        content
            .font(font)
            .tracking(spec.tracking * size)
            .lineSpacing(target - natural)
            .foregroundStyle(role.style(highContrast: contrast == .increased))
    }
}

extension View {
    /// Sets text in a step of the type scale, in an ink.
    func noctis(_ spec: TypeSpec, _ role: InkRole = .cream, tabular: Bool = false) -> some View {
        modifier(NoctisTextStyle(spec, role: role, tabular: tabular))
    }
}

/// A heading with one phrase in the sun gradient, the way the site does "out loud." Reads as one heading to VoiceOver.
///
/// The two phrases are separate lines of text, and a line of text on its own keeps the font's tall natural height, so the
/// space between them is pulled in to the type scale's line height.
struct SunHeadline: View {
    let before: String
    let sun: String
    var spec: TypeSpec = .title
    @ScaledMetric private var scaled: CGFloat

    init(before: String, sun: String, spec: TypeSpec = .title) {
        self.before = before
        self.sun = sun
        self.spec = spec
        _scaled = ScaledMetric(wrappedValue: spec.size, relativeTo: spec.style)
    }

    /// Negative: how much closer the second line sits than the font would put it.
    private var pull: CGFloat {
        guard let line = spec.lineHeight else { return 0 }
        let size = spec.scaled(scaled)
        return line / spec.size * size - size * TypeSpec.naturalLine
    }

    var body: some View {
        VStack(alignment: .leading, spacing: before.isEmpty ? 0 : pull) {
            if !before.isEmpty { Text(before).noctis(spec) }
            Text(sun).noctis(spec, .sun)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(before.isEmpty ? sun : "\(before) \(sun)")
        .accessibilityAddTraits(.isHeader)
    }
}
