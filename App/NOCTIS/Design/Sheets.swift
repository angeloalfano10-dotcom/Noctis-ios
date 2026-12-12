import SwiftUI

extension String {
    /// Without spaces and line breaks at either end.
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// The frame of a sheet: a heading, a close button, the content scrolling, and an optional bar of actions pinned below.
struct SheetPage<Header: View, Content: View, Bar: View>: View {
    var detail: String?
    let onClose: () -> Void
    private let header: Header
    private let content: Content
    private let bar: Bar

    init(detail: String? = nil, onClose: @escaping () -> Void,
         @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content, @ViewBuilder bar: () -> Bar) {
        self.detail = detail
        self.onClose = onClose
        self.header = header()
        self.content = content()
        self.bar = bar()
    }

    /// Where the heading starts when the sheet opens. It is below the soft edge, so at rest nothing is dimmed.
    private static var restingTop: CGFloat { 30 }

    /// What scrolls up under the grabber and the close button fades out over this much, instead of running into them. The
    /// edge only touches content that has moved up into it: the heading at rest starts below it.
    private static var topEdge: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 26)
            Rectangle()
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Ink.night.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 14) {
                        header
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.trailing, 56)          // room for the close button, which stays put
                        if let detail {
                            Text(detail).noctis(.body, .muted).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    content
                }
                .padding(.horizontal, Metric.margin)
                .padding(.top, Self.restingTop)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
            .mask(alignment: .top) { Self.topEdge }
            HStack {
                Spacer()
                CloseButton(action: onClose)
            }
            .padding(.horizontal, Metric.margin)
            .padding(.top, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bar }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Ink.night)
        .preferredColorScheme(.dark)
        .toasts()
    }
}

extension SheetPage where Bar == EmptyView {
    init(detail: String? = nil, onClose: @escaping () -> Void,
         @ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.init(detail: detail, onClose: onClose, header: header, content: content) { EmptyView() }
    }
}

/// The strip of actions pinned to the bottom of a sheet.
struct SheetBar<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 4) { content }
            .padding(.horizontal, Metric.margin)
            .padding(.vertical, 12)
            .background {
                Ink.night.overlay(alignment: .top) { Hairline() }.ignoresSafeArea(edges: .bottom)       // solid: nothing shows through the buttons
            }
    }
}
