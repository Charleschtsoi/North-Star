import Foundation

/// Offline daily life-guidance copy (NS-32 / NS-60 / NS-40 tone slice).
/// Wellness / self-discovery framing — not 算命断语.
struct DailyGuidance: Equatable, Sendable {
    let headline: String
    let body: String
    let focus: String
    let invitation: String
}

enum DailyGuidanceLibrary {
    private static let lines: [(String, String, String, String)] = [
        ("先把呼吸放慢半拍", "今天適合把注意力收回自己身上，再決定要回應什麼。", "節奏", "打開北辰，對一下今日的自己。"),
        ("留一點空白給轉念", "不必一次想完所有結果；先完成眼前一件小事就夠。", "清明", "用一分鐘，看看今天的指引。"),
        ("語氣柔一點，界線清一點", "對人溫和，對自己的底線誠實，兩者可以同時成立。", "關係", "回來北辰，溫柔地對齊今日節奏。"),
        ("把力氣用在可移動的地方", "改不了的先放下，改得了的先動一步。", "行動", "點開今日指引，選一件做得到的事。"),
        ("允許情緒路過", "感受可以來，不一定要立刻下結論或做決定。", "安穩", "北辰在，陪你看今天的底色。"),
        ("少比較，多校準", "別人的進度不是你的地圖；回到自己的步幅。", "定位", "打開北辰，確認你的今日方向。"),
        ("收斂雜訊，放大一件事", "資訊會搶注意力；今天只認領一件真正重要的。", "專注", "回來看看今日要守住的焦點。"),
        ("用身體當指南針", "肩頸、睡眠、胃口都在說話——先照顧載體。", "身體", "北辰提醒你：先安頓自己。"),
        ("把期待說清楚", "模糊會耗能；清楚一句話，關係會輕很多。", "表達", "打開今日指引，練習說明白。"),
        ("留白也是進度", "不是每一天都要推進；修復與整合也算前進。", "修整", "來北辰，給今天一個溫柔的註記。"),
        ("選擇比衝動更有力量", "慢半秒的選擇，往往比瞬間反應更貼近你。", "抉擇", "點開北辰，對齊你真正想要的。"),
        ("把善意留給自己", "自我批評不會讓你更快；自我支持才會。", "自持", "回來北辰，領今日的一句支持。"),
    ]

    static func guidance(for date: Date = .now, profile: LocalUserProfile) -> DailyGuidance {
        let cal = Calendar.current
        let dayOfYear = cal.ordinality(of: .day, in: .year, for: date) ?? 1
        let salt = profile.birthMonth * 31 + profile.birthDay + (profile.gender == "male" ? 17 : 3)
        let idx = abs(dayOfYear + salt) % lines.count
        let row = lines[idx]
        let name = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let who = name.isEmpty ? "你" : name
        return DailyGuidance(
            headline: row.0,
            body: row.1,
            focus: row.2,
            invitation: "\(who)，\(row.3)"
        )
    }

    static func notificationBody(for date: Date = .now, profile: LocalUserProfile) -> String {
        let g = guidance(for: date, profile: profile)
        return "\(g.headline)——打開北辰，查看今日指引。"
    }
}
