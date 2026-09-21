import Foundation

/// Canonical product naming for user-facing surfaces.
/// Home screen / splash / push / in-app chrome use **北辰**.
/// Bundle ID stays `app.beichen.ios`; Xcode target remains NorthStar.
enum Brand {
    /// App Store display / home screen / splash / push brand.
    static let appName = "北辰"

    /// Short product line (zh-Hant).
    static let taglineZh = "每天一句，說得出口的生活指引。"

    /// Wellness disclaimer footer (NS-51 store framing — not 算命/占卜).
    static let wellnessFooterZh = "生活觀察與節奏提示 · 說清楚傾向與代價 · 非占卜服務"

    /// Privacy one-liner (NS-77 / NS-51).
    static let privacyPromiseZh =
        "你的出生資料只用於排盤與生活建議，不會出售，也不會拿去給第三方做行銷。"

    /// App Store / in-app Privacy Policy URL (NS-51).
    static let privacyPolicyURL = URL(string: "https://northstar.app/privacy")!

    /// Profile / settings link label (zh-Hant).
    static let privacyPolicyLinkZh = "隱私權政策"
}
