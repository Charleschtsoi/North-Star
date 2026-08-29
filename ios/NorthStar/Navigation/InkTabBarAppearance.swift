import SwiftUI
import UIKit

/// Applies Product Spec §4.1 水墨 tokens to `UITabBar` (opaque ink void + 硃紅 tint).
enum InkTabBarAppearance {
    /// Void background (#0C0C0C family) used behind tab chrome.
    static let backgroundUIColor = UIColor(Color.northStarVoid)

    /// Selected item — 硃紅 accent.
    static let selectedUIColor = UIColor(Color.northStarCinnabar)

    /// Unselected item — parchment at reduced opacity.
    static let unselectedUIColor = UIColor(Color.northStarParchment.opacity(0.45))

    /// Configure global `UITabBar` appearance once per process.
    static func apply() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = backgroundUIColor
        appearance.shadowColor = UIColor(Color.northStarGold.opacity(0.12))

        let item = UITabBarItemAppearance()
        item.normal.iconColor = unselectedUIColor
        item.normal.titleTextAttributes = [
            .foregroundColor: unselectedUIColor,
            .font: UIFont.systemFont(ofSize: 10, weight: .medium),
        ]
        item.selected.iconColor = selectedUIColor
        item.selected.titleTextAttributes = [
            .foregroundColor: selectedUIColor,
            .font: UIFont.systemFont(ofSize: 10, weight: .semibold),
        ]
        appearance.stackedLayoutAppearance = item
        appearance.inlineLayoutAppearance = item
        appearance.compactInlineLayoutAppearance = item

        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
        UITabBar.appearance().tintColor = selectedUIColor
        UITabBar.appearance().unselectedItemTintColor = unselectedUIColor
        UITabBar.appearance().isTranslucent = false
    }

    /// Snapshot of token hex strings for unit tests (水墨 design contract).
    static var tokenHexSnapshot: [String: String] {
        [
            "void": "#0C0C0C",
            "cinnabar": "#C41E3A",
            "gold": "#D4AF37",
            "parchment": "#F5F0E8",
            "ink": "#1A1A1A",
        ]
    }
}
