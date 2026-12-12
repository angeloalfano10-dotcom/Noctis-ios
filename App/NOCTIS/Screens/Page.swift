import SwiftUI
import NoctisCore

private struct ScrollOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// The page of a tab: the wordmark and the owner's avatar on top, the content scrolling under them. Pull down to ask NOCTIS again.
struct TabPage<Content: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(\.noctisActions) private var actions
    @State private var scrolled = false
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) { content }
                .padding(.horizontal, Metric.margin)
                .padding(.top, 10)
                .padding(.bottom, 36)
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: ScrollOffsetKey.self, value: proxy.frame(in: .named("page")).minY)
                    }
                }
        }
        .coordinateSpace(.named("page"))
        .onPreferenceChange(ScrollOffsetKey.self) { scrolled = $0 < -6 }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { PageBackground() }
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .refreshable {
            model.refresh(force: true)
            try? await Task.sleep(for: .milliseconds(400))
            while model.isRefreshing, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)) }
        }
    }

    private var header: some View {
        HStack {
            OffhoursMark()
            Spacer()
            Button(action: actions.profile) {
                Avatar(initial: model.person?.name.isEmpty == false ? model.person?.name ?? "" : model.name, size: 38)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Profile")
            .accessibilityHint("Your account and the app's settings")
        }
        .padding(.leading, Metric.margin)
        .padding(.trailing, Metric.margin - 6)
        .frame(height: 56)
        .background {
            ZStack(alignment: .bottom) {
                Rectangle().fill(.ultraThinMaterial)
                Hairline()
            }
            .opacity(scrolled ? 1 : 0)
            .ignoresSafeArea(edges: .top)
        }
        .animation(.easeOut(duration: 0.2), value: scrolled)
    }
}

/// A small heading and what belongs under it.
struct LabeledSection<Content: View>: View {
    let title: String
    var trailing: String?
    private let content: Content

    init(_ title: String, trailing: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel(title: title)
                Spacer(minLength: 8)
                if let trailing { Text(trailing).noctis(.small, .muted, tabular: true) }
            }
            content
        }
    }
}

/// The big heading of a tab, with a line of explanation under it.
struct PageTitle: View {
    let before: String
    let sun: String
    var detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SunHeadline(before: before, sun: sun)
            if let detail {
                Text(detail).noctis(.body, .muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
