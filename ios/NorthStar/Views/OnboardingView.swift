import SwiftUI
import SwiftData

/// Co-Star sparse onboarding × 水墨 — one focus per screen, offline-complete.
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
    @State private var appear = false

    private let totalSteps = 5

    var body: some View {
        ZStack {
            InkWashBackground(accent: step == 0 ? .northStarGold : .northStarCinnabar)
            VStack(spacing: 0) {
                progress
                    .padding(.top, 16)
                    .opacity(step == 0 ? 0 : 1)
                Group {
                    switch step {
                    case 0: splashStep
                    case 1: nameGenderStep
                    case 2: birthDateStep
                    case 3: birthTimeStep
                    default: cityReminderStep
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 24)
                footer
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.0)) { appear = true }
        }
    }

    private var progress: some View {
        GeometryReader { geo in
            let t = CGFloat(max(step, 1)) / CGFloat(totalSteps - 1)
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.northStarParchment.opacity(0.08))
                Rectangle()
                    .fill(Color.northStarCinnabar)
                    .frame(width: geo.size.width * t)
                    .animation(.easeInOut(duration: 0.35), value: step)
            }
        }
        .frame(height: 2)
        .padding(.horizontal, 24)
    }

    private var splashStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Text(Brand.appName)
                .font(NorthStarType.display(64))
                .foregroundStyle(Color.northStarParchment)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 20)
            Text("八字 · 紫微")
                .font(NorthStarType.caption(14))
                .foregroundStyle(Color.northStarGold)
                .tracking(4)
                .opacity(appear ? 1 : 0)
            Text(Brand.taglineZh)
                .font(NorthStarType.body(18))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .lineSpacing(6)
                .padding(.top, 8)
                .opacity(appear ? 1 : 0)
            Text("每天一句，說給今天的自己聽。")
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarCinnabar)
                .padding(.top, 4)
            Spacer()
        }
    }

    private var nameGenderStep: some View {
        VStack(alignment: .leading, spacing: 28) {
            stepTitle("怎麼稱呼你？", subtitle: "可留空。我們會用「你」。")
            TextField("", text: $displayName, prompt: Text("名字或暱稱").foregroundStyle(Color.northStarParchment.opacity(0.35)))
                .font(NorthStarType.display(28, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .padding(.bottom, 8)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.northStarGold.opacity(0.35)).frame(height: 1)
                }

            Text("性別")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
            HStack(spacing: 16) {
                genderChoice("女", value: "female")
                genderChoice("男", value: "male")
            }
            Spacer()
        }
        .padding(.top, 36)
    }

    private var birthDateStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            stepTitle("你何時出生？", subtitle: "西曆。稍後可再微調時辰。")
            DatePicker(
                "出生日期",
                selection: $birthDate,
                in: dateRange,
                displayedComponents: .date
            )
            .datePickerStyle(.wheel)
            .labelsHidden()
            .colorScheme(.dark)
            .frame(maxWidth: .infinity)
            Spacer()
        }
        .padding(.top, 36)
    }

    private var birthTimeStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            stepTitle("幾點出生？", subtitle: "紫微對時辰敏感，盡量接近真實。")
            HStack {
                Picker("時", selection: $birthHour) {
                    ForEach(0..<24, id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.wheel)
                Text("時")
                    .foregroundStyle(Color.northStarGold)
                Picker("分", selection: $birthMinute) {
                    ForEach(0..<60, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
                }
                .pickerStyle(.wheel)
                Text("分")
                    .foregroundStyle(Color.northStarGold)
            }
            .frame(height: 160)
            .colorScheme(.dark)
            Text(shichenHint)
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.65))
            Spacer()
        }
        .padding(.top, 36)
    }

    private var cityReminderStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            stepTitle("在哪裡出生？", subtitle: "用於真太陽時。先選城市即可。")
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(BirthCity.presets) { item in
                        Button {
                            city = item
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.nameZh)
                                        .font(NorthStarType.body(17, weight: .medium))
                                        .foregroundStyle(Color.northStarParchment)
                                    Text(item.nameEn)
                                        .font(NorthStarType.caption(12))
                                        .foregroundStyle(Color.northStarGold.opacity(0.7))
                                }
                                Spacer()
                                if city.id == item.id {
                                    Circle()
                                        .fill(Color.northStarCinnabar)
                                        .frame(width: 8, height: 8)
                                }
                            }
                            .padding(.vertical, 14)
                        }
                        Rectangle().fill(Color.northStarParchment.opacity(0.08)).frame(height: 1)
                    }
                }
            }
            .frame(maxHeight: 220)

            Toggle(isOn: $enableReminders) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("每天早上提醒我")
                        .font(NorthStarType.body(16, weight: .medium))
                        .foregroundStyle(Color.northStarParchment)
                    Text("本地 08:00 通知 · 不需伺服器")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                }
            }
            .tint(Color.northStarCinnabar)
            .padding(.top, 8)

            Text("\(Brand.privacyPromiseZh)每日核心建議可在裝置上完成。")
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .lineSpacing(3)
                .padding(.top, 4)

            Spacer(minLength: 0)
        }
        .padding(.top, 28)
    }

    private var footer: some View {
        HStack(spacing: 16) {
            if step > 0 {
                Button("返回") {
                    withAnimation(.easeInOut(duration: 0.28)) { step -= 1 }
                }
                .font(NorthStarType.body(16, weight: .medium))
                .foregroundStyle(Color.northStarGold)
            }
            Spacer()
            Button(action: primaryAction) {
                Group {
                    if isSaving {
                        ProgressView().tint(Color.northStarParchment)
                    } else {
                        Text(step == 0 ? "開始" : (step >= totalSteps - 1 ? "進入 \(Brand.appName)" : "繼續"))
                    }
                }
                .frame(minWidth: 132)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(isSaving)
        }
        .padding(24)
    }

    private func stepTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(NorthStarType.display(32))
                .foregroundStyle(Color.northStarParchment)
            Text(subtitle)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.65))
        }
    }

    private func genderChoice(_ label: String, value: String) -> some View {
        Button {
            gender = value
        } label: {
            Text(label)
                .font(NorthStarType.display(22, weight: .medium))
                .foregroundStyle(gender == value ? Color.northStarParchment : Color.northStarParchment.opacity(0.4))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .overlay(
                    Rectangle()
                        .stroke(
                            gender == value ? Color.northStarCinnabar : Color.northStarParchment.opacity(0.15),
                            lineWidth: gender == value ? 1.5 : 1
                        )
                )
        }
    }

    private var shichenHint: String {
        let names = ["子", "丑", "丑", "寅", "寅", "卯", "卯", "辰", "辰", "巳", "巳", "午", "午", "未", "未", "申", "申", "酉", "酉", "戌", "戌", "亥", "亥", "子"]
        let branch = names[min(max(birthHour, 0), 23)]
        return "約對應 \(branch)時"
    }

    private var dateRange: ClosedRange<Date> {
        let cal = Calendar.current
        let start = cal.date(from: DateComponents(year: 1900, month: 1, day: 1))!
        let end = cal.date(from: DateComponents(year: 2100, month: 12, day: 31))!
        return start...end
    }

    private func primaryAction() {
        if step < totalSteps - 1 {
            withAnimation(.easeInOut(duration: 0.28)) { step += 1 }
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
        if let natal = NatalBaZiCaster.cast(from: profile) {
            NatalBaZiCaster.persist(natal, onto: profile)
        }
        modelContext.insert(profile)
        try? modelContext.save()

        if enableReminders {
            let granted = await DailyReminderScheduler.requestAuthorization()
            if granted {
                DailyReminderScheduler.isEnabled = true
                await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
            }
        }

        // Dual-chart sync is optional upgrade — never gates daily 八字 guidance (NS-76).
        await environment.syncChartIfPossible(for: profile)
    }
}
