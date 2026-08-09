import SwiftUI
import SwiftData

/// Guided birth-data capture — works fully offline; chart sync is optional.
struct OnboardingView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.modelContext) private var modelContext

    @State private var displayName = ""
    @State private var gender = "female"
    @State private var birthDate = Calendar.current.date(from: DateComponents(year: 1990, month: 5, day: 15)) ?? .now
    @State private var birthHour = 12
    @State private var birthMinute = 0
    @State private var city = BirthCity.default
    @State private var step = 0
    @State private var enableReminders = true
    @State private var isSaving = false

    var body: some View {
        ZStack {
            Color.beichenInk.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                header
                TabView(selection: $step) {
                    welcomeStep.tag(0)
                    birthStep.tag(1)
                    placeStep.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                footer
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("北辰")
                .font(.system(size: 40, weight: .semibold, design: .serif))
                .foregroundStyle(Color.beichenParchment)
            Text(step < 2 ? "先留下出生資料，建立你的每日節奏" : "無需連線也能開始；完整雙盤稍後可同步")
                .font(.subheadline)
                .foregroundStyle(Color.beichenGold.opacity(0.9))
        }
        .padding(.horizontal, 24)
        .padding(.top, 28)
        .padding(.bottom, 12)
    }

    private var welcomeStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            TextField("怎麼稱呼你？（可選）", text: $displayName)
                .textInputAutocapitalization(.never)
                .padding(14)
                .background(Color.beichenInkElevated)
                .foregroundStyle(Color.beichenParchment)
            Text("性別")
                .foregroundStyle(Color.beichenGold)
            Picker("性別", selection: $gender) {
                Text("女").tag("female")
                Text("男").tag("male")
            }
            .pickerStyle(.segmented)
            Spacer()
        }
        .padding(24)
    }

    private var birthStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("出生日期（西曆）")
                .foregroundStyle(Color.beichenGold)
            DatePicker(
                "出生日期",
                selection: $birthDate,
                in: dateRange,
                displayedComponents: .date
            )
            .datePickerStyle(.wheel)
            .labelsHidden()
            .colorScheme(.dark)

            Text("出生時間")
                .foregroundStyle(Color.beichenGold)
            HStack {
                Picker("時", selection: $birthHour) {
                    ForEach(0..<24, id: \.self) { Text("\($0) 時").tag($0) }
                }
                .pickerStyle(.wheel)
                Picker("分", selection: $birthMinute) {
                    ForEach(0..<60, id: \.self) { Text(String(format: "%02d 分", $0)).tag($0) }
                }
                .pickerStyle(.wheel)
            }
            .frame(height: 120)
            .colorScheme(.dark)
            Spacer()
        }
        .padding(24)
    }

    private var placeStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("出生城市")
                .foregroundStyle(Color.beichenGold)
                .padding(.horizontal, 12)
            List(BirthCity.presets) { item in
                Button {
                    city = item
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.nameZh)
                                .foregroundStyle(Color.beichenParchment)
                            Text(item.subtitle)
                                .font(.caption)
                                .foregroundStyle(Color.beichenGold.opacity(0.75))
                        }
                        Spacer()
                        if city.id == item.id {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.beichenCinnabar)
                        }
                    }
                }
                .listRowBackground(Color.beichenInkElevated)
            }
            .scrollContentBackground(.hidden)

            Toggle("每天早上提醒我回來看看", isOn: $enableReminders)
                .tint(Color.beichenCinnabar)
                .foregroundStyle(Color.beichenParchment)
                .padding(.horizontal, 16)
            Text("使用手機本地通知（預設 08:00），不需伺服器。")
                .font(.caption)
                .foregroundStyle(Color.beichenGold.opacity(0.75))
                .padding(.horizontal, 16)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button("上一步") { withAnimation { step -= 1 } }
                    .foregroundStyle(Color.beichenGold)
            }
            Spacer()
            Button(action: primaryAction) {
                Group {
                    if isSaving {
                        ProgressView().tint(Color.beichenParchment)
                    } else {
                        Text(step < 2 ? "繼續" : "開始使用")
                            .fontWeight(.semibold)
                    }
                }
                .frame(minWidth: 120)
                .padding(.vertical, 14)
                .padding(.horizontal, 18)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.beichenCinnabar)
            .disabled(isSaving)
        }
        .padding(24)
    }

    private var dateRange: ClosedRange<Date> {
        let cal = Calendar.current
        let start = cal.date(from: DateComponents(year: 1900, month: 1, day: 1))!
        let end = cal.date(from: DateComponents(year: 2100, month: 12, day: 31))!
        return start...end
    }

    private func primaryAction() {
        if step < 2 {
            withAnimation { step += 1 }
            return
        }
        Task { await finish() }
    }

    @MainActor
    private func finish() async {
        isSaving = true
        defer { isSaving = false }

        let parts = Calendar.current.dateComponents([.year, .month, .day], from: birthDate)
        let profile = LocalUserProfile(
            displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines),
            gender: gender,
            birthYear: parts.year ?? 1990,
            birthMonth: parts.month ?? 1,
            birthDay: parts.day ?? 1,
            birthHour: birthHour,
            birthMinute: birthMinute
        )
        profile.apply(city: city)
        profile.hasCompletedOnboarding = true
        modelContext.insert(profile)
        try? modelContext.save()

        if enableReminders {
            let granted = await DailyReminderScheduler.requestAuthorization()
            if granted {
                DailyReminderScheduler.isEnabled = true
                await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
            }
        }

        // Optional: sync dual chart if API happens to be up — never blocks entry.
        await environment.syncChartIfPossible(for: profile)
    }
}
