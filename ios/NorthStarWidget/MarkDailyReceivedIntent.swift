import AppIntents
import Foundation

/// NS-138 — WidgetKit App Intent: mark today's guidance 「已收」 without opening the app.
///
/// Fast path: writes App Group NS-78 complete flag + payload `isRead`, reloads
/// timelines. Must **not** set `openAppWhenRun` — receipt finishes on the Home
/// Screen. Do not share this type with Live Activity intents.
struct MarkDailyReceivedIntent: AppIntent {
    static var title: LocalizedStringResource = "今日已收"
    static var description = IntentDescription(
        "將今日指引標為已收。不開啟北辰。"
    )

    /// AC: never launch the host solely to mark received.
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult {
        _ = WidgetMarkReceived.perform()
        return .result()
    }
}
