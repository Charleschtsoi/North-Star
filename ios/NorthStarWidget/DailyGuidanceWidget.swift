import SwiftUI
import WidgetKit

/// Home / Lock Screen daily glance — identity + one-liner (NS-62).
///
/// Families: `systemSmall` (Home + Lock) and `systemMedium` (score strip when premium).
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
    let payload: WidgetDailyPayload?
    let isStale: Bool
}

struct DailyGuidanceTimelineProvider: TimelineProvider {
    private let store = WidgetDailyStore()

    func placeholder(in context: Context) -> DailyGuidanceEntry {
        DailyGuidanceEntry(
            date: .now,
            payload: WidgetDailyPayload(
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
                publishedAt: ISO8601DateFormatter().string(from: .now)
            ),
            isStale: false
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyGuidanceEntry) -> Void) {
        completion(makeEntry(for: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyGuidanceEntry>) -> Void) {
        let now = Date()
        let entry = makeEntry(for: now)
        // Reload at least once/day after local midnight (post daily-batch window).
        let calendar = Calendar.current
        let nextMidnight = calendar.nextDate(
            after: now,
            matching: DateComponents(hour: 0, minute: 5),
            matchingPolicy: .nextTime
        ) ?? now.addingTimeInterval(60 * 60 * 24)
        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }

    private func makeEntry(for date: Date) -> DailyGuidanceEntry {
        guard let payload = store.load() else {
            return DailyGuidanceEntry(date: date, payload: nil, isStale: true)
        }
        let stale = !WidgetDailyStore.isFresh(payload, on: date)
        return DailyGuidanceEntry(date: date, payload: payload, isStale: stale)
    }
}

// MARK: - Views

struct DailyGuidanceWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DailyGuidanceEntry

    var body: some View {
        Group {
            if entry.isStale || entry.payload == nil {
                staleFace
            } else if family == .systemMedium {
                mediumFace(entry.payload!)
            } else {
                smallFace(entry.payload!)
            }
        }
        .widgetURL(WidgetDeepLink.dailyURL)
    }

    private var staleFace: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(WidgetDailyCopy.brandZh)
                .font(.system(size: 13, weight: .semibold, design: .serif))
                .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216)) // gold
            Text(WidgetDailyCopy.staleTitleZh)
                .font(.system(size: 18, weight: .medium, design: .serif))
                .foregroundStyle(Color(red: 0.961, green: 0.941, blue: 0.910)) // parchment
            Text(WidgetDailyCopy.staleBodyZh)
                .font(.system(size: 13))
                .foregroundStyle(Color(red: 0.961, green: 0.941, blue: 0.910).opacity(0.75))
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func smallFace(_ payload: WidgetDailyPayload) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if payload.isPaused {
                Text(WidgetDailyCopy.pausedBadgeZh)
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216))
                    .lineLimit(1)
            }
            Text(payload.identity)
                .font(.system(size: 12, weight: .medium, design: .serif))
                .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216))
                .lineLimit(1)
            Text(payload.displayOneLiner)
                .font(.system(size: 15, weight: .regular, design: .serif))
                .foregroundStyle(Color(red: 0.961, green: 0.941, blue: 0.910))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func mediumFace(_ payload: WidgetDailyPayload) -> some View {
        let scores = WidgetScorePolicy.visibleCategories(
            from: payload.scoreCategories,
            isPremium: payload.isPremium
        )
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(payload.isPaused ? WidgetDailyCopy.pausedBadgeZh : WidgetDailyCopy.brandZh)
                    .font(.system(size: 13, weight: .semibold, design: .serif))
                    .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216))
                Spacer()
                Text(payload.identity)
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .foregroundStyle(Color(red: 0.831, green: 0.686, blue: 0.216).opacity(0.9))
                    .lineLimit(1)
            }
            Text(payload.displayOneLiner)
                .font(.system(size: 17, weight: .regular, design: .serif))
                .foregroundStyle(Color(red: 0.961, green: 0.941, blue: 0.910))
                .lineLimit(2)
            if !payload.isPaused,
               WidgetScorePolicy.showsScoreStrip(isPremium: payload.isPremium, categories: payload.scoreCategories) {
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
}
