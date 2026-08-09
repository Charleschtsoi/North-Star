import Foundation

/// Offline daily life-guidance (Co-Star tone × 水墨 wellness framing).
struct DailyGuidance: Equatable, Sendable {
    struct Category: Equatable, Identifiable, Sendable {
        let id: String
        let title: String
        let score: Int
        let line: String
    }

    let headline: String
    let body: String
    let focus: String
    let doList: [String]
    let dontList: [String]
    let categories: [Category]
    let invitation: String
}

enum DailyGuidanceLibrary {
    private struct Seed {
        let headline: String
        let body: String
        let focus: String
        let doItem: String
        let dontItem: String
        let career: String
        let love: String
        let energy: String
        let mood: String
    }

    /// Direct, slightly sharp, agency-first — Product Spec §4.2 tone.
    private static let seeds: [Seed] = [
        .init(
            headline: "今天先別急著說服別人",
            body: "你的力氣適合向內校準。先把一句真話對自己說清楚，外面的談判自然會輕一點。",
            focus: "自持",
            doItem: "寫下今天唯一要守住的界線",
            dontItem: "用解釋換取認同",
            career: "少開會，多收斂產出。",
            love: "少辯贏，多聽完。",
            energy: "午后適合散步，不適合硬撐。",
            mood: "情緒可以來，不必立刻下判決。"
        ),
        .init(
            headline: "慾望和本質在拉扯",
            body: "你會想同時抓住很多可能。今天選一個就好——不是放棄，是讓注意力有重量。",
            focus: "抉擇",
            doItem: "只推進一件真正重要的事",
            dontItem: "同時開三條情緒戰場",
            career: "深工優先，雜訊延後。",
            love: "說清楚期待，比暗示有用。",
            energy: "睡眠比社交更保值。",
            mood: "把比較關掉一小時。"
        ),
        .init(
            headline: "別在今天硬談感情的事",
            body: "語氣容易偏銳。不是不能說，是適合先把溫度降下來，再決定要不要打開那個話題。",
            focus: "關係",
            doItem: "用一則短訊表達關心，不談結論",
            dontItem: "深夜翻舊帳",
            career: "協作可以，對抗先放。",
            love: "空間比追問更有效。",
            energy: "肩頸需要放鬆，不是再一杯咖啡。",
            mood: "允許尷尬存在，不必填滿。"
        ),
        .init(
            headline: "今天適合向內走，不適合遠走",
            body: "外面的刺激很誘人，但你真正缺的是整合。把一天收成一個清楚的小段落。",
            focus: "修整",
            doItem: "整理一個抽屜或一個待辦清單",
            dontItem: "臨時決定長途奔波",
            career: "複盤比開新戰場划算。",
            love: "陪自己吃飯，也算約會。",
            energy: "早一點關螢幕。",
            mood: "安靜不是空，是恢復。"
        ),
        .init(
            headline: "你的慾望很亮，節奏要慢半拍",
            body: "衝勁有用，但今天的優勢在精準。慢半秒的選擇，比瞬間反應更貼近你。",
            focus: "節奏",
            doItem: "回覆重要訊息前先讀兩遍",
            dontItem: "用速度證明自己",
            career: "細節會成為你的盔甲。",
            love: "真誠比表演動人。",
            energy: "運動量適中即可。",
            mood: "把焦慮翻譯成下一步行動。"
        ),
        .init(
            headline: "把力氣用在可移動的地方",
            body: "改不了的先放下，改得了的先動一步。你不需要贏過今天，只需要移動它。",
            focus: "行動",
            doItem: "完成一件 25 分鐘內可做完的事",
            dontItem: "跟不可控的結果耗著",
            career: "交付小而完整的成果。",
            love: "具體幫助勝過空泛承諾。",
            energy: "喝水，比再加行程重要。",
            mood: "進步可以很小，仍然算數。"
        ),
        .init(
            headline: "少比較，多校準",
            body: "別人的進度不是你的地圖。回到自己的步幅——北辰只問你有沒有對齊自己。",
            focus: "定位",
            doItem: "寫下「今天對我而言的成功」一句",
            dontItem: "滑到心疼的社群帳號",
            career: "用自己的標準收工。",
            love: "別用別人的關係衡量你的。",
            energy: "戶外光比螢幕光更補。",
            mood: "嫉妒來了就點名，然後放手。"
        ),
        .init(
            headline: "留白也是進度",
            body: "不是每一天都要推進。修復與整合也算前進——給系統一點冷卻時間。",
            focus: "安穩",
            doItem: "安排一段無計畫的空白",
            dontItem: "用忙碌逃避疲倦",
            career: "合併會議，刪掉表演性行程。",
            love: "一起安靜，也是親密。",
            energy: "午睡二十分鐘可以很奢侈。",
            mood: "什麼都不生產，也仍然值得。"
        ),
    ]

    static func guidance(for date: Date = .now, profile: LocalUserProfile) -> DailyGuidance {
        let cal = Calendar.current
        let dayOfYear = cal.ordinality(of: .day, in: .year, for: date) ?? 1
        let salt = profile.birthMonth * 31 + profile.birthDay + (profile.gender == "male" ? 17 : 3)
        let idx = abs(dayOfYear + salt) % seeds.count
        let seed = seeds[idx]
        let scores = scoreSet(dayOfYear: dayOfYear, salt: salt)
        let name = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let who = name.isEmpty ? "你" : name

        return DailyGuidance(
            headline: seed.headline,
            body: seed.body,
            focus: seed.focus,
            doList: [seed.doItem],
            dontList: [seed.dontItem],
            categories: [
                .init(id: "career", title: "事業", score: scores[0], line: seed.career),
                .init(id: "love", title: "感情", score: scores[1], line: seed.love),
                .init(id: "energy", title: "體力", score: scores[2], line: seed.energy),
                .init(id: "mood", title: "心情", score: scores[3], line: seed.mood),
            ],
            invitation: "\(who)，打開北辰，對一下今日的自己。"
        )
    }

    static func notificationBody(for date: Date = .now, profile: LocalUserProfile) -> String {
        let g = guidance(for: date, profile: profile)
        return "\(g.headline)"
    }

    private static func scoreSet(dayOfYear: Int, salt: Int) -> [Int] {
        // Stable 55…92 band — feels like Co-Star meters without claiming cosmic truth.
        (0..<4).map { i in
            55 + abs((dayOfYear * (i + 3) + salt * (i + 1)) % 38)
        }
    }
}
