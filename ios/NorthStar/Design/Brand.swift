import Foundation

/// Canonical product naming — always **NorthStar** in user-facing surfaces.
/// See Notion: Brand naming — always NorthStar.
enum Brand {
    /// App Store / home screen / splash / push brand.
    static let appName = "NorthStar"

    /// Short product line (zh-Hant), without using BeiChen pinyin.
    static let taglineZh = "八字與紫微，做成每天一句說得出口的指引。"

    /// Wellness disclaimer footer.
    static let wellnessFooterZh = "人格洞察與生活節奏指引 · 非占卜服務"

    /// Privacy one-liner (NS-77).
    static let privacyPromiseZh =
        "你的出生資料只用於排盤與八字生活建議，不會出售或提供給第三方作行銷用途。"
}
