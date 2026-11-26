import Foundation

/// Fixed v1 Explore 命理學堂 path module ids (NS-68).
///
/// Order is intentional and immutable for v1:
/// 十二宮職掌 → 十四主星性格 → 日主/五行 basics → 四化 intro.
enum ExplorePathModuleId: String, CaseIterable, Equatable, Sendable, Identifiable {
    case twelvePalaces = "palace_roles"
    case fourteenStars = "major_stars"
    case dayMasterWuxing = "day_master_wuxing"
    case sihuaIntro = "sihua_intro"

    var id: String { rawValue }

    /// Zero-based index in the fixed progressive path.
    var pathIndex: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }

    /// Traditional Chinese module title.
    var titleZh: String {
        switch self {
        case .twelvePalaces: return "十二宮職掌"
        case .fourteenStars: return "十四主星性格"
        case .dayMasterWuxing: return "日主與五行"
        case .sihuaIntro: return "四化入門"
        }
    }

    /// English secondary title.
    var titleEn: String {
        switch self {
        case .twelvePalaces: return "Twelve palaces"
        case .fourteenStars: return "Fourteen major stars"
        case .dayMasterWuxing: return "Day Master & five elements"
        case .sihuaIntro: return "Sihua introduction"
        }
    }

    /// Optional NS-47 glossary key when encyclopedia entry exists.
    var glossaryKey: String {
        switch self {
        case .twelvePalaces: return "ziwei.twelve_palaces"
        case .fourteenStars: return "ziwei.fourteen_stars"
        case .dayMasterWuxing: return "bazi.wuxing"
        case .sihuaIntro: return "ziwei.sihua"
        }
    }
}

/// Chart facts used to personalize Explore lessons (NS-68 / NS-121).
///
/// Pulled from stored 八字 日主 / 月柱 + 紫微 命宮 — never generic horoscope paste.
struct ExploreChartFacts: Equatable, Sendable {
    /// 日主 label, e.g. `壬水`.
    let dayMaster: String
    /// 命宮主星 names (order preserved).
    let mingGongStars: [String]
    /// 月柱 gan-zhi label when known (NS-121 adjacent bridge), e.g. `甲寅`.
    let monthPillar: String

    init(
        dayMaster: String,
        mingGongStars: [String],
        monthPillar: String = ""
    ) {
        self.dayMaster = dayMaster
        self.mingGongStars = mingGongStars
        self.monthPillar = monthPillar
    }

    var mingGongLabel: String {
        DualIdentitySummary.mingLabel(from: mingGongStars)
    }

    /// Whether 命宮主星 are present (distinctive for NS-121 palace→stars nudge).
    var hasMingGongStars: Bool {
        !mingGongStars.isEmpty
    }

    /// Whether we have enough natal facts for personal grounding.
    var hasGrounding: Bool {
        !dayMaster.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !mingGongStars.isEmpty
    }

    static func from(
        identity: DualIdentitySummary?,
        natal: NatalBaZi? = nil
    ) -> ExploreChartFacts {
        ExploreChartFacts(
            dayMaster: identity?.dayMaster ?? "",
            mingGongStars: identity?.mingGongStars ?? [],
            monthPillar: natal?.monthLabel ?? ""
        )
    }
}

/// One finite Explore path lesson (NS-68 / NS-107 locate).
struct ExplorePathLesson: Equatable, Identifiable, Sendable {
    let id: ExplorePathModuleId
    let titleZh: String
    let titleEn: String
    /// Opening grounding line tied to *this* chart (繁中).
    let groundingZh: String
    /// Optional English grounding.
    let groundingEn: String?
    /// Lesson body in 繁體中文 (session target ≤ ~3 minutes).
    let bodyZh: String
    let bodyEn: String?
    /// Closing reflection — agency, not prophecy.
    let closeZh: String
    let closeEn: String?
    let glossaryKey: String
    /// Optional in-lesson 「找找你的盤」 locate before 「學完了」 (NS-107).
    let locate: ExploreLocateStep?

    var title: String { titleZh }

    func grounding(language: AppPreferencesStore.Language) -> String {
        if language == .en, let groundingEn, !groundingEn.isEmpty {
            return groundingEn
        }
        return groundingZh
    }

    func body(language: AppPreferencesStore.Language) -> String {
        if language == .en, let bodyEn, !bodyEn.isEmpty {
            return bodyEn
        }
        return bodyZh
    }

    func close(language: AppPreferencesStore.Language) -> String {
        if language == .en, let closeEn, !closeEn.isEmpty {
            return closeEn
        }
        return closeZh
    }
}

/// Path-row presentation state for Explore hub list.
enum ExplorePathRowState: Equatable, Sendable {
    /// Suggested as today's one new step (or first unread).
    case suggested
    /// Available to open (unlocked; may re-read).
    case available
    /// Completed — may re-read anytime.
    case completed
    /// Locked until prior modules complete + daily unlock gate.
    case locked
}

struct ExplorePathRow: Equatable, Identifiable, Sendable {
    let id: ExplorePathModuleId
    let state: ExplorePathRowState

    var titleZh: String { id.titleZh }
    var titleEn: String { id.titleEn }
}

/// Localization keys for Explore progressive path chrome (NS-68).
enum ExplorePathKeys {
    static let pathTitle = "explore_path.title"
    static let pathSubtitle = "explore_path.subtitle"
    static let todayStep = "explore_path.today_step"
    static let doneCTA = "explore_path.done_cta"
    static let doneState = "explore_path.done_state"
    static let seeOnChart = "explore_path.see_on_chart"
    static let lockedHint = "explore_path.locked_hint"
    static let sessionHint = "explore_path.session_hint"
    static let reRead = "explore_path.reread"

    static let all: [String] = [
        pathTitle, pathSubtitle, todayStep, doneCTA, doneState,
        seeOnChart, lockedHint, sessionHint, reRead,
    ]
}

/// Bilingual chrome for Explore 「循序命理學堂」 (繁中 primary).
enum ExplorePathL10n {
    private static let zhHant: [String: String] = [
        ExplorePathKeys.pathTitle: "循序命理學堂",
        ExplorePathKeys.pathSubtitle: "用你自己的盤，一次只學一小層。",
        ExplorePathKeys.todayStep: "今日可學的一小步",
        ExplorePathKeys.doneCTA: "學完了",
        ExplorePathKeys.doneState: "今日這一層已收下",
        ExplorePathKeys.seeOnChart: "在命盤上看看",
        ExplorePathKeys.lockedHint: "明天再解鎖下一層——不著急。",
        ExplorePathKeys.sessionHint: "約三分鐘 · 學完可停",
        ExplorePathKeys.reRead: "再讀一次",
    ]

    private static let en: [String: String] = [
        ExplorePathKeys.pathTitle: "Layered academy",
        ExplorePathKeys.pathSubtitle: "One small layer at a time — on your chart.",
        ExplorePathKeys.todayStep: "Today's small step",
        ExplorePathKeys.doneCTA: "Done for now",
        ExplorePathKeys.doneState: "This layer is complete",
        ExplorePathKeys.seeOnChart: "See on my chart",
        ExplorePathKeys.lockedHint: "Tomorrow unlocks the next layer — no rush.",
        ExplorePathKeys.sessionHint: "About 3 minutes · stop whenever",
        ExplorePathKeys.reRead: "Read again",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }
}

/// Curated stub lessons for the fixed Explore path (NS-68).
///
/// Content mirrors `backend/app/content/explore_path/modules.json` until CMS
/// (NS-47) owns long-form encyclopedia entries. Templates inject chart tokens.
enum ExplorePathLibrary {
    /// Target session length in minutes (acceptance ≤ 3).
    static let sessionMinutesTarget = 3

    /// Fragments banned from lesson copy (fear / medical / financial / streak guilt).
    static let bannedFragments: [String] = [
        "大凶", "倒霉", "必死", "破財必", "生病", "癌症", "保證獲利",
        "一定發財", "斷簽", "連續打卡", "錯過就沒了", "你不學會",
    ]

    /// Fixed progressive order for v1.
    static var orderedIds: [ExplorePathModuleId] { ExplorePathModuleId.allCases }

    /// Build a personalized lesson from stored chart facts.
    static func lesson(
        for moduleId: ExplorePathModuleId,
        facts: ExploreChartFacts
    ) -> ExplorePathLesson {
        let dm = displayDayMaster(facts.dayMaster)
        let ming = displayMingGong(facts)

        switch moduleId {
        case .twelvePalaces:
            return ExplorePathLesson(
                id: .twelvePalaces,
                titleZh: moduleId.titleZh,
                titleEn: moduleId.titleEn,
                groundingZh: "你的命宮主星是「\(ming)」——十二宮像人生房間，命宮是你坐下的那一間。",
                groundingEn: "Your 命宮 is colored by 「\(ming)」— the twelve palaces are life rooms; 命宮 is where you sit.",
                bodyZh: """
                十二宮不是判決書，是十二個可以走進的房間：命、兄弟、夫妻、子女、財帛、疾厄、遷移、交友、官祿、田宅、福德、父母。
                先認房間職掌，再看星曜怎麼佈局。今天只要記住：命宮談「我是誰的底色」，其他宮談關係與場域。
                不算命，是學地圖——你隨時可以停在這一層。
                """,
                bodyEn: """
                The twelve palaces are rooms, not verdicts. Learn what each room is for before reading stars.
                命宮 is your base tone; other palaces are relationships and domains. Stop whenever — one layer is enough.
                """,
                closeZh: "地圖認一層就好。下一層是主星性格，不必今天硬學完。",
                closeEn: "One map layer is enough. Major-star temperament can wait for another day.",
                glossaryKey: moduleId.glossaryKey,
                locate: ExploreLocateBuilder.locateStep(for: .twelvePalaces, facts: facts)
            )

        case .fourteenStars:
            return ExplorePathLesson(
                id: .fourteenStars,
                titleZh: moduleId.titleZh,
                titleEn: moduleId.titleEn,
                groundingZh: "命宮見「\(ming)」——十四主星像性格音色，同一顆星在不同宮會換表達。",
                groundingEn: "命宮 shows 「\(ming)」— major stars are tonal colors that shift by palace.",
                bodyZh: """
                十四主星分紫微系與天府系。先辨「這顆星在說什麼傾向」，再談吉凶標籤。
                廟旺不是保證，陷地不是詛咒——亮度談表達力度，不談命運判決。
                用你命宮那一顆（或一組）當錨：它偏主導、謀略、還是庫藏？選一個詞就夠。
                """,
                bodyEn: """
                Fourteen majors split into Zi Wei and Tian Fu series. Name the tendency before any luck label.
                Brightness is expression strength, not a curse or guarantee. Anchor on your 命宮 star(s) with one word.
                """,
                closeZh: "認得音色，就先停。星曜百科可以之後再翻。",
                closeEn: "Recognize the tone, then stop. The encyclopedia can wait.",
                glossaryKey: moduleId.glossaryKey,
                locate: ExploreLocateBuilder.locateStep(for: .fourteenStars, facts: facts)
            )

        case .dayMasterWuxing:
            return ExplorePathLesson(
                id: .dayMasterWuxing,
                titleZh: moduleId.titleZh,
                titleEn: moduleId.titleEn,
                groundingZh: "你的日主是「\(dm)」——八字以日干為我，五行是節奏不是成績單。",
                groundingEn: "Your Day Master is 「\(dm)」— stems name “me”; five elements are rhythm, not a report card.",
                bodyZh: """
                日主是八字的「我」。五行生剋描述張力與資源流動，不是道德分數。
                缺什麼不代表你壞；旺什麼也不保證你贏。比較有用的問法是：今天哪一種節奏比較貼近你？
                把日主當身份座標，把五行當天氣——可觀察，可調整，不必恐懼。
                """,
                bodyEn: """
                Day Master is “me” in BaZi. Five-element flow is tension and resource, not morality.
                Ask which rhythm fits today — identity as coordinates, elements as weather you can meet calmly.
                """,
                closeZh: "認得日主就夠了。喜用神細節留給之後，不必一次背完。",
                closeEn: "Knowing your Day Master is enough. Favorable-element detail can wait.",
                glossaryKey: moduleId.glossaryKey,
                locate: ExploreLocateBuilder.locateStep(for: .dayMasterWuxing, facts: facts)
            )

        case .sihuaIntro:
            return ExplorePathLesson(
                id: .sihuaIntro,
                titleZh: moduleId.titleZh,
                titleEn: moduleId.titleEn,
                groundingZh: "日主「\(dm)」· 命宮「\(ming)」——四化是飛動的標註，不是威脅信。",
                groundingEn: "Day Master 「\(dm)」 · 命宮 「\(ming)」— 四化 are flying notes, not threat letters.",
                bodyZh: """
                祿、權、科、忌是四種動態：資源、主導、能見度、需要照顧的張力。
                化忌常指出你最想釐清的地方，不是威脅信。化祿也不保證躺贏。
                先學會辨認四個標籤，再談飛入哪一宮。今天只練「看見」，不練預言。
                """,
                bodyEn: """
                Lu / Quan / Ke / Ji mark resource, agency, visibility, and tension to tend.
                Ji is not doom — it often names what wants clarity. Learn the four labels before palace flights.
                """,
                closeZh: "四化入門到此。想對照詞彙可進命理學堂；想回盤上驗證就點下面。",
                closeEn: "Sihua intro ends here. Glossary or chart peek are optional — your call.",
                glossaryKey: moduleId.glossaryKey,
                locate: ExploreLocateBuilder.locateStep(for: .sihuaIntro, facts: facts)
            )
        }
    }

    static func containsBannedLanguage(_ text: String) -> Bool {
        bannedFragments.contains { text.contains($0) }
    }

    /// Audit all stub bodies for banned tone (tests / CI).
    static func allLessonBodies(facts: ExploreChartFacts = ExploreChartFacts(dayMaster: "壬水", mingGongStars: ["紫微"])) -> [String] {
        orderedIds.map { lesson(for: $0, facts: facts).bodyZh }
    }

    private static func displayDayMaster(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "（尚未排盤）" : trimmed
    }

    private static func displayMingGong(_ facts: ExploreChartFacts) -> String {
        if facts.mingGongStars.isEmpty {
            return facts.dayMaster.isEmpty ? "（命宮待確認）" : "命宮"
        }
        return facts.mingGongLabel
    }
}

/// Local progress + one-new-unlock-per-day gate (NS-68).
enum ExplorePathProgressStore {
    private static let completedKey = "northstar.explorePath.completedIds"
    private static let unlockedThroughKey = "northstar.explorePath.unlockedThrough"
    private static let lastUnlockDayKey = "northstar.explorePath.lastUnlockDay"

    /// Highest unlocked path index (0 = first module only).
    static func unlockedThroughIndex(defaults: UserDefaults = .standard) -> Int {
        let raw = defaults.object(forKey: unlockedThroughKey) as? Int
        let maxIndex = ExplorePathModuleId.allCases.count - 1
        return min(max(raw ?? 0, 0), maxIndex)
    }

    static func completedIds(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: completedKey) ?? [])
    }

    static func isCompleted(_ id: ExplorePathModuleId, defaults: UserDefaults = .standard) -> Bool {
        completedIds(defaults: defaults).contains(id.rawValue)
    }

    static func lastUnlockDayKey(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: lastUnlockDayKey)
    }

    /// Mark lesson complete (re-readable forever). Unlock is handled by ``syncDailyUnlock``.
    static func markCompleted(
        _ id: ExplorePathModuleId,
        defaults: UserDefaults = .standard
    ) {
        var done = completedIds(defaults: defaults)
        done.insert(id.rawValue)
        defaults.set(Array(done).sorted(), forKey: completedKey)
    }

    /// Advance at most one new module unlock per calendar day when the frontier is done.
    ///
    /// Call on Explore appear and after 「學完了」. Completing two lessons the same day
    /// does not unlock a third — tomorrow's sync opens the next layer.
    @discardableResult
    static func syncDailyUnlock(
        on dayKey: String,
        defaults: UserDefaults = .standard
    ) -> Bool {
        if lastUnlockDayKey(defaults: defaults) == dayKey {
            return false
        }
        let unlocked = unlockedThroughIndex(defaults: defaults)
        let maxIndex = ExplorePathModuleId.allCases.count - 1
        guard unlocked < maxIndex else { return false }
        let frontier = ExplorePathModuleId.allCases[unlocked]
        guard isCompleted(frontier, defaults: defaults) else { return false }
        defaults.set(unlocked + 1, forKey: unlockedThroughKey)
        defaults.set(dayKey, forKey: lastUnlockDayKey)
        return true
    }

    static func dayKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    /// Reset store (tests).
    static func reset(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: completedKey)
        defaults.removeObject(forKey: unlockedThroughKey)
        defaults.removeObject(forKey: lastUnlockDayKey)
    }

    /// Build path rows with suggested / available / completed / locked states.
    static func rows(
        on dayKey: String? = nil,
        defaults: UserDefaults = .standard
    ) -> [ExplorePathRow] {
        if let dayKey {
            _ = syncDailyUnlock(on: dayKey, defaults: defaults)
        }
        let unlocked = unlockedThroughIndex(defaults: defaults)
        let done = completedIds(defaults: defaults)
        var suggestedAssigned = false
        return ExplorePathModuleId.allCases.map { id in
            let completed = done.contains(id.rawValue)
            if completed {
                return ExplorePathRow(id: id, state: .completed)
            }
            if id.pathIndex > unlocked {
                return ExplorePathRow(id: id, state: .locked)
            }
            if !suggestedAssigned {
                suggestedAssigned = true
                return ExplorePathRow(id: id, state: .suggested)
            }
            return ExplorePathRow(id: id, state: .available)
        }
    }

    /// The single suggested next module (at most one new unlock cue).
    ///
    /// NS-121 — prefer a tomorrow bookmark when that module is unlocked and incomplete.
    static func suggestedModule(defaults: UserDefaults = .standard) -> ExplorePathModuleId? {
        if let booked = ExploreNextCuriosityStore.bookmarkedModuleId(defaults: defaults),
           !isCompleted(booked, defaults: defaults),
           booked.pathIndex <= unlockedThroughIndex(defaults: defaults) {
            return booked
        }
        return rows(defaults: defaults).first(where: { $0.state == .suggested })?.id
    }
}
