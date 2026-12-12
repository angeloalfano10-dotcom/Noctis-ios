import SwiftUI
import NoctisCore

/// A round mark that is filled when the choice is the one picked.
struct Radio: View {
    let on: Bool

    var body: some View {
        ZStack {
            Circle().fill(on ? Ink.amber : Ink.control)
            if on { Glyph(name: .check, size: 15, color: Ink.buttonInk) }
        }
        .frame(width: 24, height: 24)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: on)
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
        VStack(spacing: 10) {
            ForEach(Personality.allCases) { p in
                let on = p == selected
                Button {
                    guard !on else { return }
                    Haptics.selection()
                    onPick(p)
                } label: {
                    Tile(selected: on) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .center, spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.rawValue).noctis(.headline)
                                    Text(Self.summary(p)).noctis(.small, .muted).fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 8)
                                Radio(on: on)
                            }
                            HStack(alignment: .top, spacing: 8) {
                                Glyph(name: .quote, size: 16, color: on ? Ink.dawn : Ink.ash)
                                Text(Self.sample(p, name: name))
                                    .noctis(.small, on ? .dawn : .muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .overlay(RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
                        .strokeBorder(Ink.amber, lineWidth: on ? 1.5 : 0))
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
                    if v != Voice.allCases.first { Hairline().padding(.leading, Metric.rowPadding + 50) }
                    Button {
                        guard v != selected else { return }
                        Haptics.selection()
                        onPick(v)
                    } label: {
                        HStack(spacing: 14) {
                            Glyph(name: .voice, size: 19, color: v == selected ? Ink.amber : Ink.muted)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(v == selected ? Ink.amber.opacity(0.16) : Ink.control))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(v.rawValue).noctis(.label)
                                Text(Self.detail(v)).noctis(.small, .muted)
                            }
                            Spacer(minLength: 8)
                            Radio(on: v == selected)
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, Metric.rowPadding)
                        .frame(minHeight: 60)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle(scale: 0.99))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(v.rawValue), \(Self.detail(v))")
                    .accessibilityAddTraits(v == selected ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: selected)
    }
}
