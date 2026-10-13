import SwiftUI
import SwiftData

/// Co-Star-style daily surface × 水墨 — unified 八字流日 + 紫微流日 (NS-32).
struct DailyHomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @EnvironmentObject private var navigation: AppNavigationStore
    @EnvironmentObject private var preferences: AppPreferencesStore
    @Query private var profiles: [LocalUserProfile]

    @State private var checkedIn = DailyCheckInStore.hasCheckedIn()
    @State private var streak = DailyCheckInStore.streak
    @State private var selectedCategory = 0
    @State private var appear = false
    @StateObject private var shareServiceHolder = ShareServiceHolder()

    private var profile: LocalUserProfile? { activeProfileStore.resolve(from: profiles) }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground()
                if let profile {
                    let guidance = DailyGuidanceLibrary.guidance(
                        profile: profile,
                        cachedChart: environment.chart
                    )
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 0) {
                            topBar(profile, guidance: guidance)
                            // NS-63 — reusable 日主·命宮 daypart greeting (Daily surface).
                            IdentityGreetingView(
                                model: IdentityGreetingModel.resolve(
                                    identity: dualIdentity(for: profile)
                                ),
                                animateOnAppear: false
                            )
                            .padding(.top, 18)
                            .opacity(appear ? 1 : 0)
                            .offset(y: appear ? 0 : 6)
                            .accessibilityIdentifier("identityGreeting.surface.daily")
                            hero(guidance)
                                .padding(.top, 28)
                            ziweiTransit(guidance)
                                .padding(.top, 24)
                            // NS-64 — finite 「今日一識」 micro-lesson (干支 / 流日星).
                            dailyLessonSection(guidance)
                                .padding(.top, 28)
                            // NS-66 — optional evening wind-down (Profile toggle, default OFF).
                            if PushCadenceSettings.eveningWindDownEnabled {
                                eveningWindDownSection(guidance, profile: profile)
                                    .padding(.top, 28)
                            }
                            categoryPager(guidance)
                                .padding(.top, 36)
                            yiJi(guidance)
                                .padding(.top, 32)
                            shareSection(profile, guidance: guidance)
                                .padding(.top, 28)
                            checkIn(guidance)
                                .padding(.top, 36)
                                .padding(.bottom, 48)
                        }
                        .padding(.horizontal, 22)
                        .padding(.top, 12)
                    }
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                shareServiceHolder.bind(apiClient: environment.apiClient)
                checkedIn = DailyCheckInStore.hasCheckedIn()
                streak = DailyCheckInStore.streak
                // NS-50 — daily habit open (D7 / DAU retention signal).
                AnalyticsService.shared.trackDailyOpen(source: "tab")
                // NS-65 — persist local day of daily_open for quiet-period detection.
                WelcomeBackPolicy.recordDailyOpen()
                if let profile, profile.cachedNatalJSON == nil,
                   let natal = NatalBaZiCaster.cast(from: profile) {
                    NatalBaZiCaster.persist(natal, onto: profile)
                }
                // NS-62 — publish App Group payload after daily surface resolves (post-batch).
                if let profile {
                    let guidance = DailyGuidanceLibrary.guidance(
                        profile: profile,
                        cachedChart: environment.chart
                    )
                    WidgetDailyPublisher.publish(
                        guidance: guidance,
                        identity: identityChip(profile, guidance: guidance),
                        isPremium: environment.entitlementStore.isPremium
                    )
                }
                withAnimation(.easeOut(duration: 0.85)) { appear = true }
            }
        }
    }

    private func topBar(_ profile: LocalUserProfile, guidance: DailyGuidance) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Brand.appName)
                    .font(NorthStarType.display(34))
                    .foregroundStyle(Color.northStarParchment)
                Text(todayLabel)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .tracking(1.2)
            }
            Spacer()
            Text(identityChip(profile, guidance: guidance))
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold)
                .multilineTextAlignment(.trailing)
                .opacity(appear ? 1 : 0)
        }
    }

    private func hero(_ guidance: DailyGuidance) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            if let dm = guidance.dayMasterLabelZh, let dayPillar = guidance.dayPillarLabel {
                Text("\(dm)  ·  流日\(dayPillar)")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                    .tracking(1.2)
                    .opacity(appear ? 1 : 0)
            }

            Text(guidance.headline)
                .font(NorthStarType.display(36))
                .foregroundStyle(Color.northStarParchment)
                .lineSpacing(6)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 16)

            Text(guidance.body)
                .font(NorthStarType.body(17))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)

            Text("今日焦點  ·  \(guidance.focus)")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarCinnabar)
                .tracking(1.5)
                .opacity(appear ? 1 : 0)
        }
    }

    /// NS-64 — one curiosity-loop lesson tied to today's 干支 or 流日 star.
    private func dailyLessonSection(_ guidance: DailyGuidance) -> some View {
        let lesson = DailyLessonLibrary.resolve(
            dayPillarLabel: guidance.dayPillarLabel,
            liuriMajorStars: liuriMajorStars(dayPillarLabel: guidance.dayPillarLabel)
        )
        return DailyLessonCard(
            lesson: lesson,
            language: preferences.language,
            onOpen: {
                AnalyticsService.shared.trackDailyLessonOpen(
                    lessonId: lesson.id,
                    kind: lesson.kind.rawValue,
                    term: lesson.termZh
                )
            },
            onComplete: {
                AnalyticsService.shared.trackDailyLessonComplete(
                    lessonId: lesson.id,
                    kind: lesson.kind.rawValue,
                    term: lesson.termZh
                )
            },
            onLearnMore: {
                // Secondary path → Explore 命理學堂 (NS-47 glossary stub / academy).
                navigation.selectedTab = .explore
            }
        )
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .accessibilityIdentifier("dailyLesson.surface.daily")
    }

    /// NS-66 — evening reflection card when Profile 「晚間收心」 is on.
    private func eveningWindDownSection(_ guidance: DailyGuidance, profile: LocalUserProfile) -> some View {
        let content = EveningWindDownLibrary.resolve(guidance: guidance)
        return EveningWindDownCard(
            content: content,
            language: preferences.language,
            profileId: profile.id,
            onShown: {
                AnalyticsService.shared.trackEveningWindDownShown(dayKey: content.dayKey)
            },
            onJournalSaved: {
                AnalyticsService.shared.trackEveningJournalSaved(dayKey: content.dayKey)
            }
        )
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .accessibilityIdentifier("eveningWindDown.surface.daily")
    }

    /// Major stars sitting in today's 流日 palace (for star-anchored lessons).
    private func liuriMajorStars(dayPillarLabel: String?) -> [String] {
        guard let chart = environment.chart,
              let dayPillar = dayPillarLabel,
              dayPillar.count >= 2 else { return [] }
        let branchChar = String(dayPillar.suffix(1))
        let branches = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
        guard let branchIdx = branches.firstIndex(of: branchChar) else { return [] }
        guard let palaces = chart.ziwei?["palaces"] as? [[String: Any]] else { return [] }
        for palace in palaces {
            if let bi = palace["branch_index"] as? Int, bi == branchIdx {
                if let stars = palace["stars"] as? [[String: Any]] {
                    return stars.compactMap { star in
                        guard let name = star["name"] as? String else { return nil }
                        let cls = (star["class"] as? String) ?? (star["category"] as? String) ?? ""
                        if cls.contains("major") || cls.contains("主星") {
                            return name
                        }
                        // Fallback: known fourteen majors by name.
                        let majors = [
                            "紫微", "天機", "太陽", "武曲", "天同", "廉貞",
                            "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
                        ]
                        return majors.contains(name) ? name : nil
                    }
                }
            }
        }
        return []
    }

    /// 紫微流日 section — shows which natal palace today activates (NS-32 AC2).
    private func ziweiTransit(_ guidance: DailyGuidance) -> some View {
        Group {
            if let chart = environment.chart,
               let dayPillar = guidance.dayPillarLabel {
                let palaceName = liuriPalaceName(dayPillar: dayPillar, chart: chart)
                VStack(alignment: .leading, spacing: 8) {
                    Text("紫微流日")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.8))
                        .tracking(2)

                    Text("今日流日入\(palaceName)")
                        .font(NorthStarType.body(17))
                        .foregroundStyle(Color.northStarParchment.opacity(0.9))
                        .lineSpacing(4)
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 8)
            }
        }
    }

    private func liuriPalaceName(dayPillar: String, chart: DualChartResponse) -> String {
        guard dayPillar.count >= 2 else { return "命宮" }
        let branchChar = String(dayPillar.suffix(1))
        let branches = ["子","丑","寅","卯","辰","巳","午","未","申","酉","戌","亥"]
        guard let branchIdx = branches.firstIndex(of: branchChar) else { return "命宮" }
        if let palaces = chart.ziwei?["palaces"] as? [[String: Any]] {
            for palace in palaces {
                if let bi = palace["branch_index"] as? Int, bi == branchIdx {
                    return (palace["name"] as? String) ?? "命宮"
                }
            }
        }
        return "命宮"
    }

    private func categoryPager(_ guidance: DailyGuidance) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("今日四象")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.8))
                .tracking(2)

            TabView(selection: $selectedCategory) {
                ForEach(Array(guidance.categories.enumerated()), id: \.element.id) { index, cat in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(cat.title)
                                .font(NorthStarType.display(22))
                                .foregroundStyle(Color.northStarParchment)
                            Spacer()
                            Text("\(cat.score)")
                                .font(NorthStarType.display(40, weight: .medium))
                                .foregroundStyle(Color.northStarCinnabar)
                        }
                        Text(cat.line)
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.8))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
                    .overlay(
                        Rectangle()
                            .stroke(Color.northStarGold.opacity(0.22), lineWidth: 1)
                    )
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            .frame(height: 180)
        }
    }

    private func yiJi(_ guidance: DailyGuidance) -> some View {
        HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: 8) {
                Text("宜")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(3)
                ForEach(guidance.doList, id: \.self) { item in
                    Text(item)
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarParchment)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 8) {
                Text("忌")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarCinnabar.opacity(0.9))
                    .tracking(3)
                ForEach(guidance.dontList, id: \.self) { item in
                    Text(item)
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarParchment.opacity(0.85))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// NS-46 — shareable IG Stories card (dark 9:16 + native share sheet).
    private func shareSection(_ profile: LocalUserProfile, guidance: DailyGuidance) -> some View {
        let identity: String = {
            if let chart = environment.chart {
                return chart.identity.summary
            }
            return guidance.dayMasterLabelZh ?? ""
        }()
        return VStack(alignment: .leading, spacing: 10) {
            Text("分享今日")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.8))
                .tracking(2)
            if let service = shareServiceHolder.service {
                ShareCardPreviewButton(
                    service: service,
                    displayName: profile.displayName,
                    headline: guidance.headline,
                    bodyText: guidance.body,
                    identityLine: identity,
                    accessToken: environment.authSessionStore.bearerToken
                )
            }
            Text("只帶一句 · 不含出生資料")
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
        }
        .opacity(appear ? 1 : 0)
    }

    private func checkIn(_ guidance: DailyGuidance) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: performCheckIn) {
                Text(checkedIn ? "今日已讀" : "收下今天這一句")
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(checkedIn)
            .sensoryFeedback(.success, trigger: checkedIn)
            .opacity(appear ? 1 : 0)

            HStack {
                // NS-65 — soft presence only; omit streak chrome after a quiet return
                // (no red broken-streak UI; MVP omits loss messaging entirely).
                if streak > 0 && checkedIn && !isQuietReturnDay {
                    Text("你已經連續回來 \(streak) 天")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                        .accessibilityIdentifier("daily.checkIn.softStreak")
                }
                Spacer()
                Text(environment.chartSyncLabel)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.4))
            }
        }
    }

    private var todayLabel: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_Hant_HK")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: .now).uppercased()
    }

    private func identityChip(_ profile: LocalUserProfile, guidance: DailyGuidance) -> String {
        if let chart = environment.chart {
            return chart.identity.summary
        }
        if let dm = guidance.dayMasterLabelZh {
            let name = profile.displayName.isEmpty ? "你" : profile.displayName
            return "\(name) · \(dm)"
        }
        let name = profile.displayName.isEmpty ? "你" : profile.displayName
        return "\(name) · \(profile.cityNameZh)"
    }

    /// NS-63 — dual identity for the daypart greeting on Daily.
    private func dualIdentity(for profile: LocalUserProfile) -> DualIdentitySummary? {
        DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )
    }

    private func performCheckIn() {
        streak = DailyCheckInStore.checkIn()
        withAnimation(.easeInOut(duration: 0.28)) {
            checkedIn = true
        }
    }

    /// NS-65 — true when welcome-back was shown for today's return (omit streak line).
    private var isQuietReturnDay: Bool {
        WelcomeBackPolicy.shownForReturnDay() == WelcomeBackPolicy.dayKey()
    }
}

/// Holds ``ShareCardService`` so Daily can bind the live ``APIClient`` on appear.
@MainActor
private final class ShareServiceHolder: ObservableObject {
    @Published var service: ShareCardService?

    func bind(apiClient: APIClient) {
        if service == nil {
            service = ShareCardService(apiClient: apiClient)
        }
    }
}
