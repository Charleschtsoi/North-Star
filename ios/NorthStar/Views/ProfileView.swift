import SwiftUI
import SwiftData

struct ProfileView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Query private var profiles: [LocalUserProfile]
    @State private var remindersOn = DailyReminderScheduler.isEnabled
    @State private var statusMessage: String?

    private var profile: LocalUserProfile? { profiles.first }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        Text("我的")
                            .font(NorthStarType.display(34))
                            .foregroundStyle(Color.northStarParchment)

                        if let profile {
                            section("出生") {
                                row("稱呼", profile.displayName.isEmpty ? "—" : profile.displayName)
                                row("日期", "\(profile.birthYear).\(profile.birthMonth).\(profile.birthDay)")
                                row("時間", String(format: "%02d:%02d", profile.birthHour, profile.birthMinute))
                                row("城市", profile.cityNameZh)
                                row("性別", profile.gender == "male" ? "男" : "女")
                                if let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart) {
                                    row("日主", natal.dayMasterLabelZh)
                                    row("四柱", "\(natal.yearLabel) \(natal.monthLabel) \(natal.dayLabel) \(natal.hourLabel)")
                                }
                            }

                            section("習慣") {
                                Toggle(isOn: $remindersOn) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("每日早上提醒")
                                            .font(NorthStarType.body(16, weight: .medium))
                                            .foregroundStyle(Color.northStarParchment)
                                        Text("本地 08:00 · 無需伺服器")
                                            .font(NorthStarType.caption(12))
                                            .foregroundStyle(Color.northStarGold.opacity(0.75))
                                    }
                                }
                                .tint(Color.northStarCinnabar)
                                .onChange(of: remindersOn) { _, on in
                                    Task { await updateReminders(on, profile: profile) }
                                }
                            }

                            section("帳號") {
                                if environment.authSessionStore.isSignedIn {
                                    let user = environment.authSessionStore.session?.user
                                    row("登入", user?.displayName ?? user?.email ?? "Apple")
                                    Button {
                                        Task { await environment.logout() }
                                    } label: {
                                        Text("登出")
                                    }
                                    .buttonStyle(NorthStarPrimaryButtonStyle())
                                } else {
                                    NavigationLink {
                                        SignInView()
                                    } label: {
                                        Text("使用 Apple 登入")
                                            .font(NorthStarType.body(16, weight: .medium))
                                            .foregroundStyle(Color.northStarParchment)
                                    }
                                }
                            }

                            section("連線") {
                                Button {
                                    Task { await syncChart(profile) }
                                } label: {
                                    Text(environment.isGeneratingChart ? "同步中…" : "同步完整雙盤")
                                }
                                .buttonStyle(NorthStarPrimaryButtonStyle())
                                .disabled(environment.isGeneratingChart)

                                row("環境", environment.stage.rawValue.uppercased())
                                row("API", environment.apiBaseURL.host ?? "—")
                                row("雙盤", environment.chartSyncLabel)
                                row("狀態", environment.apiReachable ? "可連線" : "離線")
                                if let statusMessage {
                                    Text(statusMessage)
                                        .font(NorthStarType.caption(12))
                                        .foregroundStyle(Color.northStarCinnabar)
                                }
                            }
                        }

                        Text(Brand.privacyPromiseZh)
                            .font(NorthStarType.caption(11))
                            .foregroundStyle(Color.northStarParchment.opacity(0.4))
                            .lineSpacing(3)
                            .padding(.top, 8)

                        Text(Brand.wellnessFooterZh)
                            .font(NorthStarType.caption(11))
                            .foregroundStyle(Color.northStarParchment.opacity(0.35))
                    }
                    .padding(22)
                    .padding(.bottom, 40)
                }
            }
            .navigationBarHidden(true)
            .task { await environment.refreshHealth() }
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
            content()
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))
            Spacer()
            Text(value)
                .font(NorthStarType.body(14, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 4)
    }

    @MainActor
    private func updateReminders(_ on: Bool, profile: LocalUserProfile) async {
        if on {
            let granted = await DailyReminderScheduler.requestAuthorization()
            if granted {
                DailyReminderScheduler.isEnabled = true
                await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
                statusMessage = "已開啟每日 08:00 提醒"
            } else {
                remindersOn = false
                DailyReminderScheduler.disable()
                statusMessage = "請在系統設定允許通知"
            }
        } else {
            DailyReminderScheduler.disable()
            statusMessage = "已關閉提醒"
        }
    }

    @MainActor
    private func syncChart(_ profile: LocalUserProfile) async {
        statusMessage = nil
        let ok = await environment.generateChart(for: profile)
        statusMessage = ok ? "雙盤已同步" : (environment.chartError ?? "同步失敗，可先看每日指引")
    }
}
