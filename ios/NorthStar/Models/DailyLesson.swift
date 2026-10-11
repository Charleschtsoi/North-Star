import Foundation

/// Anchor kind for a 「今日一識」 micro-lesson (NS-64).
///
/// Lessons are keyed to something visible in *today's* chart — either the
/// 流日 干支 (stem/branch) or a 流日-activated 紫微 star — never an infinite feed.
enum DailyLessonAnchorKind: String, Equatable, Sendable, CaseIterable {
    case ganzhi
    case star
}

/// One finite 命理 micro-lesson for the Daily surface (NS-64).
struct DailyLesson: Equatable, Sendable, Identifiable {
    /// Stable template id, e.g. `stem.甲` or `star.紫微`.
    let id: String
    /// Anchor classification for analytics / routing.
    let kind: DailyLessonAnchorKind
    /// Display term tied to today (天干 / 地支 / 星曜 name).
    let termZh: String
    /// Optional English term label.
    let termEn: String?
    /// Lesson body in 繁體中文 (≤ ~120 characters).
    let bodyZh: String
    /// Optional English body.
    let bodyEn: String?
    /// NS-47 glossary entry key for 「學多一點」 (stub-safe).
    let glossaryKey: String
    /// ISO day key this lesson was resolved for (`yyyy-MM-dd`).
    let dayKey: String

    /// Traditional Chinese character count of the lesson body (acceptance ≤ 120).
    var bodyZhCharacterCount: Int {
        bodyZh.count
    }

    /// Whether the 繁中 body meets the micro-lesson length budget.
    var isWithinLengthBudget: Bool {
        bodyZhCharacterCount <= DailyLessonLibrary.maxBodyZhCharacters
    }
}

/// Localization keys for the Daily 「今日一識」 card (NS-64).
enum DailyLessonKeys {
    static let title = "daily_lesson.title"
    static let primaryCTA = "daily_lesson.primary_cta"
    static let primaryCTADone = "daily_lesson.primary_cta_done"
    static let learnMore = "daily_lesson.learn_more"
    static let reflectionFrame = "daily_lesson.reflection_frame"
    static let topicFormat = "daily_lesson.topic_format"

    static let all: [String] = [
        title, primaryCTA, primaryCTADone, learnMore, reflectionFrame, topicFormat,
    ]
}

/// Bilingual copy for Daily micro-lesson chrome (繁中 primary).
enum DailyLessonL10n {
    private static let zhHant: [String: String] = [
        DailyLessonKeys.title: "今日一識",
        DailyLessonKeys.primaryCTA: "讀完了",
        DailyLessonKeys.primaryCTADone: "已收下",
        DailyLessonKeys.learnMore: "學多一點",
        DailyLessonKeys.reflectionFrame: "供反思，不是判決",
        DailyLessonKeys.topicFormat: "關於「%@」",
    ]

    private static let en: [String: String] = [
        DailyLessonKeys.title: "Today's insight",
        DailyLessonKeys.primaryCTA: "Got it",
        DailyLessonKeys.primaryCTADone: "Saved",
        DailyLessonKeys.learnMore: "Learn more",
        DailyLessonKeys.reflectionFrame: "For reflection — not a verdict",
        DailyLessonKeys.topicFormat: "About “%@”",
    ]

    static func string(_ key: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let table = language == .en ? en : zhHant
        return table[key] ?? zhHant[key] ?? key
    }

    static func topicLine(term: String, language: AppPreferencesStore.Language = .zhHant) -> String {
        let format = string(DailyLessonKeys.topicFormat, language: language)
        return String(format: format, term)
    }
}

/// Approved template facts for stem / star micro-lessons (NS-64).
///
/// LLM polish is out of scope; engines supply the anchor id, copy stays curated.
enum DailyLessonLibrary {
    /// Acceptance: lesson length ≤ ~120 繁中 characters.
    static let maxBodyZhCharacters = 120

    /// Card title shown on Daily (繁中).
    static let cardTitleZh = "今日一識"

    /// Primary CTA label (exactly one primary action).
    static let primaryCTAZh = "讀完了"

    /// Secondary learn-more → Explore / glossary (not primary).
    static let learnMoreCTAZh = "學多一點"

    /// Explore tab deep link for 「學多一點」.
    static let exploreDeepLink = AppTab.explore.deepLinkURL

    private struct Template: Equatable {
        let id: String
        let kind: DailyLessonAnchorKind
        let termZh: String
        let termEn: String
        let bodyZh: String
        let bodyEn: String
        let glossaryKey: String
    }

    /// Ten Heavenly Stems — educational, agency-framed (NS-40 tone).
    private static let stemTemplates: [Template] = [
        .init(
            id: "stem.甲", kind: .ganzhi, termZh: "甲", termEn: "Jia",
            bodyZh: "甲木如向上的樹幹。流日見甲，適合開一條清楚的方向，不必一次長成森林。先命名你要長的那一寸。",
            bodyEn: "Jia wood is an upright trunk. When it colors the day, name one clear direction — growth by an inch, not a forest overnight.",
            glossaryKey: "bazi.ganzhi"
        ),
        .init(
            id: "stem.乙", kind: .ganzhi, termZh: "乙", termEn: "Yi",
            bodyZh: "乙木柔軟卻堅韌。今天適合繞過硬牆，用彈性找路。柔軟不是退讓，是換一種推進的節奏。",
            bodyEn: "Yi wood bends without breaking. Today favors flexible paths around walls — softness as rhythm, not surrender.",
            glossaryKey: "bazi.ganzhi"
        ),
        .init(
            id: "stem.丙", kind: .ganzhi, termZh: "丙", termEn: "Bing",
            bodyZh: "丙火像正午的光。適合照亮一件事、說清楚一句話。亮起來之後記得留陰影給自己休息。",
            bodyEn: "Bing fire is midday light. Illuminate one thing clearly — then leave yourself some shade to rest.",
            glossaryKey: "bazi.ganzhi"
        ),
        .init(
            id: "stem.丁", kind: .ganzhi, termZh: "丁", termEn: "Ding",
            bodyZh: "丁火是燈芯的暖。適合細微的專注與陪伴。小光也能照近處；先溫暖手頭這一件。",
            bodyEn: "Ding fire is lamplight. Prefer quiet focus and near-work — a small flame still warms what is close.",
            glossaryKey: "bazi.ganzhi"
        ),
        .init(
            id: "stem.戊", kind: .ganzhi, termZh: "戊", termEn: "Wu",
            bodyZh: "戊土如山，穩而承載。今天適合守住邊界、把承諾落地。穩不是不動，是讓別人知道你站在哪。",
            bodyEn: "Wu earth is a mountain — steady, load-bearing. Hold a boundary and land one promise so others know where you stand.",
            glossaryKey: "bazi.ganzhi"
        ),
        .init(
            id: "stem.己", kind: .ganzhi, termZh: "己", termEn: "Ji",
            bodyZh: "己土如田，養物細膩。適合整理、培育、把細節照顧好。收成來自耐心的耕作，不是喧鬧。",
            bodyEn: "Ji earth is cultivated soil. Tend details and nurture what you already planted — harvest from patience, not noise.",
            glossaryKey: "bazi.ganzhi"
        ),
        .init(
            id: "stem.庚", kind: .ganzhi, termZh: "庚", termEn: "Geng",
            bodyZh: "庚金如刀，宜斷宜捨。今天適合做清楚的取捨。剪掉多餘，留下真正能用的刃。",
            bodyEn: "Geng metal is a blade for clean cuts. Choose what to keep; trim excess so the edge that remains can work.",
            glossaryKey: "bazi.ganzhi"
        ),
        .init(
            id: "stem.辛", kind: .ganzhi, termZh: "辛", termEn: "Xin",
            bodyZh: "辛金如珠玉，重質感與分寸。適合精煉表達、打磨細節。少而準，比多而散更有力。",
            bodyEn: "Xin metal is jewel-fine. Refine one expression; precision beats volume.",
            glossaryKey: "bazi.ganzhi"
        ),
        .init(
            id: "stem.壬", kind: .ganzhi, termZh: "壬", termEn: "Ren",
            bodyZh: "壬水如江河，流動而開闊。適合擴大視野、讓想法流通。記住留岸——流動也需要邊界才不散。",
            bodyEn: "Ren water is a river — wide and moving. Let ideas circulate, and keep a shore so flow does not scatter.",
            glossaryKey: "bazi.ganzhi"
        ),
        .init(
            id: "stem.癸", kind: .ganzhi, termZh: "癸", termEn: "Gui",
            bodyZh: "癸水如雨露，潤物無聲。適合內在整理與溫柔的補充。不必大聲，也能把乾的地方慢慢浸濕。",
            bodyEn: "Gui water is quiet dew. Prefer inward tending — soft replenishment without spectacle.",
            glossaryKey: "bazi.ganzhi"
        ),
    ]

    /// Major-star snippets for 流日 palace anchors (education over prediction).
    private static let starTemplates: [Template] = [
        .init(
            id: "star.紫微", kind: .star, termZh: "紫微", termEn: "Zi Wei",
            bodyZh: "紫微主尊貴與主導。流日觸及它，適合為今天定一個主軸，而不是同時當很多人的指揮官。",
            bodyEn: "Zi Wei speaks to stewardship. When it colors the day, set one main axis — not command of every room.",
            glossaryKey: "ziwei.star.紫微"
        ),
        .init(
            id: "star.天機", kind: .star, termZh: "天機", termEn: "Tian Ji",
            bodyZh: "天機主謀略與變通。今天適合調整計畫、換角度想。機巧要用在解題，不是焦慮空轉。",
            bodyEn: "Tian Ji favors strategy and pivots. Adjust the plan; use cleverness to solve, not to spin.",
            glossaryKey: "ziwei.star.天機"
        ),
        .init(
            id: "star.太陽", kind: .star, termZh: "太陽", termEn: "Tai Yang",
            bodyZh: "太陽主光明與付出。適合分享、說明、把能見度提高一格。照人也記得照顧自己的熱量。",
            bodyEn: "The Sun favors clarity and generosity. Share one thing visibly — and keep some warmth for yourself.",
            glossaryKey: "ziwei.star.太陽"
        ),
        .init(
            id: "star.武曲", kind: .star, termZh: "武曲", termEn: "Wu Qu",
            bodyZh: "武曲主決斷與資源。今天適合把一件財務或事務落地。剛硬之外，也留給協商一點空間。",
            bodyEn: "Wu Qu favors decisive resource moves. Land one practical matter, and leave room to negotiate.",
            glossaryKey: "ziwei.star.武曲"
        ),
        .init(
            id: "star.天同", kind: .star, termZh: "天同", termEn: "Tian Tong",
            bodyZh: "天同主安逸與調和。適合降低強度、尋求共識。舒適不是懶，是讓系統可長期運轉。",
            bodyEn: "Tian Tong favors ease and harmony. Lower intensity and seek agreement — comfort as sustainability.",
            glossaryKey: "ziwei.star.天同"
        ),
        .init(
            id: "star.廉貞", kind: .star, termZh: "廉貞", termEn: "Lian Zhen",
            bodyZh: "廉貞主情感與原則的張力。今天適合誠實對齊價值，而不是用戲劇證明自己在乎。",
            bodyEn: "Lian Zhen holds feeling and principle. Align values honestly — drama is optional.",
            glossaryKey: "ziwei.star.廉貞"
        ),
        .init(
            id: "star.天府", kind: .star, termZh: "天府", termEn: "Tian Fu",
            bodyZh: "天府主庫藏與穩守。適合盤點已有資源、把安全感建立在實際的準備上，而不是猜測。",
            bodyEn: "Tian Fu is a treasury. Inventory what you already hold; build safety on preparation, not guesswork.",
            glossaryKey: "ziwei.star.天府"
        ),
        .init(
            id: "star.太陰", kind: .star, termZh: "太陰", termEn: "Tai Yin",
            bodyZh: "太陰主內斂與感受力。適合安靜整理情緒與關係。夜晚的光也夠——不必強求高調。",
            bodyEn: "Tai Yin favors inward sensing. Quietly sort feelings and ties — moonlight is enough.",
            glossaryKey: "ziwei.star.太陰"
        ),
        .init(
            id: "star.貪狼", kind: .star, termZh: "貪狼", termEn: "Tan Lang",
            bodyZh: "貪狼主欲望與魅力。今天適合選定一個想要的方向，然後適度。多欲可以變成動力，也能分心。",
            bodyEn: "Tan Lang names desire and charm. Pick one want and keep it proportionate — fuel, not scatter.",
            glossaryKey: "ziwei.star.貪狼"
        ),
        .init(
            id: "star.巨門", kind: .star, termZh: "巨門", termEn: "Ju Men",
            bodyZh: "巨門主口舌與洞察。適合把話說清楚、把疑點問明白。銳利可以服務真相，而不是傷害。",
            bodyEn: "Ju Men favors speech and insight. Ask clearly; let sharpness serve truth, not harm.",
            glossaryKey: "ziwei.star.巨門"
        ),
        .init(
            id: "star.天相", kind: .star, termZh: "天相", termEn: "Tian Xiang",
            bodyZh: "天相主印綬與輔助。適合當稱職的協助者，或請人幫忙。對稱為美——付出與界限一起看。",
            bodyEn: "Tian Xiang favors support roles. Help well, or ask for help — symmetry of give and boundary.",
            glossaryKey: "ziwei.star.天相"
        ),
        .init(
            id: "star.天梁", kind: .star, termZh: "天梁", termEn: "Tian Liang",
            bodyZh: "天梁主蔭庇與清高。適合給建議、守原則，但別用「我都是為你好」壓人。清也要溫柔。",
            bodyEn: "Tian Liang favors counsel and principle. Offer advice without the weight of “for your own good.”",
            glossaryKey: "ziwei.star.天梁"
        ),
        .init(
            id: "star.七殺", kind: .star, termZh: "七殺", termEn: "Qi Sha",
            bodyZh: "七殺主衝勁與壓力。今天適合聚焦一場短衝刺，然後收工。力道用對地方，就不必整夜緊繃。",
            bodyEn: "Qi Sha brings drive and pressure. One short sprint, then stop — force used well need not last all night.",
            glossaryKey: "ziwei.star.七殺"
        ),
        .init(
            id: "star.破軍", kind: .star, termZh: "破軍", termEn: "Po Jun",
            bodyZh: "破軍主破舊立新。適合放下一個過時習慣，換一小步新做法。破是為了重建，不是為了混亂。",
            bodyEn: "Po Jun breaks to remake. Drop one outdated habit for a small new practice — rebuild, not chaos.",
            glossaryKey: "ziwei.star.破軍"
        ),
    ]

    private static let stems = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
    private static let majorStars = [
        "紫微", "天機", "太陽", "武曲", "天同", "廉貞",
        "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
    ]

    /// Resolve exactly one lesson for the civil day, tied to 流日 干支 or a 流日 star.
    ///
    /// Preference: even day-of-year → stem from 流日日柱; odd → major star from
    /// the 流日 palace when available, else stem fallback.
    static func resolve(
        for date: Date = .now,
        dayPillarLabel: String?,
        liuriMajorStars: [String] = [],
        calendar: Calendar = .current
    ) -> DailyLesson {
        let dayKey = Self.dayKey(for: date, calendar: calendar)
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        let preferStar = dayOfYear % 2 == 1

        if preferStar, let starLesson = starLesson(
            from: liuriMajorStars,
            dayOfYear: dayOfYear,
            dayKey: dayKey
        ) {
            return starLesson
        }

        return stemLesson(dayPillarLabel: dayPillarLabel, dayOfYear: dayOfYear, dayKey: dayKey)
    }

    /// All curated templates (for tests / length audit).
    static var allTemplatesBodyZh: [(id: String, bodyZh: String)] {
        (stemTemplates + starTemplates).map { ($0.id, $0.bodyZh) }
    }

    // MARK: - Internals

    private static func dayKey(for date: Date, calendar: Calendar) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 0
        let m = comps.month ?? 0
        let d = comps.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    private static func stemLesson(
        dayPillarLabel: String?,
        dayOfYear: Int,
        dayKey: String
    ) -> DailyLesson {
        let stem: String = {
            if let pillar = dayPillarLabel?.trimmingCharacters(in: .whitespacesAndNewlines),
               let first = pillar.first {
                let s = String(first)
                if stems.contains(s) { return s }
            }
            return stems[dayOfYear % stems.count]
        }()
        let template = stemTemplates.first { $0.termZh == stem } ?? stemTemplates[0]
        return makeLesson(from: template, dayKey: dayKey)
    }

    private static func starLesson(
        from candidates: [String],
        dayOfYear: Int,
        dayKey: String
    ) -> DailyLesson? {
        let cleaned = candidates
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { majorStars.contains($0) }
        let pool = cleaned.isEmpty ? majorStars : cleaned
        let pick = pool[dayOfYear % pool.count]
        guard let template = starTemplates.first(where: { $0.termZh == pick }) else {
            return nil
        }
        return makeLesson(from: template, dayKey: dayKey)
    }

    private static func makeLesson(from template: Template, dayKey: String) -> DailyLesson {
        DailyLesson(
            id: template.id,
            kind: template.kind,
            termZh: template.termZh,
            termEn: template.termEn,
            bodyZh: template.bodyZh,
            bodyEn: template.bodyEn,
            glossaryKey: template.glossaryKey,
            dayKey: dayKey
        )
    }
}

/// Local completion flag for today's micro-lesson (finite, day-bound).
enum DailyLessonProgressStore {
    private static let prefix = "northstar.dailyLesson.completed."

    static func isCompleted(dayKey: String, defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: prefix + dayKey)
    }

    static func markCompleted(dayKey: String, defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: prefix + dayKey)
    }
}
