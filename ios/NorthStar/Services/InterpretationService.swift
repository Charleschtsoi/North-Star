import Foundation

/// Fetches and caches AI star/palace interpretation cards (NS-38).
///
/// Server already caches repeats; this client cache avoids duplicate network
/// calls while a bottom sheet is open or re-opened in-session.
@MainActor
final class InterpretationService {
    private let client: APIClient
    private var memory: [String: InterpretationResponseDTO] = [:]

    init(client: APIClient) {
        self.client = client
    }

    func interpretation(
        target: String,
        starNameZh: String? = nil,
        palaceNameZh: String,
        palaceBranchZh: String,
        brightnessZh: String? = nil,
        sihuaKindZh: String? = nil,
        starsSummary: String? = nil,
        locale: String = "zh-TW"
    ) async throws -> InterpretationResponseDTO {
        let key = [
            target,
            starNameZh ?? "",
            palaceNameZh,
            palaceBranchZh,
            brightnessZh ?? "",
            sihuaKindZh ?? "",
            starsSummary ?? "",
            locale,
        ].joined(separator: "|")
        if let hit = memory[key] {
            // Mark as cached locally for UI — mirror server semantics.
            return InterpretationResponseDTO(
                target: hit.target,
                text: hit.text,
                textZh: hit.textZh,
                textEn: hit.textEn,
                cached: true,
                safetyPassed: hit.safetyPassed,
                promptExcerpt: hit.promptExcerpt
            )
        }
        let body = InterpretationRequestBody(
            target: target,
            starNameZh: starNameZh,
            palaceNameZh: palaceNameZh,
            palaceBranchZh: palaceBranchZh,
            brightnessZh: brightnessZh,
            sihuaKindZh: sihuaKindZh,
            starsSummary: starsSummary,
            locale: locale
        )
        let response = try await client.fetchInterpretation(body)
        memory[key] = response
        return response
    }

    func clearCache() {
        memory.removeAll()
    }

    /// Offline / error fallback — modern philosophical tone, no fear language.
    static func localFallback(
        target: String,
        starNameZh: String?,
        palaceNameZh: String,
        palaceBranchZh: String,
        brightnessZh: String?,
        sihuaKindZh: String?
    ) -> InterpretationResponseDTO {
        let bright = brightnessZh ?? "平"
        let sihua = sihuaKindZh.map { "，\($0)為節奏加了一層提示" } ?? ""
        let textZh: String
        if target == "star", let star = starNameZh {
            textZh =
                "\(star)落在你的\(palaceNameZh)（\(palaceBranchZh)），亮度「\(bright)」\(sihua)。" +
                "這是地圖上的座標，不是吉凶判決——先照顧節奏，再決定要不要用力。"
        } else {
            textZh =
                "\(palaceNameZh)（\(palaceBranchZh)）描述這個生活領域的質地\(sihua)。" +
                "把宮位讀成地圖，而不是判決。"
        }
        let textEn =
            "A calm map reading for \(palaceNameZh) (\(palaceBranchZh))" +
            (starNameZh.map { " · \($0)" } ?? "") +
            ". Tempo first, verdict never."
        return InterpretationResponseDTO(
            target: target,
            text: textZh,
            textZh: textZh,
            textEn: textEn,
            cached: false,
            safetyPassed: true,
            promptExcerpt: "local-fallback"
        )
    }
}
