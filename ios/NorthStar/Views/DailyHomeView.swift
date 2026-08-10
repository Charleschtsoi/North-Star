import SwiftUI
import SwiftData

/// Co-Star-style daily surface × 水墨 (NS-32 / NS-60).
struct DailyHomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Query private var profiles: [LocalUserProfile]

    @State private var checkedIn = DailyCheckInStore.hasCheckedIn()
    @State private var streak = DailyCheckInStore.streak
    @State private var selectedCategory = 0
    @State private var appear = false

    private var profile: LocalUserProfile? { profiles.first }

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
                            hero(guidance)
                                .padding(.top, 28)
                            categoryPager(guidance)
                                .padding(.top, 36)
                            yiJi(guidance)
                                .padding(.top, 32)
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
                checkedIn = DailyCheckInStore.hasCheckedIn()
                streak = DailyCheckInStore.streak
                if let profile, profile.cachedNatalJSON == nil,
                   let natal = NatalBaZiCaster.cast(from: profile) {
                    NatalBaZiCaster.persist(natal, onto: profile)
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

    private func checkIn(_ guidance: DailyGuidance) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: performCheckIn) {
                Text(checkedIn ? "今日已讀" : "收下今日指引")
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(checkedIn)
            .sensoryFeedback(.success, trigger: checkedIn)
            .opacity(appear ? 1 : 0)

            HStack {
                if streak > 0 {
                    Text(checkedIn ? "連續 \(streak) 天回來對齊自己" : "連續紀錄 \(streak) 天")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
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
            let name = profile.displayName.isEmpty ? "旅人" : profile.displayName
            return "\(name) · \(dm)"
        }
        let name = profile.displayName.isEmpty ? "旅人" : profile.displayName
        return "\(name) · \(profile.cityNameZh)"
    }

    private func performCheckIn() {
        streak = DailyCheckInStore.checkIn()
        withAnimation(.easeInOut(duration: 0.28)) {
            checkedIn = true
        }
    }
}
