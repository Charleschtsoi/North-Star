import Foundation

/// Offline 流日 suggestion: natal 日主 × today's 日柱 (NS-73).
enum BaZiDailyEngine {
    struct Transit: Equatable, Sendable {
        let dayPillar: GanZhi
        let tenGod: String
        let group: String
    }

    /// Today's day pillar in Asia/Shanghai civil date (unified 子时).
    static func dayTransit(on date: Date, calendar: Calendar = .current) -> GanZhi {
        var beijing = Calendar(identifier: .gregorian)
        beijing.timeZone = TimeZone(identifier: "Asia/Shanghai")
            ?? TimeZone(secondsFromGMT: 8 * 3600)!
        let parts = beijing.dateComponents([.year, .month, .day], from: date)
        let y = parts.year ?? 2026
        let m = parts.month ?? 1
        let d = parts.day ?? 1
        return FourPillarsCalculator.dayGanZhi(year: y, month: m, day: d)
    }

    static func transit(natal: NatalBaZi, on date: Date) -> Transit {
        let day = dayTransit(on: date)
        let god = TenGods.name(dayMasterStem: natal.dayMasterStem, otherStem: day.stem)
        return Transit(dayPillar: day, tenGod: god, group: TenGods.group(of: god))
    }

    static func guidance(natal: NatalBaZi, on date: Date, displayName: String) -> DailyGuidance {
        let t = transit(natal: natal, on: date)
        let template = Template.forGroup(t.group, tenGod: t.tenGod)
        let scores = scores(for: t, date: date, natal: natal)
        let who = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = who.isEmpty ? "你" : who

        let headline = template.headline
        let body = template.body
            .replacingOccurrences(of: "{日主}", with: natal.dayMasterLabelZh)
            .replacingOccurrences(of: "{流日}", with: t.dayPillar.label)
            .replacingOccurrences(of: "{十神}", with: t.tenGod)

        return DailyGuidance(
            headline: headline,
            body: body,
            focus: template.focus,
            doList: [template.doItem],
            dontList: [template.dontItem],
            categories: [
                .init(id: "career", title: "事業", score: scores[0], line: template.career),
                .init(id: "love", title: "感情", score: scores[1], line: template.love),
                .init(id: "energy", title: "體力", score: scores[2], line: template.energy),
                .init(id: "mood", title: "心情", score: scores[3], line: template.mood),
            ],
            invitation: "\(name)，{日主} · 流日{流日}。"
                .replacingOccurrences(of: "{日主}", with: natal.dayMasterLabelZh)
                .replacingOccurrences(of: "{流日}", with: t.dayPillar.label),
            dayMasterLabelZh: natal.dayMasterLabelZh,
            dayPillarLabel: t.dayPillar.label,
            tenGodZh: t.tenGod
        )
    }

    private static func scores(for transit: Transit, date: Date, natal: NatalBaZi) -> [Int] {
        var beijing = Calendar(identifier: .gregorian)
        beijing.timeZone = TimeZone(identifier: "Asia/Shanghai")
            ?? TimeZone(secondsFromGMT: 8 * 3600)!
        let dayOfYear = beijing.ordinality(of: .day, in: .year, for: date) ?? 1
        let salt = GanZhi.stemsZh.firstIndex(of: natal.dayMasterStem) ?? 0
        let groupBoost: [String: [Int]] = [
            "比劫": [8, 2, 6, 4],
            "食傷": [4, 6, 2, 10],
            "財才": [10, 4, 2, 4],
            "官殺": [6, 2, 4, 0],
            "印綬": [2, 4, 8, 10],
        ]
        let boost = groupBoost[transit.group] ?? [4, 4, 4, 4]
        return (0..<4).map { i in
            let base = 58 + abs((dayOfYear * (i + 3) + salt * (i + 1) + transit.dayPillar.sexagenaryIndex) % 28)
            return min(92, max(55, base + boost[i] - 4))
        }
    }

    private struct Template {
        let headline: String
        let body: String
        let focus: String
        let doItem: String
        let dontItem: String
        let career: String
        let love: String
        let energy: String
        let mood: String

        static func forGroup(_ group: String, tenGod: String) -> Template {
            switch group {
            case "比劫":
                return Template(
                    headline: "今天把力氣留給自己的節奏",
                    body: "你是{日主}，流日{流日}遇{十神}——同氣相求。適合並肩做事，不適合跟人較勁證明自己。",
                    focus: "自持",
                    doItem: "只推進一件你真正在乎的事",
                    dontItem: "用比較換取安全感",
                    career: "協作可以，搶功先放。",
                    love: "平等對話，比贏過對方重要。",
                    energy: "運動適中，別硬撐超過界限。",
                    mood: "同伴感強——記得留下獨處的縫。"
                )
            case "食傷":
                return Template(
                    headline: "表達可以鋒利，但先對準",
                    body: "你是{日主}，流日{流日}是{十神}日。想法會變多、出口會變快——先寫清楚，再決定要不要說出去。",
                    focus: "表達",
                    doItem: "把一個靈感收成可交付的一小段",
                    dontItem: "用諷刺當防衛",
                    career: "產出優於開會表演。",
                    love: "真誠比機鋒動人。",
                    energy: "腦力旺，身體記得補水。",
                    mood: "靈感來了就記下，不必立刻評分。"
                )
            case "財才":
                return Template(
                    headline: "把慾望收成一個清楚的下一步",
                    body: "你是{日主}，流日{流日}見{十神}。機會與慾望並到——今天選一個可移動的目標，比同時抓三個有用。",
                    focus: "抉擇",
                    doItem: "完成一件能看見結果的小交付",
                    dontItem: "同時開三條情緒戰場",
                    career: "談條件前先列底線。",
                    love: "具體安排勝過空泛承諾。",
                    energy: "節奏可以快，睡眠別欠。",
                    mood: "欲望很亮——慢半拍更準。"
                )
            case "官殺":
                return Template(
                    headline: "壓力來了，先對齊規則再動作",
                    body: "你是{日主}，流日{流日}是{十神}。外界要求感偏強——把「必須」拆成可執行的一步，而不是跟整座山對抗。",
                    focus: "界線",
                    doItem: "寫下今天唯一要守住的界線",
                    dontItem: "用解釋換取認同",
                    career: "少開會，多收斂產出。",
                    love: "少辯贏，多聽完。",
                    energy: "肩頸需要放鬆，不是再一杯咖啡。",
                    mood: "緊張可以來，不必立刻下判決。"
                )
            default: // 印綬
                return Template(
                    headline: "今天適合向內走，不適合遠走",
                    body: "你是{日主}，流日{流日}逢{十神}。吸收與整合的日子——把輸入變成一點自己的理解，比追更多資訊重要。",
                    focus: "修整",
                    doItem: "整理一個清單或一段筆記",
                    dontItem: "用忙碌逃避疲倦",
                    career: "複盤比開新戰場划算。",
                    love: "一起安靜，也是親密。",
                    energy: "早一點關螢幕。",
                    mood: "安靜不是空，是恢復。"
                )
            }
        }
    }
}
