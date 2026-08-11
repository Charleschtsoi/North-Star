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
        let pack = CopyPack.forGroup(t.group)
        let variant = pickVariant(pack.variants, transit: t, natal: natal)
        let scores = scores(for: t, date: date, natal: natal)
        let who = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = who.isEmpty ? "你" : who

        let body = variant.body
            .replacingOccurrences(of: "{日主}", with: natal.dayMasterLabelZh)
            .replacingOccurrences(of: "{流日}", with: t.dayPillar.label)
            .replacingOccurrences(of: "{十神}", with: t.tenGod)

        return DailyGuidance(
            headline: variant.headline,
            body: body,
            focus: variant.focus,
            doList: [variant.doItem],
            dontList: [variant.dontItem],
            categories: [
                .init(id: "career", title: "事業", score: scores[0], line: variant.career),
                .init(id: "love", title: "感情", score: scores[1], line: variant.love),
                .init(id: "energy", title: "體力", score: scores[2], line: variant.energy),
                .init(id: "mood", title: "心情", score: scores[3], line: variant.mood),
            ],
            invitation: "\(name)，{日主} · 流日{流日}。"
                .replacingOccurrences(of: "{日主}", with: natal.dayMasterLabelZh)
                .replacingOccurrences(of: "{流日}", with: t.dayPillar.label),
            dayMasterLabelZh: natal.dayMasterLabelZh,
            dayPillarLabel: t.dayPillar.label,
            tenGodZh: t.tenGod
        )
    }

    /// Ordered push candidates for a natal × day (primary first). Caller skips recent duplicates.
    struct PushCandidate: Equatable {
        let body: String
        let lineKey: String
    }

    static func notificationCandidates(natal: NatalBaZi, on date: Date) -> [PushCandidate] {
        let t = transit(natal: natal, on: date)
        let pack = CopyPack.forGroup(t.group)
        let salt = (GanZhi.stemsZh.firstIndex(of: natal.dayMasterStem) ?? 0)
            + t.dayPillar.sexagenaryIndex * 3
        let orderedLines = rotated(pack.pushLines, salt: salt)
        let tenGodLines = pack.pushLines(for: t.tenGod)
        var seen = Set<String>()
        var pool: [String] = []
        for line in orderedLines + tenGodLines {
            if seen.insert(line).inserted {
                pool.append(line)
            }
        }

        return pool.map { line in
            PushCandidate(
                body: renderPush(
                    dayMaster: natal.dayMasterLabelZh,
                    dayPillar: t.dayPillar.label,
                    tenGod: t.tenGod,
                    line: line
                ),
                lineKey: line
            )
        }
    }

    private static func renderPush(
        dayMaster: String,
        dayPillar: String,
        tenGod: String,
        line: String
    ) -> String {
        "\(dayMaster) · 流日\(dayPillar)遇\(tenGod) · \(line)"
    }

    private static func pickVariant(
        _ variants: [CopyPack.Variant],
        transit: Transit,
        natal: NatalBaZi
    ) -> CopyPack.Variant {
        let salt = (GanZhi.stemsZh.firstIndex(of: natal.dayMasterStem) ?? 0)
            + transit.dayPillar.sexagenaryIndex
        return variants[abs(salt) % variants.count]
    }

    private static func rotated(_ items: [String], salt: Int) -> [String] {
        guard !items.isEmpty else { return [] }
        let start = abs(salt) % items.count
        if start == 0 { return items }
        return Array(items[start...]) + Array(items[..<start])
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

    // MARK: - Copy packs (enriched; enough lines for 30-day anti-repeat per group)

    private struct CopyPack {
        struct Variant {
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

        let variants: [Variant]
        let pushLines: [String]
        private let tenGodPush: [String: [String]]

        func pushLines(for tenGod: String) -> [String] {
            tenGodPush[tenGod] ?? []
        }

        static func forGroup(_ group: String) -> CopyPack {
            switch group {
            case "比劫": return biJie
            case "食傷": return shiShang
            case "財才": return caiCai
            case "官殺": return guanSha
            default: return yinShou
            }
        }

        private static let biJie = CopyPack(
            variants: [
                .init(
                    headline: "今天把力氣留給自己的節奏",
                    body: "你是{日主}，流日{流日}遇{十神}——同氣相求。適合並肩做事，不適合跟人較勁證明自己。",
                    focus: "自持",
                    doItem: "只推進一件你真正在乎的事",
                    dontItem: "用比較換取安全感",
                    career: "協作可以，搶功先放。",
                    love: "平等對話，比贏過對方重要。",
                    energy: "運動適中，別硬撐超過界限。",
                    mood: "同伴感強——記得留下獨處的縫。"
                ),
                .init(
                    headline: "同行可以，較勁請先放下",
                    body: "你是{日主}，流日{流日}是{十神}。身邊容易出現鏡子——借力就好，不必證明誰更強。",
                    focus: "並肩",
                    doItem: "邀請一個人一起完成一件小事",
                    dontItem: "把朋友變成對手",
                    career: "共享資訊比封鎖資訊划算。",
                    love: "你不是在比賽誰更懂對方。",
                    energy: "結伴走走，比獨自硬練舒服。",
                    mood: "被理解的感覺來了——也給別人留白。"
                ),
                .init(
                    headline: "守住邊界，也守住溫度",
                    body: "你是{日主}，流日{流日}逢{十神}。同輩能量偏強——清楚說出你的節奏，比默默硬扛溫柔。",
                    focus: "界線",
                    doItem: "用一句話說清今天能給什麼",
                    dontItem: "為了合群答應過度的事",
                    career: "分工寫清楚，衝突會少一半。",
                    love: "親近不是吞掉自己。",
                    energy: "留一段只屬於自己的喘息。",
                    mood: "被需要很好，被掏空不必。"
                ),
                .init(
                    headline: "先對齊步調，再一起走遠",
                    body: "你是{日主}，流日{流日}見{十神}。適合談共識、組小隊——先確認方向，再加速。",
                    focus: "共識",
                    doItem: "把共同目標寫成一句話",
                    dontItem: "假設別人心裡跟你一樣",
                    career: "會議前先對齊一件產出。",
                    love: "一起做一件小事，勝過空談未來。",
                    energy: "節奏可以同步，睡眠仍要個人化。",
                    mood: "歸屬感很好——別用它掩蓋疲倦。"
                ),
                .init(
                    headline: "你的節奏，不必對外公開競價",
                    body: "你是{日主}，流日{流日}遇{十神}。外界容易拿你跟別人比——今天只跟昨天的自己比。",
                    focus: "內參",
                    doItem: "完成一件只為自己的進度",
                    dontItem: "刷別人的成就當燃料",
                    career: "默默交付，比喊口號有力。",
                    love: "少比較前任或別人的關係。",
                    energy: "訓練量減一檔，完成度加一檔。",
                    mood: "安靜前進，也算一種鋒利。"
                ),
                .init(
                    headline: "借力可以，失位不行",
                    body: "你是{日主}，流日{流日}是{十神}。幫手出現時先確認角色——誰負責什麼，講清楚再動手。",
                    focus: "定位",
                    doItem: "確認你今天最該守的角色",
                    dontItem: "為了幫忙丟掉自己的主線",
                    career: "支援隊友，但保留決策權。",
                    love: "照顧對方，也記得被照顧。",
                    energy: "出力適中，恢復要排進行程。",
                    mood: "被依賴很暖，被消耗要喊停。"
                ),
            ],
            pushLines: [
                "把力氣留給自己的節奏",
                "同行可以，較勁先放下",
                "守住邊界，也守住溫度",
                "先對齊步調再一起走",
                "今天只跟昨天的自己比",
                "借力可以，失位不行",
                "並肩做事，不必證明誰強",
                "留一段只屬於自己的縫",
                "共享資訊，勝過封鎖",
                "完成一件只為自己的進度",
            ],
            tenGodPush: [
                "比肩": ["同輩來了——協作優於競賽", "鏡像日：看清彼此，不必複製"],
                "劫財": ["資源容易流動——先守主線", "出手幫忙前，先問自己還剩多少"],
            ]
        )

        private static let shiShang = CopyPack(
            variants: [
                .init(
                    headline: "表達可以鋒利，但先對準",
                    body: "你是{日主}，流日{流日}是{十神}日。想法會變多、出口會變快——先寫清楚，再決定要不要說出去。",
                    focus: "表達",
                    doItem: "把一個靈感收成可交付的一小段",
                    dontItem: "用諷刺當防衛",
                    career: "產出優於開會表演。",
                    love: "真誠比機鋒動人。",
                    energy: "腦力旺，身體記得補水。",
                    mood: "靈感來了就記下，不必立刻評分。"
                ),
                .init(
                    headline: "先寫下來，再決定要不要公開",
                    body: "你是{日主}，流日{流日}遇{十神}。創作欲偏強——草稿可以奔放，發送鍵請慢半拍。",
                    focus: "草稿",
                    doItem: "留下一段不必完美的草稿",
                    dontItem: "為了被看見而過度表演",
                    career: "作品說話，比解釋作品有力。",
                    love: "把感覺說清楚，比說得漂亮重要。",
                    energy: "螢幕時間設上限。",
                    mood: "靈感很多——挑一個就好。"
                ),
                .init(
                    headline: "把鋒芒收成可用的工具",
                    body: "你是{日主}，流日{流日}逢{十神}。觀察力很亮——用它解決問題，別用來刺傷關係。",
                    focus: "工具",
                    doItem: "用一句精確的話推進一件事",
                    dontItem: "把洞察變成嘲諷",
                    career: "指出問題時附上可行下一步。",
                    love: "誠實，但留溫柔的尾音。",
                    energy: "腦力輸出後，做點用手的事。",
                    mood: "敏銳是禮物，刻薄是稅。"
                ),
                .init(
                    headline: "今天適合產出，不適合空轉",
                    body: "你是{日主}，流日{流日}見{十神}。想法夠了——選一個最小成品交出去。",
                    focus: "交付",
                    doItem: "完成一個可分享的小成果",
                    dontItem: "開太多新檔案卻不收尾",
                    career: "收斂範圍，交一個版本。",
                    love: "一個具體邀約，勝過一串情緒。",
                    energy: "站起來活動十分鐘再開機。",
                    mood: "完成感會比靈感更穩。"
                ),
                .init(
                    headline: "聲音可以大，意圖要清楚",
                    body: "你是{日主}，流日{流日}是{十神}。適合發聲與展示——先問自己：我想讓誰明白什麼。",
                    focus: "意圖",
                    doItem: "把今天要傳達的一句話寫出來",
                    dontItem: "用音量掩蓋沒想清楚的點",
                    career: "簡報先講結論。",
                    love: "少繞彎，直接說需要。",
                    energy: "說話多，喝水也要多。",
                    mood: "被聽見很爽——也聽聽回音。"
                ),
                .init(
                    headline: "創意來了，先落地再擴散",
                    body: "你是{日主}，流日{流日}遇{十神}。火花很多——先做最小實驗，再決定要不要放大。",
                    focus: "實驗",
                    doItem: "做一個三十分鐘內能驗證的小試",
                    dontItem: "同時追五個新點子",
                    career: "原型優於長會議。",
                    love: "一個新的共同體驗，勝過空談改變。",
                    energy: "興奮時別忘了吃飯。",
                    mood: "新鮮感很好，穩定感更難得。"
                ),
            ],
            pushLines: [
                "表達可以鋒利，但先對準",
                "先寫下來，再決定要不要公開",
                "把鋒芒收成可用的工具",
                "今天適合產出，不適合空轉",
                "聲音可以大，意圖要清楚",
                "創意來了，先落地再擴散",
                "靈感記下，不必立刻評分",
                "交一個最小成品就好",
                "誠實，但留溫柔的尾音",
                "挑一個點子，做到可交付",
            ],
            tenGodPush: [
                "食神": ["胃口與靈感同旺——先養身體", "享受過程，也記得收一個成果"],
                "傷官": ["鋒利日：對準問題，別對準人", "說清楚比說得漂亮更有用"],
            ]
        )

        private static let caiCai = CopyPack(
            variants: [
                .init(
                    headline: "把慾望收成一個清楚的下一步",
                    body: "你是{日主}，流日{流日}見{十神}。機會與慾望並到——今天選一個可移動的目標，比同時抓三個有用。",
                    focus: "抉擇",
                    doItem: "完成一件能看見結果的小交付",
                    dontItem: "同時開三條情緒戰場",
                    career: "談條件前先列底線。",
                    love: "具體安排勝過空泛承諾。",
                    energy: "節奏可以快，睡眠別欠。",
                    mood: "欲望很亮——慢半拍更準。"
                ),
                .init(
                    headline: "機會來了，先量尺寸再伸手",
                    body: "你是{日主}，流日{流日}遇{十神}。吸引與資源感偏強——先問代價與時間，再答應。",
                    focus: "度量",
                    doItem: "為一個機會列出成本與回報",
                    dontItem: "因為害怕錯過而全接",
                    career: "報價前先算自己的底線。",
                    love: "付出要對等，不是表演大方。",
                    energy: "購物或決策後，散步消化。",
                    mood: "想要很多——選一個就夠。"
                ),
                .init(
                    headline: "錢與物之外，也清點心力帳",
                    body: "你是{日主}，流日{流日}是{十神}。物質課題浮上來——也看看你把心力花在哪裡。",
                    focus: "清點",
                    doItem: "整理一筆開支或一個願望清單",
                    dontItem: "用消費填補情緒缺口",
                    career: "價值主張講清楚再談。",
                    love: "共同預算或共同計畫，比禮物更能連線。",
                    energy: "身體也是資產——別透支。",
                    mood: "擁有感很好，安全感來自秩序。"
                ),
                .init(
                    headline: "今天適合收成，不適合撒網",
                    body: "你是{日主}，流日{流日}逢{十神}。把已有的機會推進一步，比再開發一條線划算。",
                    focus: "收成",
                    doItem: "推進一個已經開始的目標",
                    dontItem: "開新戰場卻不收舊帳",
                    career: "跟進比開拓更值錢。",
                    love: "兌現一個舊承諾。",
                    energy: "效率來自專注，不是多工。",
                    mood: "完成舊事，比幻想新事踏實。"
                ),
                .init(
                    headline: "慾望很亮，決策要慢半拍",
                    body: "你是{日主}，流日{流日}見{十神}。衝動購買或衝動答應的風險偏高——給自己一小時冷卻。",
                    focus: "冷卻",
                    doItem: "把想立刻做的事延後一小時再決定",
                    dontItem: "用速度證明決心",
                    career: "重要郵件先存草稿。",
                    love: "熱烈可以，邊界要在。",
                    energy: "甜食與咖啡適量。",
                    mood: "興奮不是危險——失控才是。"
                ),
                .init(
                    headline: "把「想要」翻成可執行的一步",
                    body: "你是{日主}，流日{流日}遇{十神}。目標感很強——寫成今天能動的一小步，慾望才不會空轉。",
                    focus: "落地",
                    doItem: "把一個願望拆成今天的具體動作",
                    dontItem: "只想像結果不安排過程",
                    career: "里程碑寫小一點更好交付。",
                    love: "約一個時間，勝過一直聊感覺。",
                    energy: "行動前後都要補水休息。",
                    mood: "有方向就安心很多。"
                ),
            ],
            pushLines: [
                "把慾望收成一個清楚的下一步",
                "機會來了，先量尺寸再伸手",
                "清點心力帳，不只是錢物",
                "今天適合收成，不適合撒網",
                "慾望很亮，決策慢半拍",
                "把想要翻成今天能做的一步",
                "跟進舊機會，勝過再開新線",
                "談條件前先列底線",
                "具體安排勝過空泛承諾",
                "選一個目標，推到能看見結果",
            ],
            tenGodPush: [
                "正財": ["穩財日：守紀律比追風口重要", "把帳目與節奏整理清楚"],
                "偏財": ["活水日：機會多——篩選比追逐重要", "橫財心動時，先算風險"],
            ]
        )

        private static let guanSha = CopyPack(
            variants: [
                .init(
                    headline: "壓力來了，先對齊規則再動作",
                    body: "你是{日主}，流日{流日}是{十神}。外界要求感偏強——把「必須」拆成可執行的一步，而不是跟整座山對抗。",
                    focus: "界線",
                    doItem: "寫下今天唯一要守住的界線",
                    dontItem: "用解釋換取認同",
                    career: "少開會，多收斂產出。",
                    love: "少辯贏，多聽完。",
                    energy: "肩頸需要放鬆，不是再一杯咖啡。",
                    mood: "緊張可以來，不必立刻下判決。"
                ),
                .init(
                    headline: "把「必須」拆成今天能走的一步",
                    body: "你是{日主}，流日{流日}遇{十神}。責任感上身——縮小戰場，完成一個可驗收的段落。",
                    focus: "拆解",
                    doItem: "把最大壓力拆成三個小步驟",
                    dontItem: "一次想解決全部結構問題",
                    career: "優先序寫在紙上再開工。",
                    love: "說出你需要的支持，別硬撐。",
                    energy: "深呼吸比加速更有效。",
                    mood: "壓力是訊號，不是判決書。"
                ),
                .init(
                    headline: "對外交代前，先對內站穩",
                    body: "你是{日主}，流日{流日}逢{十神}。評價與規範感偏強——先確認自己的標準，再回應外界。",
                    focus: "站穩",
                    doItem: "寫下你自己的合格線",
                    dontItem: "為了及格感過度表演",
                    career: "用事實回覆，少用情緒辯護。",
                    love: "尊重規則，也尊重彼此的節奏。",
                    energy: "肩膀放下，下顎放鬆。",
                    mood: "被看見很好——被定義則不必。"
                ),
                .init(
                    headline: "紀律是保護，不是懲罰",
                    body: "你是{日主}，流日{流日}見{十神}。適合建立秩序——選一條對你有用的規矩，執行一天。",
                    focus: "秩序",
                    doItem: "執行一條對自己有用的小紀律",
                    dontItem: "用嚴苛對待自己來換安全感",
                    career: "流程簡化，執行才持久。",
                    love: "約定要可執行，才算溫柔。",
                    energy: "規律睡眠比臨時補眠有效。",
                    mood: "結構會讓心安靜下來。"
                ),
                .init(
                    headline: "少辯贏，多把事情做完",
                    body: "你是{日主}，流日{流日}是{十神}。爭執與證明欲可能升高——用交付結束討論。",
                    focus: "交付",
                    doItem: "用一個結果結束一場爭論",
                    dontItem: "為了面子延長戰線",
                    career: "郵件回事實與下一步即可。",
                    love: "先停火，再談感受。",
                    energy: "爭論很耗電——之後要補眠。",
                    mood: "贏了場次，別輸了關係。"
                ),
                .init(
                    headline: "外界很吵時，先縮回可控範圍",
                    body: "你是{日主}，流日{流日}遇{十神}。控制感與被控制感交織——回到你真正能影響的三件事。",
                    focus: "可控",
                    doItem: "列出今天你真正能影響的三件事",
                    dontItem: "試圖掌控別人的反應",
                    career: "範圍寫死，產出才準。",
                    love: "管好自己的語氣，勝過管對方。",
                    energy: "走路放電，比繼續刷訊息好。",
                    mood: "縮小世界，壓力會跟著縮小。"
                ),
            ],
            pushLines: [
                "壓力來了，先對齊規則再動作",
                "把必須拆成今天能走的一步",
                "對外交代前，先對內站穩",
                "紀律是保護，不是懲罰",
                "少辯贏，多把事情做完",
                "縮回你真正能影響的範圍",
                "緊張可以來，不必立刻下判決",
                "寫下今天唯一要守住的界線",
                "用事實回覆，少用情緒辯護",
                "肩頸放鬆，比再一杯咖啡重要",
            ],
            tenGodPush: [
                "正官": ["規範日：守秩序，也別失去彈性", "名分與責任並到——一次只扛一件"],
                "七殺": ["壓力鋒利——縮小戰場再出擊", "行動前先確認規則與後援"],
            ]
        )

        private static let yinShou = CopyPack(
            variants: [
                .init(
                    headline: "今天適合向內走，不適合遠走",
                    body: "你是{日主}，流日{流日}逢{十神}。吸收與整合的日子——把輸入變成一點自己的理解，比追更多資訊重要。",
                    focus: "修整",
                    doItem: "整理一個清單或一段筆記",
                    dontItem: "用忙碌逃避疲倦",
                    career: "複盤比開新戰場划算。",
                    love: "一起安靜，也是親密。",
                    energy: "早一點關螢幕。",
                    mood: "安靜不是空，是恢復。"
                ),
                .init(
                    headline: "輸入夠了，今天做一點整合",
                    body: "你是{日主}，流日{流日}是{十神}。學習欲偏強——停下來消化，比再加一本書有用。",
                    focus: "消化",
                    doItem: "把昨天學到的寫成三句話",
                    dontItem: "用更多資訊麻醉不安",
                    career: "知識要變成流程才值錢。",
                    love: "傾聽比給建議更被需要。",
                    energy: "午睡或早睡都算生產。",
                    mood: "飽食感來了——給大腦留白。"
                ),
                .init(
                    headline: "被照顧與自我照顧，選後者優先",
                    body: "你是{日主}，流日{流日}遇{十神}。依靠與被依靠的主題浮上——先把自己安頓好。",
                    focus: "安頓",
                    doItem: "完成一件照顧身體的小事",
                    dontItem: "把求助變成習慣性卸責",
                    career: "找資源可以，決策仍要自己站。",
                    love: "接受關心，也說出你的節奏。",
                    energy: "溫熱飲食，少空胃硬撐。",
                    mood: "被抱住很好——先抱住自己。"
                ),
                .init(
                    headline: "留白也是今天的進度",
                    body: "你是{日主}，流日{流日}見{十神}。適合減少輸出——空白不是懶，是系統冷卻。",
                    focus: "留白",
                    doItem: "安排一段無計畫的空白",
                    dontItem: "用行程填滿所有縫隙",
                    career: "合併會議，刪掉表演性行程。",
                    love: "靜靜待在一起也算陪伴。",
                    energy: "螢幕離遠一點。",
                    mood: "什麼都不生產，也仍然值得。"
                ),
                .init(
                    headline: "向內問一句：我真正需要什麼",
                    body: "你是{日主}，流日{流日}逢{十神}。直覺與記憶變清楚——寫下答案，別急著對外解釋。",
                    focus: "詢問",
                    doItem: "寫下此刻真正的需要（一句話）",
                    dontItem: "用別人的期待覆蓋自己的感覺",
                    career: "方向感比速度重要。",
                    love: "先懂自己，再靠近別人。",
                    energy: "慢動作完成日常，也是修行。",
                    mood: "答案可能很簡單——允許它簡單。"
                ),
                .init(
                    headline: "把吸收變成自己的語言",
                    body: "你是{日主}，流日{流日}是{十神}。適合複盤與轉譯——用你的話重說一次學到的東西。",
                    focus: "轉譯",
                    doItem: "用自己的話重述一個重要觀念",
                    dontItem: "只收藏卻不消化",
                    career: "筆記要能教給別人。",
                    love: "分享感受，不只分享資訊。",
                    energy: "閱讀後活動一下眼睛與肩頸。",
                    mood: "理解會帶來安靜的自信。"
                ),
            ],
            pushLines: [
                "今天適合向內走，不適合遠走",
                "輸入夠了，今天做一點整合",
                "先自我照顧，再談被照顧",
                "留白也是今天的進度",
                "向內問一句：我真正需要什麼",
                "把吸收變成自己的語言",
                "安靜不是空，是恢復",
                "整理一個清單或一段筆記",
                "複盤比開新戰場划算",
                "早一點關螢幕，也算進度",
            ],
            tenGodPush: [
                "正印": ["庇蔭日：接受支持，也保有自主", "學習之後，記得落地一點點"],
                "偏印": ["靈感偏門——記下來，別急著公開", "独处充電，拒絕無效社交"],
            ]
        )
    }
}
