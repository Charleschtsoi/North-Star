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
            invitation: "\(name)，今天是{日主}遇流日{流日}。"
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
        line: String,
        ziweiFragment: String = "紫微流日"
    ) -> String {
        // NS-34: morning push copy merges 八字 + 紫微 (Co-Star tone, no fear language).
        "\(dayMaster) · 流日\(dayPillar)遇\(tenGod) · \(ziweiFragment) · \(line)"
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

    // MARK: - Copy packs (human voice: short, concrete, no AI tics)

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
                    headline: "今天你的力氣，留給自己的速度",
                    body: "你是{日主}。流日{流日}遇{十神}，旁邊容易出現跟你很像的人。一起做事挺好，別急著比誰比較強。",
                    focus: "自持",
                    doItem: "只把一件你真的在乎的事往前推",
                    dontItem: "拿別人量自己，容易越比越空",
                    career: "一起做可以。搶功先放一放。",
                    love: "說清楚你想要什麼，比贏過對方重要。",
                    energy: "動一動就好，別硬撐到酸。",
                    mood: "有人懂你很好。若一直合群，安靜會先不夠。"
                ),
                .init(
                    headline: "有人跟你並肩，先別較勁",
                    body: "你是{日主}。流日{流日}是{十神}，身邊像多了幾面鏡子。借力就好，用不著證明誰比較厲害。",
                    focus: "並肩",
                    doItem: "找一個人，一起做完一件小事",
                    dontItem: "把朋友當對手，關係會先裂",
                    career: "資訊分享出去，事情會比較快。",
                    love: "你們不是在比賽誰更懂誰。",
                    energy: "找人走走，比自己硬練舒服。",
                    mood: "被理解的感覺來了。慢慢享受就好。"
                ),
                .init(
                    headline: "先說出你的節奏",
                    body: "你是{日主}。流日{流日}逢{十神}，同輩的氣壓會比較明顯。把你今天能給的說清楚，比默默硬扛溫柔。",
                    focus: "界線",
                    doItem: "用一句話說清今天你能給什麼",
                    dontItem: "為合群超額答應，事後多半懊悔",
                    career: "分工寫清楚，吵嘴會少很多。",
                    love: "靠近對方，別把自己吞掉。",
                    energy: "留一段只屬於你的喘息。",
                    mood: "被需要很好。若不敢喊停，掏空會成真。"
                ),
                .init(
                    headline: "先對齊方向，再一起走",
                    body: "你是{日主}。流日{流日}見{十神}，適合談共識、組小隊。先確認你們要去哪，再加速。",
                    focus: "共識",
                    doItem: "把共同目標寫成一句話",
                    dontItem: "以為別人都懂你，誤會會堆起來",
                    career: "開會前先對齊一件要交的東西。",
                    love: "一起做一件小事就很好。",
                    energy: "腳步可以同步，睡覺還是看自己。",
                    mood: "歸屬感來了。疲倦也照樣可以說。"
                ),
                .init(
                    headline: "今天只跟昨天的自己比",
                    body: "你是{日主}。流日{流日}遇{十神}，外面容易拿你跟別人比。你只需要比昨天多走一小步。",
                    focus: "內參",
                    doItem: "做一件只為自己的進度",
                    dontItem: "靠別人成就催自己，燃得快也空得快",
                    career: "默默交一件東西，比喊口號有感。",
                    love: "少拿別人的關係來量自己。",
                    energy: "訓練量減一檔，完成度加一檔。",
                    mood: "安靜往前走，也很好看。"
                ),
                .init(
                    headline: "幫手出現時，先確認你的位置",
                    body: "你是{日主}。流日{流日}是{十神}，可能有人伸手。先講清楚誰負責什麼，再動手。",
                    focus: "定位",
                    doItem: "確認你今天最該守的角色",
                    dontItem: "幫到丟掉主線，最後兩頭落空",
                    career: "支援隊友可以，決策權留在手上。",
                    love: "照顧對方，也讓自己被照顧。",
                    energy: "出力適中，恢復也要排進行程。",
                    mood: "被依賴很暖。被消耗就說不。"
                ),
            ],
            pushLines: [
                "力氣留給自己的速度",
                "有人並肩，先別較勁",
                "先說出你的節奏",
                "對齊方向再一起走",
                "今天只跟昨天的自己比",
                "幫手來了，先確認位置",
                "一起做事，別急著證明誰強",
                "留一段只屬於你的安靜",
                "資訊分享出去會比較快",
                "做一件只為自己的進度",
            ],
            tenGodPush: [
                "比肩": ["同輩來了，一起做比互比強", "像照鏡子，看清楚就好"],
                "劫財": ["東西容易流動，先守住主線", "幫忙前先問自己還剩多少"],
            ]
        )

        private static let shiShang = CopyPack(
            variants: [
                .init(
                    headline: "話可以快，靶心要準",
                    body: "你是{日主}。流日{流日}是{十神}，念頭會變多，嘴也會變快。先寫清楚，再決定要不要說出去。",
                    focus: "表達",
                    doItem: "把一個靈感收成一小段可交的東西",
                    dontItem: "用諷刺擋人，傷口會留在關係裡",
                    career: "交作品，比開會表演有用。",
                    love: "說真的，比說得漂亮動人。",
                    energy: "腦很亮，身體記得喝水。",
                    mood: "靈感來了就記。先別急著評分。"
                ),
                .init(
                    headline: "先寫下來，再決定要不要公開",
                    body: "你是{日主}。流日{流日}遇{十神}，創作欲會比較旺。草稿可以奔放，發送鍵請慢一點。",
                    focus: "草稿",
                    doItem: "留下一段不必完美的草稿",
                    dontItem: "為被看見用力表演，事後常更空",
                    career: "讓作品自己說話。",
                    love: "把感覺說清楚就好。",
                    energy: "螢幕時間設個上限。",
                    mood: "靈感很多。挑一個就夠。"
                ),
                .init(
                    headline: "你的鋒芒，拿來修好一件事",
                    body: "你是{日主}。流日{流日}逢{十神}，觀察力很亮。用它把事情推近一步，別拿去刺關係。",
                    focus: "工具",
                    doItem: "用一句精確的話推進一件事",
                    dontItem: "洞察變嘲諷，準沒錯，人也會遠",
                    career: "指出問題時，順便給下一步。",
                    love: "誠實說，尾音留一點軟。",
                    energy: "腦力輸出後，做點用手的事。",
                    mood: "敏銳很珍貴。刻薄的代價，多半是關係變薄。"
                ),
                .init(
                    headline: "想法夠了，交一個小成品",
                    body: "你是{日主}。流日{流日}見{十神}，點子不會少。選一個最小的成品交出去就好。",
                    focus: "交付",
                    doItem: "完成一個可以分享的小成果",
                    dontItem: "開太多不收尾，靈感會變成半成品堆",
                    career: "範圍收窄，交一個版本。",
                    love: "一個具體邀約就夠了。",
                    energy: "站起來十分鐘再開機。",
                    mood: "完成感會比較穩。"
                ),
                .init(
                    headline: "你想讓誰聽懂哪一句",
                    body: "你是{日主}。流日{流日}是{十神}，適合發聲。先問自己：我想讓誰明白什麼。",
                    focus: "意圖",
                    doItem: "把今天要傳達的一句話寫出來",
                    dontItem: "音量大卻沒想清，聽的人只會更亂",
                    career: "簡報先講結論。",
                    love: "少繞彎，直接說你需要什麼。",
                    energy: "話說得多，水也要多喝。",
                    mood: "被聽見很爽。也聽聽回音。"
                ),
                .init(
                    headline: "火花來了，先做個小實驗",
                    body: "你是{日主}。流日{流日}遇{十神}，新點子會比較多。先做最小實驗，再決定要不要放大。",
                    focus: "實驗",
                    doItem: "做一個三十分鐘內能驗證的小試",
                    dontItem: "同時追太多點子，通常一個也交不出",
                    career: "先做原型，再開會。",
                    love: "一起試一件新事，比空談改變好。",
                    energy: "興奮的時候也記得吃飯。",
                    mood: "新鮮感很好。穩定感更耐用。"
                ),
            ],
            pushLines: [
                "話可以快，靶心要準",
                "先寫下來，再決定要不要公開",
                "鋒芒拿來修好一件事",
                "想法夠了，交一個小成品",
                "你想讓誰聽懂哪一句",
                "火花來了，先做小實驗",
                "靈感先記下來",
                "交一個最小成品就好",
                "誠實說，尾音留一點軟",
                "挑一個點子做到可交",
            ],
            tenGodPush: [
                "食神": ["胃口跟靈感一起旺，先吃一口", "享受過程，也收一個成果"],
                "傷官": ["鋒利日，對準問題別對準人", "說清楚比說得漂亮有用"],
            ]
        )

        private static let caiCai = CopyPack(
            variants: [
                .init(
                    headline: "想要很多，先選一個下一步",
                    body: "你是{日主}。流日{流日}見{十神}，機會跟慾望會比較近。今天選一個能動的目標就夠。",
                    focus: "抉擇",
                    doItem: "完成一件看得到結果的小交付",
                    dontItem: "同時開太多情緒戰場，判斷會失準",
                    career: "談條件前，先寫下你的底線。",
                    love: "約一個時間，比空口承諾清楚。",
                    energy: "節奏可以快，睡覺別欠。",
                    mood: "慾望很亮。衝動出手，事後較常後悔。"
                ),
                .init(
                    headline: "機會來了，先量一量尺寸",
                    body: "你是{日主}。流日{流日}遇{十神}，吸引跟資源感會比較強。先問代價跟時間，再答應。",
                    focus: "度量",
                    doItem: "為一個機會列出成本跟回報",
                    dontItem: "怕錯過而全接，時間與錢都容易散",
                    career: "報價前先算自己的底線。",
                    love: "付出要對得起自己。",
                    energy: "做完決定，出去走走消化。",
                    mood: "想要很多。選一個就夠。"
                ),
                .init(
                    headline: "今天清點一下你的心力帳",
                    body: "你是{日主}。流日{流日}是{十神}，物質課題容易浮上來。也看看你把心力花在哪裡。",
                    focus: "清點",
                    doItem: "整理一筆開支或一個願望清單",
                    dontItem: "用消費補情緒，帳單會比情緒更久",
                    career: "價值主張講清楚再談。",
                    love: "共同計畫，比禮物更能連線。",
                    energy: "身體也是本錢，別透支。",
                    mood: "有東西在手上會安心。秩序更安心。"
                ),
                .init(
                    headline: "把已經開始的，再推近一步",
                    body: "你是{日主}。流日{流日}逢{十神}，收成比撒網划算。把已有的機會往前推一格。",
                    focus: "收成",
                    doItem: "推進一個已經開始的目標",
                    dontItem: "舊帳不收就開新戰場，壓力會疊加",
                    career: "跟進舊案子，往往比較值錢。",
                    love: "兌現一個舊承諾。",
                    energy: "專心一件，比多工省力。",
                    mood: "完成舊事，比幻想新事踏實。"
                ),
                .init(
                    headline: "心動很快，決定慢一點",
                    body: "你是{日主}。流日{流日}見{十神}，衝動答應的風險偏高。給自己一小時冷卻再動。",
                    focus: "冷卻",
                    doItem: "把想立刻做的事延後一小時",
                    dontItem: "用速度證明決心，錯決策也來得快",
                    career: "重要郵件先存草稿。",
                    love: "熱烈可以，話說清楚。",
                    energy: "甜食跟咖啡適量就好。",
                    mood: "興奮沒關係。失控的代價通常是錢或關係。"
                ),
                .init(
                    headline: "把「想要」寫成今天能做的一步",
                    body: "你是{日主}。流日{流日}遇{十神}，目標感很強。寫成今天能動的一小步，慾望才不會空轉。",
                    focus: "落地",
                    doItem: "把一個願望拆成今天的具體動作",
                    dontItem: "只想結果不排過程，慾望容易空轉",
                    career: "里程碑寫小一點，比較交得出去。",
                    love: "約一個時間，比一直聊感覺踏實。",
                    energy: "行動前後都補水休息。",
                    mood: "有方向，心就比較穩。"
                ),
            ],
            pushLines: [
                "想要很多，先選一個下一步",
                "機會來了，先量一量尺寸",
                "今天清點一下心力帳",
                "把已經開始的再推近一步",
                "心動很快，決定慢一點",
                "把想要寫成今天能做的一步",
                "跟進舊機會，先別再開新線",
                "談條件前先寫下底線",
                "約一個時間比空口承諾清楚",
                "選一個目標推到看得見結果",
            ],
            tenGodPush: [
                "正財": ["穩一點的日子，把帳目跟節奏理清", "守紀律，比追風口踏實"],
                "偏財": ["機會比較多，先篩再追", "心動時先算風險"],
            ]
        )

        private static let guanSha = CopyPack(
            variants: [
                .init(
                    headline: "壓力來了，先看清楚規則",
                    body: "你是{日主}。流日{流日}是{十神}，外界要求感會比較強。把「必須」拆成你今天走得動的一步。",
                    focus: "界線",
                    doItem: "寫下今天唯一要守住的界線",
                    dontItem: "越解釋越求認同，越容易被牽著走",
                    career: "少開會，多把東西交出去。",
                    love: "少辯贏，多聽完。",
                    energy: "肩頸需要放鬆，再一杯咖啡幫不上。",
                    mood: "緊張會來。硬撐不說，身體通常先出事。"
                ),
                .init(
                    headline: "那座山太大，先切一小塊",
                    body: "你是{日主}。流日{流日}遇{十神}，責任感容易上身。縮小戰場，完成一個可驗收的段落。",
                    focus: "拆解",
                    doItem: "把最大壓力拆成三個小步驟",
                    dontItem: "一次想拆整座山，最容易原地癱瘓",
                    career: "優先序寫在紙上再開工。",
                    love: "說出你需要的支持，別硬撐。",
                    energy: "深呼吸比加速有用。",
                    mood: "壓力在說話。聽聽就好。"
                ),
                .init(
                    headline: "先站穩你自己的標準",
                    body: "你是{日主}。流日{流日}逢{十神}，評價跟規範感偏強。先確認你自己的合格線，再回應外面。",
                    focus: "站穩",
                    doItem: "寫下你自己的合格線",
                    dontItem: "為及格感表演，累積的是疲勞不是信任",
                    career: "用事實回覆，少用情緒辯護。",
                    love: "尊重規則，也尊重彼此的速度。",
                    energy: "肩膀放下，下顎放鬆。",
                    mood: "被看見很好。被定義就算了。"
                ),
                .init(
                    headline: "選一條對你有用的規矩",
                    body: "你是{日主}。流日{流日}見{十神}，適合把日子理一理。選一條對你真正有用的規矩，執行一天。",
                    focus: "秩序",
                    doItem: "執行一條對自己有用的小紀律",
                    dontItem: "用嚴苛換安全感，短安心、長耗損",
                    career: "流程簡一點，才做得出去。",
                    love: "約定要做得到，才算溫柔。",
                    energy: "規律睡眠比臨時補眠有效。",
                    mood: "有一點結構，心會安靜下來。"
                ),
                .init(
                    headline: "少辯論，把事情做完",
                    body: "你是{日主}。流日{流日}是{十神}，爭執跟證明欲可能升高。用一個結果結束討論。",
                    focus: "交付",
                    doItem: "用一個結果結束一場爭論",
                    dontItem: "為面子拉長戰線，輸的往往是關係與睡眠",
                    career: "郵件回事實跟下一步就好。",
                    love: "先停火，再談感受。",
                    energy: "爭論很耗電，之後要補眠。",
                    mood: "辯贏一場很容易。關係裂了，修復比較貴。"
                ),
                .init(
                    headline: "外面很吵，縮回你能影響的三件事",
                    body: "你是{日主}。流日{流日}遇{十神}，控制感跟被控制感交織。回到你真正動得了的三件事。",
                    focus: "可控",
                    doItem: "列出今天你真正能影響的三件事",
                    dontItem: "想掌控別人反應，壓力會先回到自己身上",
                    career: "範圍寫死，產出才準。",
                    love: "管好自己的語氣就很夠。",
                    energy: "走路放電，比繼續刷訊息好。",
                    mood: "世界縮小一點，壓力也跟著小。"
                ),
            ],
            pushLines: [
                "壓力來了，先看清楚規則",
                "那座山太大，先切一小塊",
                "先站穩你自己的標準",
                "選一條對你有用的規矩",
                "少辯論，把事情做完",
                "縮回你能影響的三件事",
                "緊張可以來，先別下結論",
                "寫下今天唯一要守的界線",
                "用事實回覆就好",
                "肩頸放鬆一下",
            ],
            tenGodPush: [
                "正官": ["規範感比較重，一次只扛一件", "名分跟責任來了，慢慢接"],
                "七殺": ["壓力比較鋒利，戰場先縮小", "動手之前先確認規則"],
            ]
        )

        private static let yinShou = CopyPack(
            variants: [
                .init(
                    headline: "今天往裡走走",
                    body: "你是{日主}。流日{流日}逢{十神}，吸收跟整合會比較順。把輸入變成一點自己的理解就好。",
                    focus: "修整",
                    doItem: "整理一個清單或一段筆記",
                    dontItem: "用忙碌蓋疲倦，休息會被一直延後",
                    career: "複盤一下，比再開戰場划算。",
                    love: "安靜待在一起也很好。",
                    energy: "早一點關螢幕。",
                    mood: "安靜的時候，人會回來。"
                ),
                .init(
                    headline: "輸入夠了，消化一下",
                    body: "你是{日主}。流日{流日}是{十神}，學習欲會比較強。停下來消化，比再加一本書有用。",
                    focus: "消化",
                    doItem: "把昨天學到的寫成三句話",
                    dontItem: "用更多資訊麻醉不安，焦慮常更大",
                    career: "知識變成流程，才算你的。",
                    love: "多聽一點，少急著給建議。",
                    energy: "午睡或早睡都算生產。",
                    mood: "大腦吃飽了。留點空白。"
                ),
                .init(
                    headline: "先把自己安頓好",
                    body: "你是{日主}。流日{流日}遇{十神}，依靠跟被依靠的主題容易浮上來。先把你自己安頓好。",
                    focus: "安頓",
                    doItem: "完成一件照顧身體的小事",
                    dontItem: "求助變卸責，支持的人也會退",
                    career: "找資源可以，最後還是你站著決定。",
                    love: "接受關心，也說出你的節奏。",
                    energy: "吃點熱的，少空胃硬撐。",
                    mood: "先抱住自己，再靠近別人。"
                ),
                .init(
                    headline: "今天留一點空白",
                    body: "你是{日主}。流日{流日}見{十神}，輸出可以少一點。空著也沒關係，人需要喘口氣。",
                    focus: "留白",
                    doItem: "安排一段沒有計畫的空白",
                    dontItem: "行程塞滿縫隙，人會先碎在細節裡",
                    career: "合併會議，刪掉表演性行程。",
                    love: "靜靜待著也算陪伴。",
                    energy: "螢幕離遠一點。",
                    mood: "可以少產出。若連休息都不許自己，疲倦會轉成麻木。"
                ),
                .init(
                    headline: "問自己一句：我真正需要什麼",
                    body: "你是{日主}。流日{流日}逢{十神}，直覺跟記憶會比較清楚。寫下答案，別急著對外解釋。",
                    focus: "詢問",
                    doItem: "寫下此刻真正的需要（一句話）",
                    dontItem: "用別人期待蓋住感覺，久了會認不出自己",
                    career: "方向感比速度重要。",
                    love: "先懂自己，再靠近別人。",
                    energy: "慢一點完成日常就好。",
                    mood: "答案可能很簡單。讓它簡單。"
                ),
                .init(
                    headline: "用自己的話，再說一次",
                    body: "你是{日主}。流日{流日}是{十神}，適合複盤跟轉譯。用你的話重說一次學到的東西。",
                    focus: "轉譯",
                    doItem: "用自己的話重述一個重要觀念",
                    dontItem: "只收藏不消化，知識會變成心理負擔",
                    career: "筆記要能教給別人才算懂。",
                    love: "分享感受，不只分享資訊。",
                    energy: "讀完活動一下眼睛跟肩頸。",
                    mood: "理解之後，人會比較穩。"
                ),
            ],
            pushLines: [
                "今天往裡走走",
                "輸入夠了，消化一下",
                "先把自己安頓好",
                "今天留一點空白",
                "問自己：我真正需要什麼",
                "用自己的話再說一次",
                "安靜的時候人會回來",
                "整理一個清單或一段筆記",
                "複盤一下再往前",
                "早一點關螢幕",
            ],
            tenGodPush: [
                "正印": ["有人願意幫你，接住也保有自己", "學完落地一點點就好"],
                "偏印": ["靈感比較偏門，先記下來", "想獨處就獨處"],
            ]
        )
    }
}
