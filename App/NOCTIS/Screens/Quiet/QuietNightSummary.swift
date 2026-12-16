import SwiftUI
import NoctisCore

/// One night in the quiet style: a small label, the hours of quiet as a very large number, one thin line for the night, and one
/// sentence. Used on Tonight in the morning, on the Sleep tab, and on the screen after a night.
struct QuietNightSummary: View {
    enum Voice { case morning, history }

    let night: SleepNight
    let label: String
    var voice: Voice = .history
    var tooShort = false

    private var readable: Bool { night.hasSleep && !tooShort }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            QuietLabel(label)
            QuietNumber(readable ? QuietTime.hoursMinutes(night.observedQuietTime) : "No data", size: 104)
                .padding(.top, 2)
                .padding(.leading, -4)
            Text(caption)
                .font(.subheadline)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            if night.hasObservedData {
                NightTraceView(night: night)
                    .padding(.top, 26)
                HStack {
                    Text(QuietTime.short(night.start))
                    Spacer()
                    Text(QuietTime.short(night.end))
                }
                .font(.footnote)
                .foregroundStyle(Ink.secondary)
                .padding(.top, 6)
                .accessibilityHidden(true)
            }
            Text(sentence)
                .font(.system(.title2, weight: .semibold))
                .tracking(-0.4)
                .foregroundStyle(Ink.primary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 30)
        }
        .accessibilityElement(children: .contain)
    }

    private var caption: String {
        if readable { return "quiet, estimated from room sound" }
        if tooShort { return "NOCTIS needs ten minutes of room readings" }
        return night.hasObservedData ? "too little quiet time to estimate" : "no usable readings this night"
    }

    private var sentence: String {
        guard readable else { return "Not enough to tell how the night went." }
        let woke = night.lightWake
        let time = QuietTime.short(woke ?? night.end)
        switch voice {
        case .morning:
            return woke != nil ? "NOCTIS woke you at \(time), at a stirring moment." : "You were up at \(time)."
        case .history:
            return woke != nil ? "Woken at \(time), between sounds." : "Up at \(time)."
        }
    }
}

/// A line that opens to show more: "Tomorrow morning", "More".
struct QuietDisclosure<Content: View>: View {
    let title: String
    var value: String = ""
    @State private var open = false
    private let content: Content

    init(_ title: String, value: String = "", @ViewBuilder content: () -> Content) {
        self.title = title
        self.value = value
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(Pace.state) { open.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Text(title).font(.body).foregroundStyle(Ink.primary)
                    Spacer(minLength: 8)
                    if !value.isEmpty { Text(value).font(.body).foregroundStyle(Ink.secondary) }
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Ink.tertiary)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(RowPressStyle())
            .accessibilityValue(open ? "Open" : "Closed")
            .accessibilityHint(open ? "Closes this" : "Opens this")
            if open {
                content
                    .padding(.bottom, 16)
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .top) { Hairline() }
    }
}
