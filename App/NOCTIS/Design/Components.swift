import SwiftUI
import NoctisCore

// MARK: - Press feedback

/// Every button gives a little under the finger and springs back.
struct PressStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    var haptic = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && haptic { Haptics.tap() }
            }
    }
}

// MARK: - Buttons

enum ButtonIcon {
    case glyph(GlyphData.Name)
    case google
    case apple
}

/// The pill buttons. One look for a primary action, one for the choice beside it, one for a quiet way out.
struct PillButton: View {
    enum Kind { case primary, secondary, quiet, destructive }

    let title: String
    var kind: Kind = .primary
    var icon: ButtonIcon?
    var busy = false
    var fills = true
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    private var ink: Color {
        switch kind {
        case .primary: return Ink.buttonInk
        case .secondary: return Ink.cream
        case .quiet: return Ink.muted
        case .destructive: return Ink.error
        }
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                HStack(spacing: 10) {
                    if let icon { iconView(icon) }
                    Text(title)
                        .noctis(.button, role)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .opacity(busy ? 0 : 1)
                if busy { EyesLoader(width: 46, color: ink) }
            }
            .padding(.horizontal, kind == .quiet ? 12 : 24)
            .padding(.vertical, 8)
            .frame(maxWidth: fills ? .infinity : nil, minHeight: kind == .quiet ? 44 : Metric.controlHeight)
            .background { backdrop }
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(scale: kind == .quiet ? 0.98 : 0.97, haptic: kind != .quiet))
        .disabled(busy)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(busy ? "\(title), working" : title)
    }

    private var role: InkRole {
        switch kind {
        case .primary: return .buttonInk
        case .secondary: return .cream
        case .quiet: return .muted
        case .destructive: return .error
        }
    }

    @ViewBuilder private var backdrop: some View {
        switch kind {
        case .primary:
            Capsule().fill(Ink.button)
        case .secondary:
            Capsule().fill(Ink.control).overlay(Capsule().strokeBorder(Ink.hair, lineWidth: 1))
        case .quiet:
            Color.clear
        case .destructive:
            Capsule().fill(Ink.error.opacity(0.10)).overlay(Capsule().strokeBorder(Ink.error.opacity(0.35), lineWidth: 1))
        }
    }

    @ViewBuilder private func iconView(_ icon: ButtonIcon) -> some View {
        switch icon {
        case .glyph(let name): Glyph(name: name, size: 20, color: ink)
        case .google: GoogleG(size: 19)
        case .apple:
            Image(systemName: "apple.logo")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(ink)
                .accessibilityHidden(true)
        }
    }
}

/// A smaller pill, for an action that sits inside a card.
struct SmallPill: View {
    let title: String
    var tone: InkRole = .cream
    var prominent = false
    var busy = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title)
                    .noctis(.label, prominent ? .buttonInk : tone)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)      // a button's word is never broken across lines
                    .opacity(busy ? 0 : 1)
                if busy { EyesLoader(width: 34, color: prominent ? Ink.buttonInk : Ink.cream) }
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(Capsule().fill(prominent ? Ink.button : Ink.control))
            .overlay(Capsule().strokeBorder(prominent ? Color.clear : Ink.hair, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(haptic: true))
        .disabled(busy)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(busy ? "\(title), working" : title)
    }
}

// MARK: - Surfaces

/// A card: the site's tile, with a rim of light along its top edge.
struct Tile<Content: View>: View {
    var selected = false
    var padding: CGFloat = Metric.cardPadding
    private let content: Content

    init(selected: Bool = false, padding: CGFloat = Metric.cardPadding, @ViewBuilder content: () -> Content) {
        self.selected = selected
        self.padding = padding
        self.content = content()
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous) }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Ink.pebble : Ink.tile, in: shape)
            .overlay(shape.strokeBorder(
                LinearGradient(colors: [Color.white.opacity(selected ? 0.16 : 0.10), Color.white.opacity(0.03)],
                               startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
}

struct Hairline: View {
    @Environment(\.displayScale) private var displayScale
    var body: some View {
        Rectangle().fill(Ink.rule).frame(height: 1 / displayScale).accessibilityHidden(true)
    }
}

/// The small heading above a group of cards, in the site's dawn colour.
struct SectionLabel: View {
    let title: String
    var body: some View {
        Text(title).noctis(.eyebrow, .dawn).accessibilityAddTraits(.isHeader)
    }
}

/// A row inside a card: an icon, a title with a line under it, and something at the end.
struct RowItem<Trailing: View>: View {
    let glyph: GlyphData.Name?
    let title: String
    var detail: String?
    var tone: InkRole = .cream
    var glyphTint: Color = Ink.dawn
    private let trailing: Trailing

    init(glyph: GlyphData.Name? = nil, glyphTint: Color = Ink.dawn, title: String, detail: String? = nil, tone: InkRole = .cream,
         @ViewBuilder trailing: () -> Trailing) {
        self.glyph = glyph
        self.glyphTint = glyphTint
        self.title = title
        self.detail = detail
        self.tone = tone
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 14) {
            if let glyph {
                Glyph(name: glyph, size: 21, color: glyphTint)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Ink.control))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).noctis(.label, tone).fixedSize(horizontal: false, vertical: true)
                if let detail, !detail.isEmpty {
                    Text(detail).noctis(.small, .muted).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.vertical, 14)
        .padding(.horizontal, Metric.rowPadding)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

extension RowItem where Trailing == EmptyView {
    init(glyph: GlyphData.Name? = nil, glyphTint: Color = Ink.dawn, title: String, detail: String? = nil, tone: InkRole = .cream) {
        self.init(glyph: glyph, glyphTint: glyphTint, title: title, detail: detail, tone: tone) { EmptyView() }
    }
}

/// The chevron at the end of a row that opens something.
struct Chevron: View {
    var body: some View { Glyph(name: .back, size: 18, color: Ink.ash).rotationEffect(.degrees(180)) }
}

// MARK: - Notices

struct Notice: View {
    enum Kind { case info, error }
    let text: String
    var kind: Kind = .info

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Glyph(name: .info, size: 18, color: kind == .error ? Ink.error : Ink.ash)
            Text(text)
                .noctis(.small, kind == .error ? .error : .muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .onAppear {
            if kind == .error { AccessibilityNotification.Announcement(text).post() }
        }
    }
}

// MARK: - Status

/// A small dot for how NOCTIS is right now: lit when it answers, breathing while the app looks, a ring when it is out of reach.
struct StatusDot: View {
    enum Condition { case online, resting, working, away }
    let condition: Condition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        ZStack {
            switch condition {
            case .online:
                Circle().fill(Ink.ok)
            case .resting:
                Circle().fill(Ink.amber)
            case .working:
                Circle().fill(Ink.amber).opacity(pulse ? 0.35 : 1)
            case .away:
                Circle().strokeBorder(Ink.ash, lineWidth: 1.5)
            }
        }
        .frame(width: 9, height: 9)
        .onAppear {
            guard condition == .working, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Avatar and marks

struct Avatar: View {
    let initial: String
    var size: CGFloat = 38

    var body: some View {
        ZStack {
            Circle().fill(Ink.control)
            Circle().strokeBorder(Ink.hair, lineWidth: 1)
            if initial.isEmpty {
                Glyph(name: .person, size: size * 0.5, color: Ink.cream)
            } else {
                Text(initial.prefix(1).uppercased()).noctis(.label)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// "offhours": the lowercase wordmark with its amber crescent.
struct OffhoursMark: View {
    var body: some View {
        HStack(spacing: 6) {
            CrescentShape().fill(Ink.amber).frame(width: 19, height: 19)
            Text("offhours").noctis(.mark)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("offhours")
    }
}

// MARK: - Progress through setup

struct StepBar: View {
    let count: Int
    /// Counted from 0.
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i <= current ? Ink.amber : Ink.control)
                    .frame(height: 4)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current + 1) of \(count)")
    }
}

// MARK: - Choices

/// A row of two or three choices with a pill that glides to the one picked.
struct Segmented: View {
    let items: [String]
    @Binding var selection: Int
    @Namespace private var glide

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items.indices, id: \.self) { i in
                Button {
                    guard selection != i else { return }
                    Haptics.selection()
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { selection = i }
                } label: {
                    Text(items[i])
                        .noctis(.label, selection == i ? .buttonInk : .muted)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if selection == i {
                                Capsule().fill(Ink.button).matchedGeometryEffect(id: "pill", in: glide)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == i ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Ink.control))
        .overlay(Capsule().strokeBorder(Ink.hair, lineWidth: 1))
    }
}

// MARK: - Text fields

/// A text field in the app's look. The caller owns the focus state, so a form can move from one field to the next.
struct NoctisField<Tag: Hashable>: View {
    let title: String
    @Binding var text: String
    let tag: Tag
    var focus: FocusState<Tag?>.Binding
    var prompt = ""
    var secure = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var capitalization: TextInputAutocapitalization = .never
    var submitLabel: SubmitLabel = .next
    var onSubmit: () -> Void = {}

    @State private var revealed = false

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Metric.fieldRadius, style: .continuous) }

    var body: some View {
        let isFocused = focus.wrappedValue == tag
        VStack(alignment: .leading, spacing: 8) {
            Text(title).noctis(.small, .muted).accessibilityHidden(true)
            HStack(spacing: 6) {
                entry
                    .noctis(.body)
                    .tint(Ink.amber)
                    .focused(focus, equals: tag)
                    .keyboardType(keyboard)
                    .textContentType(contentType)
                    .textInputAutocapitalization(capitalization)
                    .autocorrectionDisabled()
                    .submitLabel(submitLabel)
                    .onSubmit(onSubmit)
                    .accessibilityLabel(title)
                if secure {
                    Button {
                        let wasFocused = focus.wrappedValue == tag
                        revealed.toggle()
                        if wasFocused { DispatchQueue.main.async { focus.wrappedValue = tag } }
                    } label: {
                        Glyph(name: revealed ? .eyeOff : .eye, size: 21, color: Ink.ash).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(revealed ? "Hide password" : "Show password")
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, secure ? 6 : 16)
            .frame(minHeight: 54)
            .background(Ink.tile, in: shape)
            .overlay(shape.strokeBorder(isFocused ? Ink.amber.opacity(0.85) : Ink.lift, lineWidth: isFocused ? 1.5 : 1))
            .animation(.easeOut(duration: 0.15), value: isFocused)
            .contentShape(shape)
            .onTapGesture { focus.wrappedValue = tag }
        }
    }

    @ViewBuilder private var entry: some View {
        if secure && !revealed {
            SecureField("", text: $text, prompt: Text(prompt).foregroundColor(Ink.ash))
        } else {
            TextField("", text: $text, prompt: Text(prompt).foregroundColor(Ink.ash))
        }
    }
}

/// A multi-line text box with a count under it.
struct NoctisTextBox: View {
    let title: String
    @Binding var text: String
    let limit: Int
    var prompt = ""
    var minHeight: CGFloat = 120
    @FocusState private var focused: Bool

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Metric.fieldRadius, style: .continuous) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .noctis(.body)
                    .tint(Ink.amber)
                    .scrollContentBackground(.hidden)
                    .focused($focused)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(minHeight: minHeight)
                    .accessibilityLabel(title)
                if text.isEmpty {
                    Text(prompt)
                        .noctis(.body, .ash)
                        .padding(.horizontal, 17)
                        .padding(.vertical, 16)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .background(Ink.tile, in: shape)
            .overlay(shape.strokeBorder(focused ? Ink.amber.opacity(0.85) : Ink.lift, lineWidth: focused ? 1.5 : 1))
            .animation(.easeOut(duration: 0.15), value: focused)
            .onChange(of: text) { _, now in
                if now.count > limit { text = String(now.prefix(limit)) }
            }
            HStack {
                Spacer()
                Text("\(text.count) of \(limit)")
                    .noctis(.small, text.count >= limit ? .dawn : .ash, tabular: true)
                    .accessibilityLabel("\(text.count) of \(limit) characters")
            }
        }
    }
}

// MARK: - Shake

/// A short shake from side to side, for a code that wasn't right. Drive `progress` upward by whole numbers.
struct Shake: GeometryEffect {
    var travel: CGFloat = 9
    var shakes: CGFloat = 3
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(progress * .pi * shakes * 2), y: 0))
    }
}
