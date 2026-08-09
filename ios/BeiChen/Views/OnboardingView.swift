import SwiftUI
import SwiftData

/// Guided birth-data capture (NS-22 slice) → generates dual chart.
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
            Text("先留下出生資料，生成你的雙盤身份")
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
            if let err = environment.chartError {
                Text(err)
                    .font(.footnote)
                    .foregroundStyle(Color.beichenCinnabar)
                    .padding(.horizontal, 4)
            }
        }
        .padding(.horizontal, 12)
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
                    if environment.isGeneratingChart {
                        ProgressView().tint(Color.beichenParchment)
                    } else {
                        Text(step < 2 ? "繼續" : "生成雙盤")
                            .fontWeight(.semibold)
                    }
                }
                .frame(minWidth: 120)
                .padding(.vertical, 14)
                .padding(.horizontal, 18)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.beichenCinnabar)
            .disabled(environment.isGeneratingChart)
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
        let ok = await environment.generateChart(for: profile)
        guard ok else { return }
        profile.hasCompletedOnboarding = true
        modelContext.insert(profile)
        try? modelContext.save()
    }
}
