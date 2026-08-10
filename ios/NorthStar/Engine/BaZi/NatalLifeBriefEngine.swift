import Foundation

/// Offline natal life brief — 日主五行 → plain-language life notes (NS-83/84).
struct NatalLifeBrief: Equatable, Sendable {
    struct Area: Equatable, Identifiable, Sendable {
        let id: String
        let title: String
        let body: String
        let watch: String
    }

    let dayMasterLabelZh: String
    let elementZh: String
    let elementTitle: String
    let stemFlavor: String
    let character: String
    let areas: [Area]
    let lifeWatchouts: [String]
    let disclaimer: String
}

enum NatalLifeBriefEngine {
    static func brief(for natal: NatalBaZi) -> NatalLifeBrief {
        let element = natal.dayMasterElementZh
        let pack = ContentPack.forElement(element)
        let flavor = ContentPack.stemFlavor(stem: natal.dayMasterStem)
        return NatalLifeBrief(
            dayMasterLabelZh: natal.dayMasterLabelZh,
            elementZh: element,
            elementTitle: pack.elementTitle,
            stemFlavor: flavor,
            character: pack.character,
            areas: [
                .init(id: "health", title: "健康", body: pack.health, watch: pack.healthWatch),
                .init(id: "career", title: "事業", body: pack.career, watch: pack.careerWatch),
                .init(id: "love", title: "感情", body: pack.love, watch: pack.loveWatch),
                .init(id: "family", title: "家庭", body: pack.family, watch: pack.familyWatch),
            ],
            lifeWatchouts: pack.lifeWatchouts,
            disclaimer: "以上是依日主五行整理的自我觀察提示，不是醫療、法律或命運判決。NorthStar 陪你校準節奏，選擇仍在你手上。"
        )
    }

    static func brief(for profile: LocalUserProfile, cachedChart: DualChartResponse? = nil) -> NatalLifeBrief? {
        guard let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: cachedChart) else {
            return nil
        }
        return brief(for: natal)
    }
}

// MARK: - Content pack (NS-83)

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
        case "甲": return "甲木偏直、向上——你做事喜歡開路，也容易把責任扛上肩。"
        case "乙": return "乙木偏柔韌——你擅長繞過硬牆，但有時會把自己彎得太辛苦。"
        case "丙": return "丙火偏明亮——你帶來熱度與可見度，也要記得留給自己熄燈的時間。"
        case "丁": return "丁火偏細火——你的光在細節與專注裡，忌被催成急躁的焰。"
        case "戊": return "戊土偏厚重——你能承托局面，也要避免把自己變成別人的倉庫。"
        case "己": return "己土偏細緻——你會養人養事，留意別只顧潤澤別人而掏空自己。"
        case "庚": return "庚金偏剛斷——你講原則、求乾淨，記得剛之外也留一點轉圜。"
        case "辛": return "辛金偏精緻——你重視質感與界線，忌用完美苛責自己。"
        case "壬": return "壬水偏浩蕩——你想法流動、路子多，需要一條主航道才不散。"
        case "癸": return "癸水偏內斂——你感知深、節奏靜，別把情緒全部悶在深處。"
        default: return "日主是你的起點，不是牢籠——用它認識自己，而不是限制自己。"
        }
    }

    private static let wood = ContentPack(
        elementTitle: "你的五行偏木",
        character: "你天生朝「成長」與「空間」走——想伸展、想有方向。最適合的狀態是：有目標，但不把自己逼成一根繃緊的弦。",
        health: "身體節奏宜張弛有度：睡夠、動一動筋骨、讓眼睛離開螢幕。木的人常「心比身體快」。",
        healthWatch: "留意硬撐與睡眠債——先休息，再推進。",
        career: "工作上你適合開創、策劃、帶人成長，或需要遠見的事。過程比結果的面子更重要。",
        careerWatch: "別同時開太多戰場；選一條主線深耕。",
        love: "感情裡你需要被理解的空間，也願意陪對方長大。窒息的控制會讓你退縮。",
        loveWatch: "有話早說，別用沉默當懲罰。",
        family: "你重視根與照顧，常不自覺吸收家裡的情緒。界線清楚，關係才更暖。",
        familyWatch: "你可以關心，不必負責所有人的情緒。",
        lifeWatchouts: [
            "過度承諾，導致自己沒有呼吸空間",
            "把委屈悶著，直到突然崩潰",
            "用忙碌逃避真正想面對的選擇",
        ]
    )

    private static let fire = ContentPack(
        elementTitle: "你的五行偏火",
        character: "你帶來熱度、表達與可見度——容易點燃氣氛，也容易把自己燒乾。最適合的狀態是：熱情有出口，節奏有熄燈鍵。",
        health: "注意心臟負擔與過熱感：規律睡眠、少熬夜硬撐、運動適中即可。情緒起伏大時，先降溫再決策。",
        healthWatch: "別用咖啡與加班代替休息。",
        career: "你適合需要表達、推廣、帶動團隊或公開場合的角色。亮點很強，也要有收尾的紀律。",
        careerWatch: "開始容易，完成才算數——把收官寫進程式。",
        love: "感情裡你直接、熱烈，也需要被真誠回應。玩火式的曖昧會耗你。",
        loveWatch: "衝動表白或衝動分手前，先隔一晚。",
        family: "你常是家裡的氣氛引擎，也容易被期待「永遠有精神」。你有權說累。",
        familyWatch: "照顧家人情緒時，先照顧自己的火種。",
        lifeWatchouts: [
            "說得比做得快，承諾堆疊",
            "用熱鬧掩蓋不安",
            "忽略身體警訊仍硬衝",
        ]
    )

    private static let earth = ContentPack(
        elementTitle: "你的五行偏土",
        character: "你穩、能承托、讓人安心——像土地一樣可靠。最適合的狀態是：有責任，但不變成別人的無限倉庫。",
        health: "注意消化、作息規律與「想太多」。土的人容易把壓力吃進去或悶在胃裡——散步與規律飲食很有用。",
        healthWatch: "憂思過多時，用走路把念頭落地。",
        career: "你適合需要可靠、協調、營運、長線累積的工作。你不一定要最亮，但要最穩。",
        careerWatch: "別把所有雜事都攬下，學會委派。",
        love: "感情裡你重視信任與陪伴。你給安全感，也需要被明確珍惜，而不是被當成理所當然。",
        loveWatch: "有需要請直接說，別只默默付出。",
        family: "你常是家裡的承重牆。界線清楚，家才不會壓垮你。",
        familyWatch: "你可以幫忙，不必解決所有家庭難題。",
        lifeWatchouts: [
            "過度負責，失去自己的時間",
            "害怕改變而拖著不必要的局面",
            "把不安吞進身體裡",
        ]
    )

    private static let metal = ContentPack(
        elementTitle: "你的五行偏金",
        character: "你講原則、求乾淨、重視質感與界線——像金屬一樣鋒利而清楚。最適合的狀態是：有標準，但對自己留一點溫柔。",
        health: "注意呼吸系統、皮膚與緊繃感。金的人常「繃著」——伸展、深呼吸、規律作息能幫你鬆開。",
        healthWatch: "完美主義帶來的肩頸緊繃，值得正視。",
        career: "你適合需要判斷、結構、品質把關或專業深度的工作。標準高是優勢，也別卡死協作。",
        careerWatch: "完成 80 分交付，往往勝過永遠 99 分的草稿。",
        love: "感情裡你重視尊重與清晰。曖昧與混亂會消耗你；直接而有禮的溝通最有效。",
        loveWatch: "別用批評代替關心。",
        family: "你要秩序與公平。家規可以有，溫柔也要有——關係不是考場。",
        familyWatch: "對家人放下「必須正確」的執著。",
        lifeWatchouts: [
            "用高標準苛責自己與親近的人",
            "把脆弱藏太深，顯得難以靠近",
            "為了面子硬撐不求助",
        ]
    )

    private static let water = ContentPack(
        elementTitle: "你的五行偏水",
        character: "你流動、敏感、想法多——像水一樣能適應、也能滲透。最適合的狀態是：有主航道，情緒有出口，而不是四處漫溢。",
        health: "注意腎氣感、睡眠品質與情緒積水。水的人需要「流出去」：寫、聊、走，而不是一直悶。",
        healthWatch: "熬夜與胡思亂想會互相加劇——先睡。",
        career: "你適合研究、策略、諮詢、創意或需要洞察的工作。靈感旺，落地要有節奏。",
        careerWatch: "選一條主航道，避免興趣漂流到無法收成。",
        love: "感情裡你深、準、怕被看穿又渴望被懂。安全的親密比戲劇性更養你。",
        loveWatch: "別把猜測當事實——問一句就好。",
        family: "你常感知家裡暗流。你可以陪伴，不必潛進每一場情緒漩渦。",
        familyWatch: "保護自己的情緒邊界，是愛家的一種方式。",
        lifeWatchouts: [
            "想太多而遲遲不行動",
            "吸收別人的情緒當作自己的",
            "用逃避代替一次清楚的對話",
        ]
    )
}
