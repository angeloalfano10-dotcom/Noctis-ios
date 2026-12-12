import SwiftUI
import UIKit

/// The few places where SwiftUI hands the look to UIKit: the tab bar.
@MainActor
enum Appearance {
    static func apply() {
        let font = UIFont(name: ManropeWeight.semibold.fontName, size: 11) ?? .systemFont(ofSize: 11, weight: .semibold)
        let idle = UIColor(Ink.ash)
        let selected = UIColor(Ink.amber)

        let item = UITabBarItemAppearance()
        item.normal.iconColor = idle
        item.normal.titleTextAttributes = [.font: font, .foregroundColor: idle]
        item.selected.iconColor = selected
        item.selected.titleTextAttributes = [.font: font, .foregroundColor: selected]

        let bar = UITabBarAppearance()
        if #available(iOS 26, *) {
            bar.configureWithDefaultBackground()          // the system's own glass bar
        } else {
            bar.configureWithOpaqueBackground()
            bar.backgroundColor = UIColor(Ink.night).withAlphaComponent(0.94)
            bar.shadowColor = UIColor(Ink.rule)
        }
        bar.stackedLayoutAppearance = item
        bar.inlineLayoutAppearance = item
        bar.compactInlineLayoutAppearance = item

        UITabBar.appearance().standardAppearance = bar
        UITabBar.appearance().scrollEdgeAppearance = bar
        UITabBar.appearance().unselectedItemTintColor = idle
    }
}
