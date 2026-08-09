import SwiftUI
import SwiftData

/// Offline morning ritual home (NS-60 / NS-32 slice).
struct DailyHomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Query private var profiles: [LocalUserProfile]

    @State private var checkedIn = DailyCheckInStore.hasCheckedIn()
    @State private var streak = DailyCheckInStore.streak
    @State private var appear = false

    private var profile: LocalUserProfile? { profiles.first }

    var body: some View {
        NavigationStack {
            ZStack {
                background
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        brandBlock
                        if let profile {
                            let guidance = DailyGuidanceLibrary.guidance(profile: profile)
                            guidanceBlock(guidance, profile: profile)
                            checkInBlock
                            offlineNote
                        }
                    }
                    .padding(24)
                    .padding(.bottom, 40)
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                checkedIn = DailyCheckInStore.hasCheckedIn()
                streak = DailyCheckInStore.streak
                withAnimation(.easeOut(duration: 0.7)) { appear = true }
            }
        }
    }

    private var background: some View {
        ZStack {
            Color.beichenInk.ignoresSafeArea()
            RadialGradient(
                colors: [
                    Color.beichenCinnabar.opacity(0.18),
                    Color.clear,
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
    }

    private var brandBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("北辰")
                .font(.system(size: 44, weight: .semibold, design: .serif))
                .foregroundStyle(Color.beichenParchment)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 8)
            Text(todayLabel)
                .font(.subheadline)
                .foregroundStyle(Color.beichenGold.opacity(0.9))
        }
    }

    private func guidanceBlock(_ guidance: DailyGuidance, profile: LocalUserProfile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(identityLine(for: profile))
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.beichenGold)

            Text(guidance.headline)
                .font(.system(size: 30, weight: .semibold, design: .serif))
                .foregroundStyle(Color.beichenParchment)
                .opacity(appear ? 1 : 0)

            Text(guidance.body)
                .font(.body)
                .foregroundStyle(Color.beichenParchment.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)

            Text("今日焦點 · \(guidance.focus)")
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color.beichenGold.opacity(0.85))
        }
    }

    private var checkInBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: checkIn) {
                Text(checkedIn ? "今日已對齊" : "完成今日對齊")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.beichenCinnabar)
            .disabled(checkedIn)
            .opacity(appear ? 1 : 0)

            if streak > 0 {
                Text(checkedIn ? "連續 \(streak) 天回來看看自己" : "上次連續 \(streak) 天")
                    .font(.caption)
                    .foregroundStyle(Color.beichenGold.opacity(0.8))
            }
        }
    }

    private var offlineNote: some View {
        Text(environment.apiReachable
             ? "連線中：可同步完整雙盤。"
             : "離線模式：今日指引可先用；完整排盤待連線後同步。")
            .font(.caption2)
            .foregroundStyle(Color.beichenParchment.opacity(0.55))
    }

    private var todayLabel: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_Hant_HK")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: .now)
    }

    private func identityLine(for profile: LocalUserProfile) -> String {
        if let chart = environment.chart {
            return chart.identity.summary
        }
        let name = profile.displayName.isEmpty ? "旅人" : profile.displayName
        return "\(name) · \(profile.cityNameZh) · \(profile.birthYear)/\(profile.birthMonth)/\(profile.birthDay)"
    }

    private func checkIn() {
        streak = DailyCheckInStore.checkIn()
        withAnimation(.easeInOut(duration: 0.25)) {
            checkedIn = true
        }
    }
}
