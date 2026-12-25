import Combine
import Foundation

/// NS-150 — 「排盤中」 dual-engine anticipation wait (水墨 staged compute).
///
/// Sits between birth confirm (NS-22/23) and NS-24 dual-chart reveal.
/// Stage copy advances on a calm cadence; **exit** is driven only by an
/// engine/API ready (or offline natal) signal — never a fixed timer that
/// dismisses before charts exist.
enum OnboardingChartBuilding {
    /// Maximum staged beats (AC: max 4).
    static let maxBeats = 4
    /// Calm cadence between beat advances (seconds).
    static let beatIntervalSeconds: Double = 2.4
    /// After this elapsed wait, enter ambient loop (AC: >~12s).
    static let slowThresholdSeconds: Double = 12.0
    /// Brief hold on the final beat when compute finishes early (seconds).
    static let finalHoldSeconds: Double = 0.85
    /// Reduce Motion hold — still readable, no fake delay theater.
    static let reduceMotionHoldSeconds: Double = 0.15

    /// Analytics event names (NS-50 companions; outside `coreFunnel`).
    enum AnalyticsName {
        static let shown = "onboarding_chart_building_shown"
        static let readyMs = "onboarding_chart_building_ready_ms"
        static let failed = "onboarding_chart_building_failed"
    }

    /// One staged copy beat — 繁中 primary / EN secondary.
    struct Beat: Equatable, Sendable {
        let zh: String
        let en: String
    }

    /// Staged beats (examples from Notion AC — modern/philosophical, no 大凶/FOMO).
    static let beats: [Beat] = [
        Beat(zh: "對齊節氣與四柱", en: "Aligning solar terms and the four pillars"),
        Beat(zh: "安頓命宮與主星", en: "Settling the Life Palace and major stars"),
        Beat(zh: "收斂成今日可讀的一句", en: "Gathering today's readable line"),
        Beat(zh: "雙盤將至", en: "Both charts are nearly ready"),
    ]

    static let titleZh = "排盤中"
    static let titleEn = "Building your charts"
    static let eyebrowZh = "八字 · 紫微"
    static let eyebrowEn = "BaZi · Zi Wei"
    static let ambientZh = "還在為你排盤"
    static let ambientEn = "Still arranging your charts"
    static let retryZh = "再試一次"
    static let retryEn = "Try again"
    static let failureHintZh = "這次沒排好，我們可以再來一次。"
    static let failureHintEn = "That didn't land — we can try again."

    /// Fear / FOMO / marketplace fragments banned on the wait surface (NS-51).
    static let bannedFragments: [String] = [
        "大凶",
        "大吉大利",
        "大吉",
        "FOMO",
        "命運正在載入",
        "your fate is loading",
        "注定",
        "算命",
        "加購",
        "升級解鎖",
        "必做",
        "斷簽",
        "streak",
        "XP",
        "開運",
        "治病",
        "死亡",
        "疾病",
    ]

    /// Soft city crumb — only when the user already chose a named city.
    /// Never invent 日主 / 命宮 before compute completes.
    static func cityLineZh(cityNameZh: String?) -> String? {
        let name = (cityNameZh ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != "未知", name != "Unknown" else { return nil }
        return "以\(name)為起點"
    }

    static func cityLineEn(cityNameZh: String?) -> String? {
        let name = (cityNameZh ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != "未知", name != "Unknown" else { return nil }
        return "Starting from \(name)"
    }

    /// Beat at index, clamped to the catalog.
    static func beat(at index: Int) -> Beat {
        let i = max(0, min(index, beats.count - 1))
        return beats[i]
    }

    @discardableResult
    static func assertCopyIsSafe(_ text: String) -> Bool {
        for fragment in bannedFragments where text.contains(fragment) {
            assertionFailure("Onboarding chart-building copy must not contain \(fragment)")
            return false
        }
        return true
    }

    static func isCopySafe(_ text: String) -> Bool {
        for fragment in bannedFragments where text.contains(fragment) {
            return false
        }
        return true
    }

    /// All primary surface strings for safety checks.
    static var allSurfaceCopyZh: [String] {
        beats.map(\.zh) + [titleZh, eyebrowZh, ambientZh, retryZh, failureHintZh]
    }
}

/// Timing helpers — pure, testable without SwiftUI (NS-150).
enum OnboardingChartBuildingTiming {
    /// Advance beat index, or `nil` when already on the last beat.
    static func nextBeatIndex(from current: Int, maxBeats: Int = OnboardingChartBuilding.maxBeats) -> Int? {
        let next = current + 1
        guard next < maxBeats else { return nil }
        return next
    }

    /// Whether elapsed wait warrants the ambient slow-path loop.
    static func shouldEnterAmbient(
        elapsed: TimeInterval,
        threshold: TimeInterval = OnboardingChartBuilding.slowThresholdSeconds
    ) -> Bool {
        elapsed >= threshold
    }

    /// Hold after ready before exiting to NS-24 reveal.
    static func finalHoldSeconds(reduceMotion: Bool) -> TimeInterval {
        reduceMotion
            ? OnboardingChartBuilding.reduceMotionHoldSeconds
            : OnboardingChartBuilding.finalHoldSeconds
    }

    /// Stage timers never mark ready — only the engine/API signal may.
    static func timerMayMarkReady() -> Bool { false }
}

/// Presentation phases for the anticipation wait (NS-150).
enum OnboardingChartBuildingPhase: Equatable, Sendable {
    case idle
    /// Staged beat index `0..<maxBeats`.
    case building(beat: Int)
    /// Slow path — ambient loop while still waiting on engines.
    case ambient
    case ready
    case failed(message: String)
}

/// Orchestrates staged copy while charts compute; exit only on ready/fail (NS-150).
@MainActor
final class OnboardingChartBuildingController: ObservableObject {
    @Published private(set) var phase: OnboardingChartBuildingPhase = .idle
    @Published private(set) var beatIndex: Int = 0
    @Published private(set) var cityNameZh: String?
    @Published private(set) var readyElapsedMs: Int?
    /// When `true`, host may transition to NS-24 reveal.
    @Published private(set) var canExitToReveal: Bool = false

    private var startedAt: Date?
    private var beatTask: Task<Void, Never>?
    private var holdTask: Task<Void, Never>?
    private var didTrackShown = false
    private var enginesReady = false

    var currentBeat: OnboardingChartBuilding.Beat {
        OnboardingChartBuilding.beat(at: beatIndex)
    }

    var showsAmbientHint: Bool {
        if case .ambient = phase { return true }
        return false
    }

    /// Begin wait — records start time, fires `shown` once, starts beat cadence.
    func start(cityNameZh: String?) {
        beatTask?.cancel()
        holdTask?.cancel()
        self.cityNameZh = cityNameZh
        startedAt = Date()
        readyElapsedMs = nil
        canExitToReveal = false
        enginesReady = false
        beatIndex = 0
        phase = .building(beat: 0)
        if !didTrackShown {
            didTrackShown = true
            AnalyticsService.shared.trackOnboardingChartBuildingShown()
        }
        scheduleBeatCadence()
    }

    /// Soft retry after true failure — resets wait without inventing a chart.
    func retry(cityNameZh: String?) {
        start(cityNameZh: cityNameZh)
    }

    /// Engine/API (or offline natal) signaled ready — never called by the stage timer.
    /// Holds the final beat briefly, then sets `canExitToReveal` for the host.
    func markReady(reduceMotion: Bool) async {
        guard !enginesReady else {
            canExitToReveal = true
            return
        }
        enginesReady = true
        beatTask?.cancel()
        beatTask = nil
        holdTask?.cancel()
        let elapsedMs: Int
        if let startedAt {
            elapsedMs = Int((Date().timeIntervalSince(startedAt) * 1000).rounded())
        } else {
            elapsedMs = 0
        }
        readyElapsedMs = elapsedMs
        phase = .ready
        AnalyticsService.shared.trackOnboardingChartBuildingReadyMs(elapsedMs)
        let hold = OnboardingChartBuildingTiming.finalHoldSeconds(reduceMotion: reduceMotion)
        let ns = UInt64(hold * 1_000_000_000)
        try? await Task.sleep(nanoseconds: ns)
        canExitToReveal = true
    }

    /// True failure — calm retry only (no guilt / paywall).
    func markFailed(message: String) {
        enginesReady = false
        beatTask?.cancel()
        beatTask = nil
        holdTask?.cancel()
        holdTask = nil
        canExitToReveal = false
        phase = .failed(message: message)
        AnalyticsService.shared.trackOnboardingChartBuildingFailed()
    }

    func reset() {
        beatTask?.cancel()
        holdTask?.cancel()
        beatTask = nil
        holdTask = nil
        phase = .idle
        beatIndex = 0
        cityNameZh = nil
        readyElapsedMs = nil
        canExitToReveal = false
        enginesReady = false
        startedAt = nil
        didTrackShown = false
    }

    // MARK: - Beat cadence (never marks ready)

    private func scheduleBeatCadence() {
        beatTask?.cancel()
        guard !enginesReady else { return }
        let interval = OnboardingChartBuilding.beatIntervalSeconds
        beatTask = Task { [weak self] in
            while !Task.isCancelled {
                let ns = UInt64(interval * 1_000_000_000)
                try? await Task.sleep(nanoseconds: ns)
                guard !Task.isCancelled, let self else { return }
                await self.advanceBeatTick()
            }
        }
    }

    /// Advance staged copy or enter ambient — **never** marks ready.
    func advanceBeatTick() {
        guard !enginesReady else { return }
        precondition(
            OnboardingChartBuildingTiming.timerMayMarkReady() == false,
            "Stage timer must never mark charts ready"
        )
        let elapsed = startedAt.map { Date().timeIntervalSince($0) } ?? 0
        if let next = OnboardingChartBuildingTiming.nextBeatIndex(from: beatIndex) {
            beatIndex = next
            phase = .building(beat: next)
            return
        }
        // On final beat: stay until slow threshold, then ambient loop.
        if OnboardingChartBuildingTiming.shouldEnterAmbient(elapsed: elapsed) {
            phase = .ambient
        } else {
            phase = .building(beat: beatIndex)
        }
    }
}
