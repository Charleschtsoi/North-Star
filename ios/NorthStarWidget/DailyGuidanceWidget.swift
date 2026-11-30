import SwiftUI
import WidgetKit

/// Home / Lock Screen daily glance — identity + one-liner (NS-62 / NS-110 / NS-125).
///
/// Families: `systemSmall` (Home + Lock) and `systemMedium` (score strip when premium
/// and mode allows). Day-bound: TimelineProvider ignores non-today cache; glance
/// modes switch hierarchy without changing deep-link routing.
struct DailyGuidanceWidget: Widget {
    let kind: String = DailyGuidanceWidgetKind.id

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DailyGuidanceTimelineProvider()) { entry in
            DailyGuidanceWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    Color(red: 0.102, green: 0.102, blue: 0.102) // 墨黑 #1A1A1A
                }
        }
        .configurationDisplayName("今日指引")
        .description("日主·命宮與今日一句 — 輕觸打開每日。")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

// MARK: - Timeline

struct DailyGuidanceEntry: TimelineEntry {
    let date: Date
    let face: WidgetDailyBridge.Face
}

struct DailyGuidanceTimelineProvider: TimelineProvider {
    private let store = WidgetDailyStore()

    func placeholder(in context: Context) -> DailyGuidanceEntry {
        let payload = WidgetDailyPayload(
            calendarDay: WidgetDailyStore.calendarDay(for: .now),
            identity: "壬水 · 紫微天府",
            oneLiner: "今天先安頓自己，再靠近別人。",
            yiJiHeadline: "今日可選 · 安靜待在一起",
            scoreCategories: [
                .init(id: "career", title: "事業", score: 72),
                .init(id: "love", title: "感情", score: 68),
                .init(id: "energy", title: "體力", score: 64),
                .init(id: "mood", title: "心情", score: 70),
            ],
            isPremium: true,
            publishedAt: ISO8601DateFormatter().string(from: .now),
            glanceMode: .todayLine
        )
        return DailyGuidanceEntry(
            date: .now,
            face: WidgetDailyBridge.resolveFace(payload: payload, on: .now)
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyGuidanceEntry) -> Void) {
        completion(makeEntry(for: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyGuidanceEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        // NS-110 — at least now + next local midnight so rollover needs no app open.
        let dates = WidgetDailyBridge.timelineDates(from: now, calendar: calendar)
        let entries = dates.map { makeEntry(for: $0) }
        let reloadAt = WidgetDailyBridge.nextPostMidnightReload(after: now, calendar: calendar)
        completion(Timeline(entries: entries, policy: .after(reloadAt)))
    }

    private func makeEntry(for date: Date) -> DailyGuidanceEntry {
        let payload = store.load()
        let mode = payload?.glanceMode ?? WidgetGlanceModeSettings.load()
        let face = WidgetDailyBridge.resolveFace(
            payload: payload,
            on: date,
            glanceMode: mode
        )
        return DailyGuidanceEntry(date: date, face: face)
    }
}

// MARK: - Views

struct DailyGuidanceWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DailyGuidanceEntry

    var body: some View {
        Group {
            switch entry.face.kind {
            case .waiting:
                waitingFace(entry.face)
            case .identityOnly:
                identityFace(entry.face)
            case .paused, .readComplete, .fresh:
                if family == .systemMedium, let payload = entry.face.payload {
                    mediumFace(payload, face: entry.face)
                } else {
                    smallFace(entry.face)
                }
            }
        }
        // NS-110 / NS-125 — mode does not change routing; still day-bound Daily.
        .widgetURL(WidgetDeepLink.dailyURL(calendarDay: entry.face.calendarDay))
    }

    private func waitingFace(_ face: WidgetDailyBridge.Face) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(WidgetDailyCopy.brandZh)
                .font(.system(size: 13, weight: .semibold, design: .serif))
                .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216)) // gold
            Text(face.identity)
                .font(.system(size: 12, weight: .medium, design: .serif))
                .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216).opacity(0.9))
                .lineLimit(1)
            Text(WidgetDailyCopy.waitingTitleZh)
                .font(.system(size: 18, weight: .medium, design: .serif))
                .foregroundStyle(Color(red: 0.961, green: 0.941, blue: 0.910)) // parchment
            Text(face.oneLiner)
                .font(.system(size: 13))
                .foregroundStyle(Color(red: 0.961, green: 0.941, blue: 0.910).opacity(0.75))
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// NS-125 — identity-only: 日主·命宮 + optional date; no guidance / scores / 宜忌.
    private func identityFace(_ face: WidgetDailyBridge.Face) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(WidgetDailyCopy.brandZh)
                .font(.system(size: 13, weight: .semibold, design: .serif))
                .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216))
            Text(face.identity)
                .font(.system(size: family == .systemMedium ? 22 : 18, weight: .medium, design: .serif))
                .foregroundStyle(Color(red: 0.961, green: 0.941, blue: 0.910))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if !face.oneLiner.isEmpty {
                Text(face.oneLiner)
                    .font(.system(size: 12, weight: .regular, design: .serif))
                    .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216).opacity(0.85))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func smallFace(_ face: WidgetDailyBridge.Face) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if face.kind == .paused {
                Text(WidgetDailyCopy.pausedBadgeZh)
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216))
                    .lineLimit(1)
            } else if face.kind == .readComplete {
                Text(WidgetDailyCopy.readCompleteBadgeZh)
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216))
                    .lineLimit(1)
            }
            Text(face.identity)
                .font(.system(size: 12, weight: .medium, design: .serif))
                .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216))
                .lineLimit(1)
            Text(face.oneLiner)
                .font(.system(size: 15, weight: .regular, design: .serif))
                .foregroundStyle(Color(red: 0.961, green: 0.941, blue: 0.910))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func mediumFace(_ payload: WidgetDailyPayload, face: WidgetDailyBridge.Face) -> some View {
        // Score strip only on fresh 「今日一句」 / readPrefer teaser — never identity / complete.
        let showScores = face.kind == .fresh
            && face.glanceMode != .identity
            && WidgetScorePolicy.showsScoreStrip(
                isPremium: payload.isPremium,
                categories: payload.scoreCategories
            )
        let scores = WidgetScorePolicy.visibleCategories(
            from: payload.scoreCategories,
            isPremium: payload.isPremium
        )
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(badgeTitle(for: face.kind))
                    .font(.system(size: 13, weight: .semibold, design: .serif))
                    .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216))
                Spacer()
                Text(face.identity)
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216).opacity(0.9))
                    .lineLimit(1)
            }
            Text(face.oneLiner)
                .font(.system(size: 17, weight: .regular, design: .serif))
                .foregroundStyle(Color(red: 0.961, green: 0.941, blue: 0.910))
                .lineLimit(2)
            if showScores {
                HStack(spacing: 12) {
                    ForEach(scores) { cat in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(cat.title)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216).opacity(0.85))
                            Text("\(cat.score)")
                                .font(.system(size: 16, weight: .medium, design: .serif))
                                .foregroundStyle(Color(red: 0.769, green: 0.118, blue: 0.227)) // 硃紅
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func badgeTitle(for kind: WidgetDailyBridge.FaceKind) -> String {
        switch kind {
        case .paused: return WidgetDailyCopy.pausedBadgeZh
        case .readComplete: return WidgetDailyCopy.readCompleteBadgeZh
        case .fresh, .waiting, .identityOnly: return WidgetDailyCopy.brandZh
        }
    }
}
