import SwiftUI
import NoctisCore

/// A round mark that is filled with a tick when the choice is the one picked.
struct Radio: View {
    let on: Bool

    var body: some View {
        Image(systemName: on ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundStyle(on ? Ink.accent : Ink.tertiary)
            .symbolEffect(.bounce, value: on)
            .accessibilityHidden(true)
    }
}

/// Warm, Calm or Professional, each with a line to show how it sounds.
struct PersonalityPicker: View {
    let selected: Personality
    let name: String
    let onPick: (Personality) -> Void

    // As on NOCTIS's own Personality page.
    static func summary(_ p: Personality) -> String {
        switch p {
        case .warm: return "Friendly and kind, like a friend"
        case .calm: return "Soft and soothing, for bedtime"
        case .professional: return "Clear and to the point, no small talk"
        }
    }

    static func sample(_ p: Personality, name: String) -> String {
        let who = name.trimmingCharacters(in: .whitespaces)
        switch p {
        case .warm: return "Morning" + (who.isEmpty ? "" : ", \(who)") + ". Coffee with Sam at nine, so there’s time for a slow breakfast."
        case .calm: return "Coffee with Sam, at nine. Nothing before that. Take your time."
        case .professional: return "09:00, coffee with Sam. Nothing before it."
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            ForEach(Personality.allCases) { p in
                let on = p == selected
                Button {
                    guard !on else { return }
                    Haptics.selection()
                    onPick(p)
                } label: {
                    Tile(selected: on) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.rawValue).noctis(.headline)
                                    Text(Self.summary(p)).noctis(.small, .secondary).fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 8)
                                Radio(on: on)
                            }
                            // How it sounds, as NOCTIS would say it.
                            Text(Self.sample(p, name: name))
                                .noctis(.small, on ? .primary : .secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(on ? Ink.accent.opacity(0.14) : Ink.fill,
                                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .buttonStyle(PressStyle(scale: 0.985))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(p.rawValue). \(Self.summary(p)). Example: \(Self.sample(p, name: name))")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: selected)
    }
}

/// The six voices NOCTIS can speak in.
struct VoicePicker: View {
    let selected: Voice
    let onPick: (Voice) -> Void

    static func detail(_ v: Voice) -> String {
        switch v {
        case .emily, .sarah: return "Female voice"
        case .smith, .dryw: return "Male voice"
        case .skye: return "Female voice, lively"
        case .alvin: return "Male voice, warm"
        }
    }

    var body: some View {
        Tile(padding: 0) {
            VStack(spacing: 0) {
                ForEach(Voice.allCases) { v in
                    if v != Voice.allCases.first { Hairline().padding(.leading, Metric.rowInset) }
                    Button {
                        guard v != selected else { return }
                        Haptics.selection()
                        onPick(v)
                    } label: {
                        HStack(spacing: 14) {
                            Glyph(name: .voice, size: 23, color: v == selected ? Ink.accent : Ink.secondary).frame(width: 30)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(v.rawValue).noctis(.label)
                                Text(Self.detail(v)).noctis(.small, .secondary)
                            }
                            Spacer(minLength: 8)
                            Radio(on: v == selected)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, Metric.rowPadding)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowPressStyle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(v.rawValue), \(Self.detail(v))")
                    .accessibilityAddTraits(v == selected ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: selected)
    }
}
