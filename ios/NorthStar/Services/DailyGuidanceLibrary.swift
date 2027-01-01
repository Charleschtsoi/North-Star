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
    /// NS-117 — optional soft dual-lens divergence from daily merge (payload-driven).
    /// Absent / `none` → no 「兩種天氣」 chrome. No new engine math in this field.
    let softDivergence: DailySoftDivergence.Payload?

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
        tenGodZh: String? = nil,
        softDivergence: DailySoftDivergence.Payload? = nil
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
        self.softDivergence = softDivergence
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

    /// Morning push body — canonical 「今日一句」 (NS-101 / NS-99 lead).
    ///
    /// Same string as `guidance.headline` (after PushPayloadBuilder sanitize /
    /// ≤50 truncate). Dual-system bait composites are intentionally removed.
    /// - Parameter record: when true, persist the chosen body (call from scheduler only).
    static func notificationBody(
        for date: Date = .now,
        profile: LocalUserProfile,
        cachedChart: DualChartResponse? = nil,
        record: Bool = false,
        defaults: UserDefaults = .standard
    ) -> String {
        let g = guidance(for: date, profile: profile, cachedChart: cachedChart)
        let payload = PushPayloadBuilder.buildMorning(
            jinYiJu: g.headline,
            dayMaster: g.dayMasterLabelZh,
            dayKey: Self.dayKey(date)
        )
        let body = payload.body

        let fingerprint: String
        if let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: cachedChart) {
            fingerprint = NotificationCopyStore.fingerprint(natal: natal)
        } else {
            fingerprint = "seed|\(profile.birthYear)-\(profile.birthMonth)-\(profile.birthDay)"
        }
        if let existing = NotificationCopyStore.entry(
            fingerprint: fingerprint,
            on: date,
            defaults: defaults
        ) {
            // NS-157 — re-gate stored copy so lock-screen never re-sends a failing string.
            return PushPayloadBuilder.sanitizeAndTruncate(existing.body)
        }
        if record {
            NotificationCopyStore.record(
                fingerprint: fingerprint,
                day: date,
                body: body,
                lineKey: g.headline,
                defaults: defaults
            )
        }
        return body
    }

    /// Morning push title/body/userInfo via NS-101 contract.
    static func morningPushPayload(
        for date: Date = .now,
        profile: LocalUserProfile,
        cachedChart: DualChartResponse? = nil,
        record: Bool = false,
        defaults: UserDefaults = .standard
    ) -> PushPayloadBuilder.Payload {
        let g = guidance(for: date, profile: profile, cachedChart: cachedChart)
        let body = notificationBody(
            for: date,
            profile: profile,
            cachedChart: cachedChart,
            record: record,
            defaults: defaults
        )
        let day = Self.dayKey(date)
        var payload = PushPayloadBuilder.buildMorning(
            jinYiJu: g.headline,
            dayMaster: g.dayMasterLabelZh,
            dayKey: day
        )
        // Prefer the recorded/stable body (same-day idempotency).
        // Keep NS-157 tone metadata from the fresh gate pass.
        payload = PushPayloadBuilder.Payload(
            title: payload.title,
            body: body,
            userInfo: payload.userInfo,
            payloadSource: payload.payloadSource,
            toneResolution: payload.toneResolution,
            toneAnalyticsEvents: payload.toneAnalyticsEvents,
            toneBanClass: payload.toneBanClass
        )
        return payload
    }

    private static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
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
            body: "力氣先留一點給自己。對自己說清楚一句真話，外面的談判會輕很多。",
            focus: "自持",
            doItem: "寫下今天唯一要守住的界線",
            dontItem: "越解釋越求認同，越容易被牽著走",
            career: "少開會，把東西交出去。",
            love: "少辯贏，多聽完。",
            energy: "午后走走，別硬撐。",
            mood: "情緒來了就讓它來。先別下結論。"
        ),
        .init(
            headline: "今天可以什麼都不推進",
            body: "修復也算做事。給自己一點冷卻的時間。",
            focus: "安穩",
            doItem: "安排一段沒有計畫的空白",
            dontItem: "用忙碌蓋疲倦，休息會被一直延後",
            career: "合併會議，刪掉表演性行程。",
            love: "安靜待在一起也很好。",
            energy: "午睡二十分鐘，很奢侈也很夠。",
            mood: "可以少產出。若連休息都不許自己，疲倦會轉成麻木。"
        ),
        .init(
            headline: "把力氣放回身體裡",
            body: "腦很忙的日子，身體通常先喊停。喝水，走動，早一點關螢幕。",
            focus: "回身",
            doItem: "完成一件照顧身體的小事",
            dontItem: "用咖啡硬撐，身體帳單會晚點來",
            career: "短衝刺就好，留下收尾的時間。",
            love: "先安頓自己，再靠近別人。",
            energy: "伸展肩頸五分鐘。",
            mood: "身體鬆了，心才跟得上。"
        ),
        .init(
            headline: "只做一件真正重要的事",
            body: "清單可以很長，力氣有限。今天選一件會讓明天比較輕的事，做完就收。",
            focus: "取捨",
            doItem: "圈出今天唯一要完成的事",
            dontItem: "忙碌假裝有進展，真正重要的事會被擠掉",
            career: "刪掉一個表演性行程。",
            love: "一個真誠的訊息就夠了。",
            energy: "做完就休息。",
            mood: "少而真，比較踏實。"
        ),
    ]

    private static let seedPushLines: [String] = [
        "今天先別急著說服別人",
        "今天可以什麼都不推進",
        "把力氣放回身體裡",
        "只做一件真正重要的事",
        "先對自己說一句真話",
        "給自己一點冷卻的時間",
        "少辯贏，多聽完",
        "安排一段沒有計畫的空白",
        "完成一件照顧身體的小事",
        "刪掉一個表演性行程",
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
            invitation: "\(who)，打開 \(Brand.appName)，看一眼今天的自己。"
        )
    }

    private static func seedPushCandidates(for date: Date, profile: LocalUserProfile) -> [(body: String, lineKey: String)] {
        let cal = Calendar.current
        let dayOfYear = cal.ordinality(of: .day, in: .year, for: date) ?? 1
        let salt = abs(dayOfYear + profile.birthMonth * 31 + profile.birthDay)
        let start = salt % seedPushLines.count
        let rotated = Array(seedPushLines[start...]) + Array(seedPushLines[..<start])
        return rotated.map { line in
            (body: "\(Brand.appName) · \(line)", lineKey: line)
        }
    }

    private static func seedPushPool(for date: Date, profile: LocalUserProfile) -> [String] {
        seedPushCandidates(for: date, profile: profile).map(\.body)
    }

    /// NS-34 — 紫微 fragment for dual-system morning copy.
    static func ziweiPushFragment(from chart: DualChartResponse?) -> String {
        if let palace = chart?.ziwei.palaces.first(where: \.isLife) {
            return "紫微入\(palace.name)"
        }
        return "紫微流日"
    }

    /// Ensure push body names both 八字流日 cues and 紫微.
    static func mergingZiwei(into body: String, chart: DualChartResponse?) -> String {
        if body.contains("紫微") { return body }
        return "\(body) · \(ziweiPushFragment(from: chart))"
    }

}
