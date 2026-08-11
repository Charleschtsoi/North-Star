import Foundation

/// Offline natal life brief — 子平日主 × 月令 × 十神 combinations (NS-83/84, enriched).
struct NatalLifeBrief: Equatable, Sendable {
    struct Area: Equatable, Identifiable, Sendable {
        let id: String
        let title: String
        let body: String
        let watch: String
    }

    /// Short 子平 framing: 日為主、月為提綱、年為本、時為輔.
    let schoolFrame: String
    let dayMasterLabelZh: String
    let elementZh: String
    let elementTitle: String
    let stemFlavor: String
    /// e.g. 「月令未土 · 長夏」
    let monthOrderLabel: String
    /// 調候-inspired season note for 日主 × 月支.
    let seasonNote: String
    let monthStemTenGod: String
    let monthOfficerNote: String
    let yearRootNote: String
    let hourAssistNote: String
    let character: String
    let areas: [Area]
    let lifeWatchouts: [String]
    let disclaimer: String
}

enum NatalLifeBriefEngine {
    static func brief(for natal: NatalBaZi) -> NatalLifeBrief {
        let element = natal.dayMasterElementZh
        let pack = ContentPack.forElement(element)
        let season = MonthSeason.from(branch: natal.monthBranch)
        let monthGod = TenGods.name(
            dayMasterStem: natal.dayMasterStem,
            otherStem: natal.monthStem
        )
        let climate = ClimatePack.note(element: element, season: season)
        let yearRoot = RootPack.yearNote(
            dayElement: element,
            yearBranch: natal.yearBranch
        )
        let hourAssist = RootPack.hourNote(
            dayMasterStem: natal.dayMasterStem,
            hourStem: natal.hourStem
        )

        return NatalLifeBrief(
            schoolFrame: """
            子平命理以日干為「我」，月令為提綱，年柱看根基與出身節奏，時柱看歸宿與發揮。\
            \(Brand.appName) 依此讀你的四柱組合，轉成可實踐的生活觀察——不是判決，是校準。
            """,
            dayMasterLabelZh: natal.dayMasterLabelZh,
            elementZh: element,
            elementTitle: pack.elementTitle,
            stemFlavor: ContentPack.stemFlavor(stem: natal.dayMasterStem),
            monthOrderLabel: "月令\(natal.monthBranch)\(season.branchElementZh) · \(season.labelZh)",
            seasonNote: climate,
            monthStemTenGod: monthGod,
            monthOfficerNote: TenGodPack.note(monthGod),
            yearRootNote: yearRoot,
            hourAssistNote: hourAssist,
            character: pack.character,
            areas: [
                .init(id: "health", title: "健康", body: pack.health, watch: pack.healthWatch),
                .init(id: "career", title: "事業", body: pack.career, watch: pack.careerWatch),
                .init(id: "love", title: "感情", body: pack.love, watch: pack.loveWatch),
                .init(id: "family", title: "家庭", body: pack.family, watch: pack.familyWatch),
            ],
            lifeWatchouts: pack.lifeWatchouts,
            disclaimer: """
            以上依日主、月令與干支組合整理的自我觀察提示，承子平「日為主、月為提綱」的讀法，\
            不是醫療、法律或命運判決。選擇與節奏，仍在你手上。
            """
        )
    }

    static func brief(for profile: LocalUserProfile, cachedChart: DualChartResponse? = nil) -> NatalLifeBrief? {
        guard let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: cachedChart) else {
            return nil
        }
        return brief(for: natal)
    }
}

// MARK: - Month season (月令)

private enum MonthSeason: String, Sendable {
    case spring, summer, autumn, winter, earth

    var labelZh: String {
        switch self {
        case .spring: return "春令"
        case .summer: return "夏令"
        case .autumn: return "秋令"
        case .winter: return "冬令"
        case .earth: return "四季土月"
        }
    }

    var branchElementZh: String {
        switch self {
        case .spring: return "木"
        case .summer: return "火"
        case .autumn: return "金"
        case .winter: return "水"
        case .earth: return "土"
        }
    }

    static func from(branch: String) -> MonthSeason {
        switch branch {
        case "寅", "卯": return .spring
        case "巳", "午": return .summer
        case "申", "酉": return .autumn
        case "亥", "子": return .winter
        default: return .earth // 辰戌丑未
        }
    }
}

// MARK: - 調候-inspired climate (日主 × 月令)

private enum ClimatePack {
    static func note(element: String, season: MonthSeason) -> String {
        switch (element, season) {
        case ("木", .spring):
            return "春令木旺——你生於木氣當令之時，伸展欲強。宜有方向，忌一開春就同時多條線硬衝。"
        case ("木", .summer):
            return "夏令火旺木燥——氣勢外放，也容易耗乾。節奏宜收斂，先養水潤與睡眠，再談擴張。"
        case ("木", .autumn):
            return "秋令金旺剋木——外在標準與壓力較明顯。把原則當刀刃也當界線：剪去多餘，保留主幹。"
        case ("木", .winter):
            return "冬令水旺生木——根基可養，但寒氣重。宜溫養蓄勢，忌在低溫季節硬開新局。"
        case ("木", .earth):
            return "土月木氣受困——想長卻感到厚重。先鬆開責任與泥土感，再談伸展；小步扎根勝過空想。"

        case ("火", .spring):
            return "春令木生火——火種易燃，創意與熱度來得自然。記得留熄燈鍵，別把整季都燒成表演。"
        case ("火", .summer):
            return "夏令火旺——光芒與可見度最高，也最易過熱。完成比開場更重要；熱度要有收官。"
        case ("火", .autumn):
            return "秋令金旺、火氣收——熱情仍在，外界要求更利落。把表達煉成精準，而不是更大聲。"
        case ("火", .winter):
            return "冬令水旺剋火——熱度易被澆熄或悶住。先護住火種：睡眠、陪伴、小而穩的輸出。"
        case ("火", .earth):
            return "土月火氣入土——熱能轉為承托與穩定。適合把想法落地成流程，忌空燒不結果。"

        case ("土", .spring):
            return "春令木旺剋土——想穩卻常被催著長。守住核心責任，不必回應每一個伸展邀請。"
        case ("土", .summer):
            return "夏令火生土——熱能充足，承托力強。把溫度轉成可靠輸出，並防「什麼都攬」。"
        case ("土", .autumn):
            return "秋令土生金——由厚重走向清晰。適合整理、定標準、交付成果；忌拖成無限倉庫。"
        case ("土", .winter):
            return "冬令水旺土濕——思慮與負擔易沉。用規律與步行把念頭落地，先排水再承重。"
        case ("土", .earth):
            return "土月當令——穩、厚、可信是天賦。界線清楚才不會被壓垮；你可以可靠，不必無限。"

        case ("金", .spring):
            return "春令木旺、金氣受挫——原則遇到成長慾望。保留標準，也留給自己與他人轉圜的空間。"
        case ("金", .summer):
            return "夏令火旺剋金——高溫下鋒芒易躁。把判斷放慢半拍，品質優先於勝負心。"
        case ("金", .autumn):
            return "秋令金旺——清晰、決斷、質感是你的季節。鋒利之外留一點溫柔，關係才不至於過冷。"
        case ("金", .winter):
            return "冬令水泄金氣——想法多、回收慢。選一條主航道深挖，忌完美主義拖到無交付。"
        case ("金", .earth):
            return "土月生金——有土壤可煉。適合打磨專業與流程；完成 80 分，勝過永遠的 99 分草稿。"

        case ("水", .spring):
            return "春令木泄水——靈感外流成成長。有主航道才不散；把感知變成一小步可驗證的行動。"
        case ("水", .summer):
            return "夏令火旺水沸——情緒與想法易翻騰。先降溫再決策；深度比戲劇性更養你。"
        case ("水", .autumn):
            return "秋令金生水——源頭清、思路利。適合研究與策略；記得把洞察寫成可交付的輪廓。"
        case ("水", .winter):
            return "冬令水旺——感知深、流動強，也易積水。需要出口：寫、聊、走，而不是一直悶。"
        case ("水", .earth):
            return "土月剋水——流動感被擋。先挖一條小溝渠：固定作息與清楚對話，水才能走。"

        default:
            return "月令是你出生季節的氣象提綱——用它調節奏，而不是給自己判刑。"
        }
    }
}

// MARK: - 年支通根 / 時干輔佐

private enum RootPack {
    private static let produces: [String: String] = [
        "木": "火", "火": "土", "土": "金", "金": "水", "水": "木",
    ]
    private static let controls: [String: String] = [
        "木": "土", "土": "水", "水": "火", "火": "金", "金": "木",
    ]

    static func yearNote(dayElement: String, yearBranch: String) -> String {
        guard let idx = GanZhi.branchesZh.firstIndex(of: yearBranch) else {
            return "年柱看根基與出身節奏——它是故事的開場，不是終局。"
        }
        let yearEl = GanZhi.branchElementsZh[idx]
        if yearEl == dayElement {
            return "年支與日主同氣——早年環境與你的本質較合拍，根基感強。善用，而不依賴。"
        }
        if produces[yearEl] == dayElement {
            return "年支生身——出身節奏較能滋養你。把外在支持轉成內在穩定，才是長遠。"
        }
        if produces[dayElement] == yearEl {
            return "日主泄氣於年支——你常很早就在付出或表現。記得留給自己回收的時間。"
        }
        if controls[yearEl] == dayElement {
            return "年支剋身——早年規範或壓力感可能較明顯。界線與自我主張，值得慢慢練習。"
        }
        if controls[dayElement] == yearEl {
            return "日主剋年支——你傾向主動塑造環境。力量要用在建設，而不是硬碰。"
        }
        return "年柱是本命根基的線索——認識它，好安排力氣，而不是追責過去。"
    }

    static func hourNote(dayMasterStem: String, hourStem: String) -> String {
        let god = TenGods.name(dayMasterStem: dayMasterStem, otherStem: hourStem)
        switch TenGods.group(of: god) {
        case "比劫":
            return "時干見比劫——後半場重視並肩與自主；合作要分清角色，忌硬扛到耗盡。"
        case "食傷":
            return "時干見食傷——發揮在表達、創造與輸出；把靈感收成作品，比單純宣洩更久。"
        case "財才":
            return "時干見財——資源與成果感在後程較顯；用紀律管理欲望，收穫才穩。"
        case "官殺":
            return "時干見官殺——責任、名分或規範會找上門；以結構回應壓力，而不是硬頂。"
        case "印綬":
            return "時干見印——學習、貴人與內在支撐可成歸宿感；吸收之後要轉成自己的判斷。"
        default:
            return "時柱看歸宿與發揮——它提醒你：後半場仍可改寫節奏。"
        }
    }
}

// MARK: - 月干十神

private enum TenGodPack {
    static func note(_ god: String) -> String {
        switch god {
        case "比肩":
            return "月干比肩——同氣並肩。你周圍常有能一起做事的人；分清合作與較勁，關係才輕鬆。"
        case "劫財":
            return "月干劫財——助力與競爭並存。資源要說清楚歸屬；慷慨之外，也守住自己的份。"
        case "食神":
            return "月干食神——才情與從容。適合把想法變成可品味的成果；節奏穩，輸出才耐久。"
        case "傷官":
            return "月干傷官——見解鋒利、不服成規。表達有力，但批評前先問：這是建設還是宣洩？"
        case "偏財":
            return "月干偏財——機會感強、路子活。抓機會的同時立規則，避免散財散神。"
        case "正財":
            return "月干正財——踏實與可預期。適合穩健累積；把「夠用」寫進程式，比焦慮更有效。"
        case "七殺":
            return "月干七殺——壓力與鋒芒同到。用結構消化張力；被逼時，選回應而不是反彈。"
        case "正官":
            return "月干正官——規範、名分與責任感。秩序是你的盟友；別把規則變成自我苛責。"
        case "偏印":
            return "月干偏印——思路偏門、靈感跳躍。適合研究與獨特路徑；落地時找一個可驗證的錨。"
        case "正印":
            return "月干正印——滋養、學習與被支持。吸收很多時，記得把知識變成自己的判斷。"
        default:
            return "月干相對日主的十神，是你出生當月氣象裡「對我」的關係——用來認識互動模式。"
        }
    }
}

// MARK: - Content pack (NS-83) — professional wellness tone

private struct ContentPack {
    let elementTitle: String
    let character: String
    let health: String
    let healthWatch: String
    let career: String
    let careerWatch: String
    let love: String
    let loveWatch: String
    let family: String
    let familyWatch: String
    let lifeWatchouts: [String]

    static func forElement(_ element: String) -> ContentPack {
        switch element {
        case "木": return wood
        case "火": return fire
        case "土": return earth
        case "金": return metal
        case "水": return water
        default: return wood
        }
    }

    static func stemFlavor(stem: String) -> String {
        switch stem {
        case "甲":
            return "甲木如喬木——性直、向上、敢開路。責任感強是美德，也要避免把整座山都扛上肩。"
        case "乙":
            return "乙木如藤蘿——柔韌能繞過硬牆。擅長適應與涵養，留意別把自己彎到失了主幹。"
        case "丙":
            return "丙火如烈日——明亮、可見、能暖人。你帶來熱度與場面，也需要留給自己真正熄燈的夜。"
        case "丁":
            return "丁火如燈燭——細而專注、照得深。光芒在細節裡；忌被催成急躁的焰，失去本來的準。"
        case "戊":
            return "戊土如堤岸——厚重能承托局面。可靠是天賦；也要避免把自己變成別人的無限倉庫。"
        case "己":
            return "己土如田園——細緻能養人養事。你會潤澤環境，記得別只顧灌溉別人而掏空自己。"
        case "庚":
            return "庚金如刀劍——剛斷、求乾淨、講原則。鋒芒之外留一點轉圜，關係與決策才有溫度。"
        case "辛":
            return "辛金如珠玉——重質感與界線。精緻是優勢；忌用完美苛責自己，把生活過成考場。"
        case "壬":
            return "壬水如江河——浩蕩、多路、想法流動。需要一條主航道，才華才不會散成無法收成的潮。"
        case "癸":
            return "癸水如雨露——內斂、感知深、節奏靜。深度是禮物；別把情緒全部悶在看不見的深處。"
        default:
            return "日干是「我」的起點——用它認識氣質與節奏，而不是替自己設限。"
        }
    }

    private static let wood = ContentPack(
        elementTitle: "日主屬木",
        character: """
        木主生發。你天生朝成長、空間與方向走——想伸展，也想有根。\
        子平以日干為我：最適合的狀態是有目標而不緊繃，能長也能停，把力氣用在主幹上。
        """,
        health: "身體節奏宜張弛有度：睡夠、舒展筋骨、讓眼睛離開螢幕。木氣的人常「心比身體快」——先養肝膽般的疏泄，再談衝刺。",
        healthWatch: "硬撐與睡眠債會反噬——先休息，再推進。",
        career: "工作上你適合開創、策劃、育人、設計或需要遠見的事。過程的品質往往比短暫的面子更養你。",
        careerWatch: "別同時開太多戰場；選一條主線深耕，成果才看得見。",
        love: "感情裡你需要被理解的空間，也願意陪對方長大。窒息的控制會讓你退縮；清楚的對話能讓藤與樹一起長。",
        loveWatch: "有話早說，別用沉默當懲罰。",
        family: "你重視根與照顧，常不自覺吸收家裡的情緒。界線清楚，關係才更暖——你可以關心，不必承包所有人的情緒天氣。",
        familyWatch: "關心是選擇，不是無限義務。",
        lifeWatchouts: [
            "過度承諾，導致自己沒有呼吸空間",
            "把委屈悶著，直到突然斷裂",
            "用忙碌逃避真正想面對的選擇",
        ]
    )

    private static let fire = ContentPack(
        elementTitle: "日主屬火",
        character: """
        火主禮與光明。你帶來熱度、表達與可見度——容易點燃氣氛，也容易把自己燒乾。\
        最適合的狀態是：熱情有出口，節奏有熄燈鍵，亮點之後仍有收官。
        """,
        health: "注意過熱與透支：規律睡眠、少熬夜硬撐、運動適中。情緒起伏大時，先降溫再決策——火要用，不要空燒。",
        healthWatch: "別用咖啡與加班代替真正的休息。",
        career: "你適合需要表達、推廣、帶動團隊或公開場合的角色。開始容易，完成才算數——把收官寫進程式。",
        careerWatch: "熱度是燃料；紀律才是引擎。",
        love: "感情裡你直接、熱烈，也需要被真誠回應。玩火式的曖昧會耗你；穩定的互暖比戲劇更長久。",
        loveWatch: "衝動表態或衝動分手前，先隔一晚。",
        family: "你常是家裡的氣氛引擎，也容易被期待「永遠有精神」。你有權說累——照顧火種，才能繼續照亮。",
        familyWatch: "先護自己的熱度，再回應家人的需要。",
        lifeWatchouts: [
            "說得比做得快，承諾堆疊難收",
            "用熱鬧掩蓋不安",
            "忽略身體警訊仍硬衝",
        ]
    )

    private static let earth = ContentPack(
        elementTitle: "日主屬土",
        character: """
        土主信與承載。你穩、能托住局面，讓人安心——像土地一樣可靠。\
        最適合的狀態是：有責任，但不變成別人的無限倉庫；有厚度，也留自己的田畝。
        """,
        health: "注意消化、作息規律與「想太多」。土氣的人容易把壓力吃進去或悶在中焦——散步、規律飲食、把憂思落地，都很有用。",
        healthWatch: "憂思過多時，用走路把念頭放下來。",
        career: "你適合需要可靠、協調、營運、長線累積的工作。你不一定要最亮，但可以最穩——穩是一種競爭力。",
        careerWatch: "別把所有雜事都攬下；學會委派與說不。",
        love: "感情裡你重視信任與陪伴。你給安全感，也需要被明確珍惜，而不是被當成理所當然的背景板。",
        loveWatch: "有需要請直接說，別只默默付出。",
        family: "你常是家裡的承重牆。界線清楚，家才不會壓垮你——幫忙可以，承包所有難題不必。",
        familyWatch: "可靠不是沒有邊界。",
        lifeWatchouts: [
            "過度負責，失去自己的時間",
            "害怕改變而拖著不必要的局面",
            "把不安吞進身體裡",
        ]
    )

    private static let metal = ContentPack(
        elementTitle: "日主屬金",
        character: """
        金主義與裁斷。你講原則、求乾淨、重視質感與界線——鋒利而清楚。\
        最適合的狀態是：有標準，但對自己與親近的人留一點溫柔；剛能斷，也能收。
        """,
        health: "注意呼吸、皮膚與緊繃感。金氣的人常「繃著」——伸展、深呼吸、規律作息，能幫你把刀收回鞘裡。",
        healthWatch: "完美主義帶來的肩頸緊繃，值得正視。",
        career: "你適合需要判斷、結構、品質把關或專業深度的工作。標準高是優勢；完成 80 分的交付，往往勝過永遠 99 分的草稿。",
        careerWatch: "別讓完美卡住協作與節奏。",
        love: "感情裡你重視尊重與清晰。曖昧與混亂會消耗你；直接而有禮的溝通，比冷鋒更有效。",
        loveWatch: "別用批評代替關心。",
        family: "你要秩序與公平。家規可以有，溫柔也要有——家不是考場，親密不是評分。",
        familyWatch: "對家人放下「必須正確」的執著。",
        lifeWatchouts: [
            "用高標準苛責自己與親近的人",
            "把脆弱藏太深，顯得難以靠近",
            "為了面子硬撐不求助",
        ]
    )

    private static let water = ContentPack(
        elementTitle: "日主屬水",
        character: """
        水主智與流動。你敏感、想法多、能適應也能滲透——像水一樣。\
        最適合的狀態是：有主航道，情緒有出口，深度有邊界，而不是四處漫溢或沉底。
        """,
        health: "注意睡眠品質與情緒積水。水氣的人需要「流出去」：寫、聊、走，而不是一直悶。熬夜與胡思亂想會互相加劇——先睡。",
        healthWatch: "先恢復睡眠，再處理複雜情緒。",
        career: "你適合研究、策略、諮詢、創意或需要洞察的工作。靈感旺，落地要有節奏；選一條主航道，避免漂到無收成。",
        careerWatch: "興趣可以廣，交付要有錨。",
        love: "感情裡你深、準、怕被看穿又渴望被懂。安全的親密比戲劇性更養你；猜測前，先問一句。",
        loveWatch: "別把猜測當事實。",
        family: "你常感知家裡暗流。你可以陪伴，不必潛進每一場情緒漩渦——保護邊界，也是愛家的一種方式。",
        familyWatch: "感受很準，不代表要全部承接。",
        lifeWatchouts: [
            "想太多而遲遲不行動",
            "吸收別人的情緒當作自己的",
            "用逃避代替一次清楚的對話",
        ]
    )
}
