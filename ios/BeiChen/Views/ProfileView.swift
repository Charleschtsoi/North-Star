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
                InkWashBackground(accent: .beichenGold)
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        Text("我的")
                            .font(BeiChenType.display(34))
                            .foregroundStyle(Color.beichenParchment)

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
                                            .font(BeiChenType.body(16, weight: .medium))
                                            .foregroundStyle(Color.beichenParchment)
                                        Text("本地 08:00 · 無需伺服器")
                                            .font(BeiChenType.caption(12))
                                            .foregroundStyle(Color.beichenGold.opacity(0.75))
                                    }
                                }
                                .tint(Color.beichenCinnabar)
                                .onChange(of: remindersOn) { _, on in
                                    Task { await updateReminders(on, profile: profile) }
                                }
                            }

                            section("連線") {
                                Button {
                                    Task { await syncChart(profile) }
                                } label: {
                                    Text(environment.isGeneratingChart ? "同步中…" : "同步完整雙盤")
                                }
                                .buttonStyle(BeiChenPrimaryButtonStyle())
                                .disabled(environment.isGeneratingChart)

                                row("環境", environment.stage.rawValue.uppercased())
                                row("API", environment.apiBaseURL.host ?? "—")
                                row("雙盤", environment.chartSyncLabel)
                                row("狀態", environment.apiReachable ? "可連線" : "離線")
                                if let statusMessage {
                                    Text(statusMessage)
                                        .font(BeiChenType.caption(12))
                                        .foregroundStyle(Color.beichenCinnabar)
                                }
                            }
                        }

                        Text("你的出生資料只用於排盤與八字生活建議，不會出售或提供給第三方作行銷用途。")
                            .font(BeiChenType.caption(11))
                            .foregroundStyle(Color.beichenParchment.opacity(0.4))
                            .lineSpacing(3)
                            .padding(.top, 8)

                        Text("人格洞察與生活節奏指引 · 非占卜服務")
                            .font(BeiChenType.caption(11))
                            .foregroundStyle(Color.beichenParchment.opacity(0.35))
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
                .font(BeiChenType.caption(12))
                .foregroundStyle(Color.beichenGold)
                .tracking(3)
            content()
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(BeiChenType.body(14))
                .foregroundStyle(Color.beichenParchment.opacity(0.55))
            Spacer()
            Text(value)
                .font(BeiChenType.body(14, weight: .medium))
                .foregroundStyle(Color.beichenParchment)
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
        statusMessage = ok ? "雙盤已同步" : (environment.chartError ?? "同步失敗——可先用每日指引")
    }
}
