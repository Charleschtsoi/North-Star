import Foundation

/// Free / premium visibility rules for widget score categories (NS-62 / NS-42).
///
/// Free keeps the glance teaser (identity + one-liner) and at most one score
/// category on the medium face. Premium may show the full daily score strip.
enum WidgetScorePolicy {
    /// Free-tier visible category ids (事業 teaser only).
    static let freeVisibleIDs: [String] = ["career"]

    /// Premium-tier visible category ids (matches Daily 「今日四象」).
    static let premiumVisibleIDs: [String] = ["career", "love", "energy", "mood"]

    /// Filter score categories for the widget face.
    static func visibleCategories(
        from categories: [WidgetScoreCategory],
        isPremium: Bool
    ) -> [WidgetScoreCategory] {
        let allowed = Set(isPremium ? premiumVisibleIDs : freeVisibleIDs)
        return categories.filter { allowed.contains($0.id) }
    }

    /// Whether the medium widget should render a score strip at all.
    static func showsScoreStrip(isPremium: Bool, categories: [WidgetScoreCategory]) -> Bool {
        !visibleCategories(from: categories, isPremium: isPremium).isEmpty
    }
}
