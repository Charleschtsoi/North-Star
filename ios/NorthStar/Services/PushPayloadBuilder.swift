import Foundation

/// Shared morning push 「今日一句」 contract (NS-101 + NS-157 tone gate).
///
/// Lock-screen body is the same calm lead line NS-99 shows in 每日 — never a
/// paywall tease, fear cliffhanger, upsell, or interpersonal cruelty.
/// Remote (NS-34) and local (NS-75) both build through this helper; NS-157
/// 「語氣守門」 runs after marketing lint (rewrite → dated fallback).
enum PushPayloadBuilder {
    /// Analytics / deep-link marker — body sourced from 「今日一句」.
    static let payloadSource = "jin_yi_ju"
    /// Query value identifying push as the open source.
    static let fromQueryValue = "push"
    /// Lock-screen length budget (AC: ≤50-char faithful truncation).
    static let maxBodyChars = 50
    /// Soft agency fallback when the lead fails lint.
    static let safeFallbackZh = "今天先把力氣留給自己。慢一點，也仍然在路上。"

    /// NotificationCenter bridge so AppDelegate can open Daily without a nav ref.
    static let openDailyNotification = Notification.Name("northstar.push.openDaily")

    /// Hard bans — paywall / trial / unlock / FOMO / streak guilt / fear hooks.
    static let bannedFragments: [String] = [
        "paywall",
        "trial",
        "升級",
        "unlock",
        "open to see",
        "open to unlock",
        "打開才看得到",
        "打開才知道",
        "點開才知道",
        "訂閱才能",
        "解鎖完整",
        "免費試用",
        "連續打卡",
        "斷簽",
        "streak",
        "shame",
        "guilt",
        "錯過會",
        "再不打開",
        "保證獲利",
        "必賺",
        "大凶",
        "大吉大利",
        "血光",
        "必做",
        "FOMO",
        "死",
        "病重",
        "破產",
    ]

    // MARK: - Build

    /// Morning push chrome from the canonical 「今日一句」 string.
    static func buildMorning(
        jinYiJu: String,
        dayMaster: String? = nil,
        dayKey: String,
        appName: String = Brand.appName,
        liuriPalace: String? = nil
    ) -> Payload {
        let gated = PushToneLint.gate(
            jinYiJu,
            dayKey: dayKey,
            dayMaster: dayMaster,
            liuriPalace: liuriPalace
        )
        let body = sanitizeAndTruncate(gated.body)
        let title = softTitle(appName: appName, dayMaster: dayMaster)
        var userInfo: [String: String] = [
            "northstar_day": dayKey,
            "slot": "morning",
            "payload_source": payloadSource,
            "deep_link": deepLinkURL(dayKey: dayKey).absoluteString,
            "from": fromQueryValue,
            "tone_resolution": gated.resolution.rawValue,
        ]
        if let ban = gated.banClass {
            userInfo["tone_ban_class"] = ban.rawValue
        }
        return Payload(
            title: title,
            body: body,
            userInfo: userInfo,
            payloadSource: payloadSource,
            toneResolution: gated.resolution.rawValue,
            toneAnalyticsEvents: gated.analyticsEvents,
            toneBanClass: gated.banClass?.rawValue
        )
    }

    /// Soft brand / identity title — never a second contradictory claim.
    static func softTitle(appName: String = Brand.appName, dayMaster: String?) -> String {
        let master = (dayMaster ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !master.isEmpty {
            return "\(appName) · \(master)"
        }
        return "\(appName) · 今天這一句"
    }

    /// Strip banned fragments; truncate ≤50 grapheme clusters faithfully.
    ///
    /// NS-157 tone classes are gated before this helper; this keeps the NS-101
    /// marketing / fear safety net for any residual string.
    static func sanitizeAndTruncate(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !containsBanned(trimmed), PushToneLint.lint(trimmed).ok else {
            return truncateFaithfully(safeFallbackZh, maxChars: maxBodyChars)
        }
        return truncateFaithfully(trimmed, maxChars: maxBodyChars)
    }

    static func containsBanned(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

    /// Truncate on Character boundaries; prefer soft punctuation near the cut.
    static func truncateFaithfully(_ text: String, maxChars: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxChars else { return trimmed }
        let prefix = String(trimmed.prefix(maxChars))
        let softMarks = CharacterSet(charactersIn: "。，、 ·—")
        var softOffset: Int?
        for (offset, ch) in prefix.enumerated().reversed() {
            if ch.unicodeScalars.allSatisfy({ softMarks.contains($0) }) {
                softOffset = offset
                break
            }
        }
        let cut: String
        if let softOffset, softOffset >= max(8, maxChars / 2) {
            let idx = prefix.index(prefix.startIndex, offsetBy: softOffset)
            // Keep the punctuation mark when it's 。／，／、
            let keepMark = "。，、".contains(prefix[idx])
            let end = keepMark ? prefix.index(after: idx) : idx
            cut = String(prefix[..<end]).trimmingCharacters(in: CharacterSet(charactersIn: " ·"))
        } else {
            cut = prefix.trimmingCharacters(in: CharacterSet(charactersIn: " ·，、"))
        }
        return cut + "…"
    }

    // MARK: - Deep link

    /// `northstar://tab/daily?from=push&payload_source=jin_yi_ju[&day=…]`
    static func deepLinkURL(dayKey: String? = nil) -> URL {
        var components = URLComponents(url: AppTab.daily.deepLinkURL, resolvingAgainstBaseURL: false)!
        var items: [URLQueryItem] = [
            URLQueryItem(name: "from", value: fromQueryValue),
            URLQueryItem(name: "payload_source", value: payloadSource),
        ]
        if let dayKey, !dayKey.isEmpty {
            items.append(URLQueryItem(name: "day", value: dayKey))
        }
        components.queryItems = items
        return components.url!
    }

    static func isPushSource(_ url: URL) -> Bool {
        guard AppTab.from(url: url) == .daily else { return false }
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            return false
        }
        return items.contains { $0.name == "from" && $0.value == fromQueryValue }
    }

    static func payloadSource(from url: URL) -> String? {
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            return nil
        }
        return items.first(where: { $0.name == "payload_source" })?.value
    }

    /// Pending open metadata consumed once by Daily `daily_open`.
    enum PendingOpen {
        private static let sourceKey = "northstar.push.pendingPayloadSource"
        private static let dayKey = "northstar.push.pendingDay"

        static func store(
            payloadSource: String,
            day: String?,
            defaults: UserDefaults = .standard
        ) {
            defaults.set(payloadSource, forKey: sourceKey)
            if let day, !day.isEmpty {
                defaults.set(day, forKey: dayKey)
            } else {
                defaults.removeObject(forKey: dayKey)
            }
        }

        static func consumePayloadSource(defaults: UserDefaults = .standard) -> String? {
            let value = defaults.string(forKey: sourceKey)
            defaults.removeObject(forKey: sourceKey)
            defaults.removeObject(forKey: dayKey)
            return value
        }
    }

    // MARK: - Types

    struct Payload: Equatable, Sendable {
        let title: String
        let body: String
        let userInfo: [String: String]
        let payloadSource: String
        /// NS-157 — `pass` / `rewrite` / `fallback`.
        var toneResolution: String = "pass"
        /// NS-157 — analytics event names to emit at schedule/send time.
        var toneAnalyticsEvents: [String] = []
        /// NS-157 — primary ban class when lint failed.
        var toneBanClass: String? = nil
    }
}
