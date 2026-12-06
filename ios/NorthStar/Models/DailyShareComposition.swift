import Foundation

/// Stories / image-card composition contract — 「只帶一句」 meter-off default (NS-131).
///
/// Owns **what** is drawn on the NS-46 Stories PNG. Delivery (9:16 canvas +
/// system share sheet) stays NS-46; Phase-1 plain-text soft share stays NS-103.
/// Default = identity + one calm sentence. Optional 「附上今日氣象」 (off by default)
/// adds ≤1 NS-88 agency band label (NS-130 lens when set) — never meters, 忌 lists,
/// percents, or blur-teaser half-cards.
enum DailyShareComposition {
    /// Analytics — Stories composition rasterized / handed to share sheet.
    static let renderEvent = "daily_stories_share_render"
    /// Analytics — user opted into the optional weather band (expect rare).
    static let meterOptInEvent = "daily_stories_share_meter_opt_in"

    /// Soft copy / raster ban list (NS-46 PII + NS-51 wellness + sharebait).
    static let bannedFragments: [String] = [
        // Fear / grade language
        "大吉", "大凶", "兇", "厄運", "失敗", "危險", "倒霉",
        // FOMO scarcity
        "再不看會", "不看就", "錯過就", "今天不看", "FOMO",
        "share or lose", "share to unlock", "分享才能解鎖", "斷簽",
        // Superstition marketplace / paywall CTAs
        "算命師預約", "marketplace", "unlock", "升級才能", "訂閱才能",
        "paywall", "premium", "beichen.app/premium", "northstar.app/pay",
        // Medical / financial guarantees
        "保證獲利", "必賺", "必虧", "治病", "癌症", "會死",
        // Birth / contact PII markers (NS-46 stands)
        "birth_date", "birth_time", "birth_city", "生日", "出生時間",
        "latitude", "longitude",
        // Meter / 忌 dump chrome
        "今日可選", "今日緩一緩", "%", "分之",
        "streak", "XP", "經驗值",
    ]

    /// Glyphs / column headers that must never appear on the **default** raster.
    static let defaultHiddenGlyphs: [String] = [
        "忌", "宜", "%", "事業", "感情", "體力", "心情",
        "大吉", "大凶", "blur", "teaser",
    ]

    // MARK: - Soft copy

    enum SoftCopy {
        static let weatherToggleZh = "附上今日氣象"
        static let weatherToggleEn = "Include today’s weather"
        static let weatherToggleHintZh = "可選 · 預設關閉 · 不加分數"
        static let weatherToggleHintEn = "Optional · off by default · no scores"
        static let storiesCaptionZh = "只帶一句 · 不含分數與忌列"
        static let storiesCaptionEn = "One sentence · no meters or 忌 lists"
        static let noGuiltFragments: [String] = [
            "你還沒分享",
            "分享才能解鎖",
            "share to unlock",
            "share or lose streak",
            "斷簽",
        ]
    }

    // MARK: - Payload

    /// Sentence-first Stories composition (what gets drawn).
    struct Payload: Equatable, Sendable {
        /// Optional quiet identity (日主 · 命宮) — never birth PII.
        let identityLine: String?
        /// One guidance sentence — the 「今日一句」 lead.
        let sentence: String
        /// Optional ≤1 agency band label when toggle is on (e.g. 「感情 · 今日宜緩」).
        let weatherLabel: String?
        /// Whether the optional weather band was requested.
        let includeWeatherBand: Bool

        /// Template id for analytics — always sentence-first.
        var templateID: String { "sentence_first" }

        /// True when the optional weather band is present on the card.
        var hasWeatherBand: Bool {
            includeWeatherBand && !(weatherLabel?.isEmpty ?? true)
        }
    }

    // MARK: - Resolve

    /// Build the Stories composition from Daily lead + optional weather band.
    ///
    /// - Parameters:
    ///   - headline: NS-99 「今日一句」 lead (required).
    ///   - identityLine: Optional 日主·命宮 — never lat/lng / birth date.
    ///   - includeWeatherBand: 「附上今日氣象」 toggle (default **false**).
    ///   - guidance: Used only when the weather band is on (NS-88 meters).
    ///   - focusOverrideID: NS-130 day lens when set; else engine focus.
    ///   - language: Label language for the optional band.
    static func resolve(
        headline: String,
        identityLine: String? = nil,
        includeWeatherBand: Bool = false,
        guidance: DailyGuidance? = nil,
        focusOverrideID: String? = nil,
        language: AppPreferencesStore.Language = .zhHant
    ) -> Payload? {
        let sentence = sanitize(headline)
        guard !sentence.isEmpty else { return nil }

        let identity = sanitizeOptionalIdentity(identityLine)
        let weather: String? = {
            guard includeWeatherBand, let guidance else { return nil }
            return agencyWeatherLabel(
                from: guidance,
                focusOverrideID: focusOverrideID,
                language: language
            )
        }()

        let assembled = [identity, sentence, weather]
            .compactMap { $0 }
            .joined(separator: "\n")
        guard !containsBannedFragment(assembled) else { return nil }
        guard !containsExcludedDump(assembled, allowSingleWeather: weather != nil) else {
            return nil
        }

        return Payload(
            identityLine: identity,
            sentence: sentence,
            weatherLabel: weather,
            includeWeatherBand: includeWeatherBand
        )
    }

    /// ≤1 agency band label from NS-88 focus (NS-130 override when set).
    ///
    /// Format: 「感情 · 今日宜緩」 — never 大吉/大凶, never percents.
    static func agencyWeatherLabel(
        from guidance: DailyGuidance,
        focusOverrideID: String? = nil,
        language: AppPreferencesStore.Language = .zhHant
    ) -> String? {
        let meters = DailyWeatherScoreMapper.meters(
            from: guidance,
            isPremium: true,
            focusOverrideID: focusOverrideID
        )
        guard let focus = meters.first(where: \.isFocus) ?? meters.first else {
            return nil
        }
        let band = language == .en ? focus.band.labelEn : focus.band.labelZh
        let title = focus.titleZh
        let label = "\(title) · \(band)"
        let cleaned = sanitize(label)
        guard !cleaned.isEmpty else { return nil }
        // Hard ban numeric grades / fortune labels on the band.
        if cleaned.contains("%") || cleaned.contains("大吉") || cleaned.contains("大凶") {
            return nil
        }
        return cleaned
    }

    /// Map composition → NS-46 share-card request (sentence-first; body = weather only).
    static func shareCardRequest(
        displayName: String,
        payload: Payload
    ) -> ShareCardRequestBody {
        let weather = String((payload.weatherLabel ?? "").prefix(160))
        return ShareCardRequestBody(
            displayName: ShareCardService.sanitizeDisplayName(displayName),
            headline: String(payload.sentence.prefix(80)),
            body: weather,
            identityLine: String((payload.identityLine ?? "").prefix(40)),
            cardKind: "daily",
            weatherLabel: weather
        )
    }

    /// Strings that will be painted onto the Stories raster (snapshot contract).
    static func rasterizedTextBlob(from payload: Payload, displayName: String = "") -> String {
        [
            Brand.appName,
            "今日指引",
            displayName,
            payload.identityLine ?? "",
            payload.sentence,
            payload.weatherLabel ?? "",
            "生活觀察 · 非占卜",
        ]
        .joined(separator: "\n")
    }

    /// Default composition must hide meters / 忌 columns / blur teasers.
    static func defaultRasterHidesMetersAndJi(_ blob: String) -> Bool {
        // Full four-meter dump
        if blob.contains("事業"), blob.contains("感情"),
           blob.contains("體力"), blob.contains("心情") {
            return false
        }
        // 忌 / 宜 column headers as list chrome
        if blob.contains("今日可選") || blob.contains("今日緩一緩") {
            return false
        }
        // Standalone 忌 column (not part of banned-but-sanitized copy)
        if blob.contains("忌列") || blob.contains("\n忌\n") || blob.hasPrefix("忌") {
            return false
        }
        if blob.contains("%") { return false }
        if blob.localizedCaseInsensitiveContains("blur") { return false }
        if blob.localizedCaseInsensitiveContains("teaser") { return false }
        return true
    }

    // MARK: - Sanitizers

    static func sanitize(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if containsBannedFragment(trimmed) { return "" }
        return trimmed
    }

    static func sanitizeOptionalIdentity(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lower = trimmed.lowercased()
        for key in ["birth", "latitude", "longitude", "lat=", "lng=", "生日", "出生"] {
            if lower.contains(key) { return nil }
        }
        if containsBannedFragment(trimmed) { return nil }
        return trimmed
    }

    static func containsBannedFragment(_ text: String) -> Bool {
        let lower = text.lowercased()
        return bannedFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }

    /// Reject score grids / 宜忌 lists / Premium URLs on the assembled card.
    static func containsExcludedDump(
        _ text: String,
        allowSingleWeather: Bool = false
    ) -> Bool {
        let dumpHeaders = [
            "今日可選",
            "今日緩一緩",
            "何以如此",
            "beichen.app/premium",
            "northstar.app/pay",
            "/paywall",
            "升級星命",
            "share to unlock",
            "share or lose",
        ]
        if dumpHeaders.contains(where: { text.contains($0) }) { return true }
        // Full meter grid dump (all four weather labels together).
        if text.contains("事業"), text.contains("感情"),
           text.contains("體力"), text.contains("心情") {
            // A single 「事業 · 今日宜穩」 band is fine; four titles together is a dump.
            if !allowSingleWeather { return true }
            let titles = ["事業", "感情", "體力", "心情"]
            let hitCount = titles.filter { text.contains($0) }.count
            if hitCount >= 3 { return true }
        }
        return false
    }

    static func containsGuiltChrome(_ text: String) -> Bool {
        let lower = text.lowercased()
        return SoftCopy.noGuiltFragments.contains { frag in
            lower.contains(frag.lowercased())
        }
    }
}
