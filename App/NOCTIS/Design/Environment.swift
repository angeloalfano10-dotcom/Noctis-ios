import SwiftUI

private struct NoctisNowKey: EnvironmentKey {
    static let defaultValue: @Sendable (Date) -> Date = { $0 }
}

extension EnvironmentValues {
    /// What time the screens think it is. The real time, except in the debug demo, which pins it so screenshots match.
    var noctisNow: @Sendable (Date) -> Date {
        get { self[NoctisNowKey.self] }
        set { self[NoctisNowKey.self] = newValue }
    }
}
