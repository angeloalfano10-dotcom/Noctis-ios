import SwiftUI
import NoctisCore

// The "Quiet" design: warm paper, one ink, one amber, very large light numerals, and almost nothing else. These are the
// parts the three tabs, the wake sheet, the night and the morning are built from.

enum Quiet {
    /// The amber of dots, rings and the sunrise bar. It is for shapes only: words in amber use `Ink.accent`.
    static let amber = Color(hex: 0xD9741A)
    /// The same amber on the night screen, where it is a little lighter.
    static let amberNight = Color(hex: 0xFFB36B)
    static let dawnBlue = Color(hex: 0x9FB1FF)

    /// The night screen: a warm near-black, cream light, and the greys between.
    static let night = Color(hex: 0x0B0A0C)
    static let nightInk = Color(hex: 0xE9E1D2)
    static let nightMuted = Color(hex: 0xA29B90)
    static let nightDim = Color(hex: 0x8F897E)

    /// Side margin of every page.
    static let margin: CGFloat = 28
}

// MARK: - The two small eggs

/// An egg: round on top, a little flatter underneath. The shape of NOCTIS's eyes, and of the mark in the corner.
struct Egg: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        let shoulder = r.minY + h * 0.6
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: shoulder))
        p.addCurve(to: CGPoint(x: r.midX, y: r.minY),
                   control1: CGPoint(x: r.minX, y: r.minY + h * 0.268),
                   control2: CGPoint(x: r.minX + w * 0.224, y: r.minY))
        p.addCurve(to: CGPoint(x: r.maxX, y: shoulder),
                   control1: CGPoint(x: r.maxX - w * 0.224, y: r.minY),
                   control2: CGPoint(x: r.maxX, y: r.minY + h * 0.268))
        p.addCurve(to: CGPoint(x: r.midX, y: r.maxY),
                   control1: CGPoint(x: r.maxX, y: r.minY + h * 0.82),
                   control2: CGPoint(x: r.maxX - w * 0.224, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.minX, y: shoulder),
                   control1: CGPoint(x: r.minX + w * 0.224, y: r.maxY),
                   control2: CGPoint(x: r.minX, y: r.minY + h * 0.82))
        p.closeSubpath()
        return p
    }
}

// MARK: - The top of a page

/// The page's name on the left and, on the right, the two small eyes. They are the way to the profile.
struct QuietHeader: View {
    @Environment(\.noctisActions) private var actions
    let title: String
    var showsProfile = true

    var body: some View {
        HStack {
            Text(title)
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(Ink.primary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if showsProfile {
                Button(action: actions.profile) {
                    HStack(spacing: 5) {
                        Egg().fill(Ink.primary).frame(width: 10, height: 12)
                        Egg().fill(Ink.primary).frame(width: 10, height: 12)
                    }
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle(scale: 0.92))
                .accessibilityLabel("Profile")
                .accessibilityHint("Your account and the app’s settings")
            }
        }
        .padding(.horizontal, Quiet.margin)
        .frame(minHeight: 44)
        .padding(.top, 6)
        .background(Ink.page)
    }
}

// MARK: - A page

private struct QuietHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// The frame of a tab: the header pinned at the top, the content scrolling under it, an optional footer pinned above the tab
/// bar. When the content is shorter than the screen it still fills it, so `Spacer`s in the content work.
struct QuietScreen<Content: View, Footer: View>: View {
    @Environment(AppModel.self) private var model
    let title: String
    var showsHeader = true
    private let content: Content
    private let footer: Footer

    init(title: String, showsHeader: Bool = true, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.title = title
        self.showsHeader = showsHeader
        self.content = content()
        self.footer = footer()
    }

    @State private var minHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SampleBanner(inline: true).padding(.bottom, 8)
                content
            }
            .padding(.horizontal, Quiet.margin)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .refreshable {
            model.refresh(force: true)
            try? await Task.sleep(for: .milliseconds(400))
            while model.isRefreshing, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)) }
        }
        // How tall the room for the content is, so a short page still fills it and its Spacers have something to push against.
        .background(GeometryReader { geo in Color.clear.preference(key: QuietHeightKey.self, value: geo.size.height) })
        .onPreferenceChange(QuietHeightKey.self) { minHeight = $0 }
        .safeAreaInset(edge: .top, spacing: 0) {
            if showsHeader { QuietHeader(title: title) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer
        }
        .background(Ink.page.ignoresSafeArea())
    }
}

extension QuietScreen where Footer == EmptyView {
    init(title: String, showsHeader: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(title: title, showsHeader: showsHeader, content: content, footer: { EmptyView() })
    }
}

// MARK: - Words and numbers

/// The small capital label above a number: WAKE, LAST NIGHT.
struct QuietLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.system(.caption, weight: .semibold))
            .tracking(1.2)
            .foregroundStyle(Ink.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A big light number: the wake time, the hours slept, the time on the night screen.
struct QuietNumber: View {
    let text: String
    var suffix: String = ""
    var size: CGFloat = 140
    var weight: Font.Weight = .light
    var color: Color = Ink.primary
    var suffixColor: Color = Ink.secondary
    @ScaledMetric private var scaled: CGFloat

    init(_ text: String, suffix: String = "", size: CGFloat = 140, weight: Font.Weight = .light,
         color: Color = Ink.primary, suffixColor: Color = Ink.secondary) {
        self.text = text
        self.suffix = suffix
        self.size = size
        self.weight = weight
        self.color = color
        self.suffixColor = suffixColor
        _scaled = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scaled * 0.07) {
            Text(text)
                .font(.system(size: scaled, weight: weight).monospacedDigit())
                .tracking(-scaled * 0.045)
                .foregroundStyle(color)
            if !suffix.isEmpty {
                Text(suffix)
                    .font(.system(size: max(scaled * 0.19, 15), weight: .medium))
                    .foregroundStyle(suffixColor)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text + (suffix.isEmpty ? "" : " " + suffix))
    }
}

/// A sentence in two tones: the first part in ink, the rest in grey.
struct QuietSentence: View {
    let lead: String?
    let rest: Text

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let lead {
                Text(lead).foregroundStyle(Ink.primary)
            }
            rest.foregroundStyle(Ink.secondary)
        }
        .font(.system(.title2, weight: .semibold))
        .tracking(-0.4)
        .lineSpacing(2)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A line of small grey print with an optional amber dot in front.
struct QuietNote: View {
    let text: String
    var dot = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if dot { Circle().fill(Quiet.amber).frame(width: 7, height: 7).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 } }
            Text(text).font(.subheadline).foregroundStyle(Ink.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The main button

/// The big ink pill at the foot of a page.
struct QuietButton: View {
    let title: String
    var busy = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title)
                    .font(.system(.body, weight: .semibold))
                    .foregroundStyle(Ink.onButton)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy { EyesLoader(width: 46, color: Ink.onButton) }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Capsule().fill(Ink.button))
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(scale: 0.97, haptic: true))
        .disabled(busy)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(busy ? "\(title), working" : title)
    }
}

/// A plain amber word that does something: "Change".
struct QuietTextButton: View {
    let title: String
    var role: InkRole = .accent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(role.color)
                .padding(.horizontal, 8)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(scale: 0.96))
    }
}

/// A row on a quiet page: a word on the left, a grey word on the right, a line above.
struct QuietRow: View {
    let title: String
    var value: String = ""
    var chevron = true

    var body: some View {
        HStack(spacing: 12) {
            Text(title).font(.body).foregroundStyle(Ink.primary)
            Spacer(minLength: 8)
            if !value.isEmpty {
                Text(value).font(.body).foregroundStyle(Ink.secondary).multilineTextAlignment(.trailing)
            }
            if chevron { Chevron() }
        }
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .overlay(alignment: .top) { Hairline() }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The tab bar

/// Three words and a dot under the one you are on.
struct QuietTabBar: View {
    @Binding var tab: MainTab

    private static let items: [(tab: MainTab, name: String, id: String)] = [
        (.tonight, "Tonight", "tab.tonight"), (.sleep, "Sleep", "tab.sleep"), (.device, "NOCTIS", "tab.device"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Self.items, id: \.id) { item in
                let on = tab == item.tab
                Button {
                    guard !on else { return }
                    Haptics.selection()
                    withAnimation(Pace.page) { tab = item.tab }
                } label: {
                    VStack(spacing: 6) {
                        Text(item.name)
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(on ? Ink.primary : Ink.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Circle()
                            .fill(on ? Quiet.amber : .clear)
                            .frame(width: 5, height: 5)
                            .scaleEffect(on ? 1 : 0.2)
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle(scale: 0.95))
                .accessibilityLabel(item.name)
                .accessibilityIdentifier(item.id)
                .accessibilityAddTraits(on ? [.isSelected] : [])
            }
        }
        .padding(.horizontal, Quiet.margin)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .background(Ink.page)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tabs")
    }
}

// MARK: - Time, in the phone's own way of writing it

enum QuietTime {
    /// "7:15" and "AM", from a moment: the number is what is big on the screen, the other part is small beside it. On a phone set
    /// to 24 hours there is no second part.
    static func parts(_ date: Date) -> (hm: String, ap: String) {
        let text = date.formatted(.dateTime.hour().minute())
        let pieces = text.split(whereSeparator: { $0 == " " || $0 == "\u{202F}" || $0 == "\u{00A0}" }).map(String.init)
        if pieces.count == 2, pieces[1].contains(where: \.isLetter), pieces[0].contains(where: \.isNumber) { return (pieces[0], pieces[1]) }
        return (text, "")
    }

    static func short(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

    /// "7 h 04": hours and zero-padded minutes, as the big sleep figure.
    static func hoursMinutes(_ seconds: TimeInterval) -> String {
        let total = Int((max(0, seconds) / 60).rounded())
        return "\(total / 60) h " + String(format: "%02d", total % 60)
    }
}
