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
    /// Present when guidance is BaZi-derived (NS-73/74).
    let dayMasterLabelZh: String?
    let dayPillarLabel: String?
    let tenGodZh: String?

    init(
        headline: String,
        body: String,
        focus: String,
        doList: [String],
        dontList: [String],
        categories: [Category],
        invitation: String,
        dayMasterLabelZh: String? = nil,
        dayPillarLabel: String? = nil,
        tenGodZh: String? = nil
    ) {
        self.headline = headline
        self.body = body
        self.focus = focus
        self.doList = doList
        self.dontList = dontList
        self.categories = categories
        self.invitation = invitation
        self.dayMasterLabelZh = dayMasterLabelZh
        self.dayPillarLabel = dayPillarLabel
        self.tenGodZh = tenGodZh
    }
}

/// Facade: BaZi-derived guidance with seed fallback (NS-73 / NS-74).
enum DailyGuidanceLibrary {
    static func guidance(
        for date: Date = .now,
        profile: LocalUserProfile,
        cachedChart: DualChartResponse? = nil
    ) -> DailyGuidance {
        if let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: cachedChart) {
            return BaZiDailyEngine.guidance(
                natal: natal,
                on: date,
                displayName: profile.displayName
            )
        }
        return seedFallback(for: date, profile: profile)
    }

    static func notificationBody(
        for date: Date = .now,
        profile: LocalUserProfile,
        cachedChart: DualChartResponse? = nil
    ) -> String {
        let g = guidance(for: date, profile: profile, cachedChart: cachedChart)
        if let dm = g.dayMasterLabelZh {
            let line = g.headline
            if line.count <= 36 {
                return "\(dm) · \(line)"
            }
            return "\(dm) · \(String(line.prefix(32)))…"
        }
        return g.headline
    }

    // MARK: - Seed fallback (pre-natal / cast failure only)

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

    private static func seedFallback(for date: Date, profile: LocalUserProfile) -> DailyGuidance {
        let cal = Calendar.current
        let dayOfYear = cal.ordinality(of: .day, in: .year, for: date) ?? 1
        let salt = profile.birthMonth * 31 + profile.birthDay
        let seed = seeds[abs(dayOfYear + salt) % seeds.count]
        let name = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let who = name.isEmpty ? "你" : name
        return DailyGuidance(
            headline: seed.headline,
            body: seed.body,
            focus: seed.focus,
            doList: [seed.doItem],
            dontList: [seed.dontItem],
            categories: [
                .init(id: "career", title: "事業", score: 60, line: seed.career),
                .init(id: "love", title: "感情", score: 60, line: seed.love),
                .init(id: "energy", title: "體力", score: 60, line: seed.energy),
                .init(id: "mood", title: "心情", score: 60, line: seed.mood),
            ],
            invitation: "\(who)，打開 \(Brand.appName)，對一下今日的自己。"
        )
    }
}
