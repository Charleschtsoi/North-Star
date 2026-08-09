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
                Color.beichenInk.ignoresSafeArea()
                List {
                    if let profile {
                        Section {
                            LabeledContent("稱呼", value: profile.displayName.isEmpty ? "—" : profile.displayName)
                            LabeledContent("出生", value: "\(profile.birthYear)/\(profile.birthMonth)/\(profile.birthDay) \(String(format: "%02d:%02d", profile.birthHour, profile.birthMinute))")
                            LabeledContent("城市", value: profile.cityNameZh)
                            LabeledContent("性別", value: profile.gender == "male" ? "男" : "女")
                        } header: {
                            Text("出生資料")
                        }

                        Section {
                            Toggle("每日早上提醒（本地）", isOn: $remindersOn)
                                .tint(Color.beichenCinnabar)
                                .onChange(of: remindersOn) { _, on in
                                    Task { await updateReminders(on, profile: profile) }
                                }
                            Text("預設每天 08:00 本地通知，無需伺服器。")
                                .font(.caption)
                                .foregroundStyle(Color.beichenGold.opacity(0.8))
                        } header: {
                            Text("習慣")
                        }

                        Section {
                            Button("同步完整雙盤") {
                                Task { await syncChart(profile) }
                            }
                            .disabled(environment.isGeneratingChart)
                            LabeledContent("API", value: environment.apiBaseURL.host ?? environment.apiBaseURL.absoluteString)
                            LabeledContent("狀態", value: environment.apiReachable ? "可連線" : "離線／不可達")
                            if let statusMessage {
                                Text(statusMessage)
                                    .font(.caption)
                                    .foregroundStyle(Color.beichenCinnabar)
                            }
                        } header: {
                            Text("連線")
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .foregroundStyle(Color.beichenParchment)
            }
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.beichenInk, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .task {
                await environment.refreshHealth()
            }
        }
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
                statusMessage = "請在系統設定允許北辰傳送通知"
            }
        } else {
            DailyReminderScheduler.disable()
            statusMessage = "已關閉每日提醒"
        }
    }

    @MainActor
    private func syncChart(_ profile: LocalUserProfile) async {
        statusMessage = nil
        let ok = await environment.generateChart(for: profile)
        statusMessage = ok ? "雙盤已同步" : (environment.chartError ?? "同步失敗")
    }
}
