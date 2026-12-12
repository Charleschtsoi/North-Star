import SwiftUI
import SwiftData

/// Edit birth fields for an existing saved chart, then regenerate (NS-37).
struct BirthDataEditorView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var preferences: AppPreferencesStore
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var profile: LocalUserProfile
    let onSaved: (LocalUserProfile) -> Void

    @State private var displayName: String = ""
    @State private var relationshipLabel: String = "自己"
    @State private var gender: String = "female"
    @State private var birthYear: Int = 1990
    @State private var birthMonth: Int = 1
    @State private var birthDay: Int = 1
    @State private var birthHour: Int = 12
    @State private var birthMinute: Int = 0
    @State private var city: BirthCity = .unknown
    @State private var placePrecision: BirthPlacePrecisionKind = .unknown
    @State private var isSaving = false

    private let relationshipPresets = ["自己", "母親", "父親", "伴侶", "朋友", "家人"]

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        labeled(preferences.text(zh: "稱呼", en: "Name")) {
                            TextField("", text: $displayName)
                                .textFieldStyle(.plain)
                                .padding(12)
                                .background(Color.northStarParchment.opacity(0.08))
                                .foregroundStyle(Color.northStarParchment)
                        }

                        labeled(preferences.text(zh: "關係", en: "Relationship")) {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(relationshipPresets, id: \.self) { label in
                                        Button {
                                            relationshipLabel = label
                                        } label: {
                                            Text(label)
                                                .font(NorthStarType.caption(12))
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 8)
                                                .overlay(
                                                    Rectangle()
                                                        .stroke(
                                                            relationshipLabel == label
                                                                ? Color.northStarGold
                                                                : Color.northStarGold.opacity(0.35),
                                                            lineWidth: 1
                                                        )
                                                )
                                                .foregroundStyle(Color.northStarParchment)
                                        }
                                    }
                                }
                            }
                        }

                        // NS-123 — same why-first 「排盤用」 framing as onboarding.
                        labeled(
                            preferences.text(
                                zh: OnboardingGenderWhy.titleZh,
                                en: OnboardingGenderWhy.titleEn
                            )
                        ) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(
                                    preferences.text(
                                        zh: OnboardingGenderWhy.whyZh,
                                        en: OnboardingGenderWhy.whyEn
                                    )
                                )
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityLabel(
                                    preferences.text(
                                        zh: OnboardingGenderWhy.whyZh,
                                        en: OnboardingGenderWhy.whyEn
                                    )
                                )
                                Picker("", selection: $gender) {
                                    Text(
                                        preferences.text(
                                            zh: OnboardingGenderWhy.femaleLabelZh,
                                            en: OnboardingGenderWhy.femaleLabelEn
                                        )
                                    ).tag("female")
                                    Text(
                                        preferences.text(
                                            zh: OnboardingGenderWhy.maleLabelZh,
                                            en: OnboardingGenderWhy.maleLabelEn
                                        )
                                    ).tag("male")
                                }
                                .pickerStyle(.segmented)
                            }
                        }

                        labeled(preferences.text(zh: "出生日期", en: "Birth date")) {
                            VStack(alignment: .leading, spacing: 8) {
                                Stepper("\(preferences.text(zh: "年", en: "Y")) \(birthYear)", value: $birthYear, in: 1900...2100)
                                Stepper("\(preferences.text(zh: "月", en: "M")) \(birthMonth)", value: $birthMonth, in: 1...12)
                                Stepper("\(preferences.text(zh: "日", en: "D")) \(birthDay)", value: $birthDay, in: 1...31)
                            }
                            .foregroundStyle(Color.northStarParchment)
                        }

                        labeled(preferences.text(zh: "出生時間", en: "Birth time")) {
                            VStack(alignment: .leading, spacing: 8) {
                                Stepper("\(preferences.text(zh: "時", en: "H")) \(birthHour)", value: $birthHour, in: 0...23)
                                Stepper("\(preferences.text(zh: "分", en: "M")) \(birthMinute)", value: $birthMinute, in: 0...59)
                            }
                            .foregroundStyle(Color.northStarParchment)
                        }

                        labeled(
                            preferences.text(
                                zh: OnboardingCityWhy.titleZh,
                                en: OnboardingCityWhy.titleEn
                            )
                        ) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(
                                    preferences.text(
                                        zh: OnboardingCityWhy.whyZh,
                                        en: OnboardingCityWhy.whyEn
                                    )
                                )
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                                .fixedSize(horizontal: false, vertical: true)

                                Picker("", selection: $city) {
                                    Text(BirthCity.unknown.nameZh).tag(BirthCity.unknown)
                                    ForEach(BirthCity.presets) { item in
                                        Text(item.nameZh).tag(item)
                                    }
                                }
                                .pickerStyle(.menu)
                                .tint(Color.northStarGold)
                                .onChange(of: city) { _, newValue in
                                    placePrecision = newValue.isUnknown ? .unknown : .exact
                                }

                                if BirthPlaceHonestyPolicy.requiresHonesty(placePrecision) {
                                    Text(
                                        preferences.text(
                                            zh: BirthPlaceHonestyCopy.noteZh,
                                            en: BirthPlaceHonestyCopy.noteEn
                                        )
                                    )
                                    .font(NorthStarType.caption(11))
                                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                                }
                            }
                        }

                        Button {
                            Task { await save() }
                        } label: {
                            Text(
                                isSaving
                                    ? preferences.text(zh: "儲存中…", en: "Saving…")
                                    : preferences.text(zh: "儲存並重排盤", en: "Save & regenerate")
                            )
                        }
                        .buttonStyle(NorthStarPrimaryButtonStyle())
                        .disabled(isSaving)
                    }
                    .padding(22)
                }
            }
            .navigationTitle(preferences.text(zh: "編輯出生資料", en: "Edit birth data"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(preferences.text(zh: "取消", en: "Cancel")) { dismiss() }
                        .foregroundStyle(Color.northStarGold)
                }
            }
            .preferredColorScheme(preferences.appearance.colorScheme)
            .onAppear(perform: hydrate)
        }
    }

    private func labeled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
            content()
        }
    }

    private func hydrate() {
        displayName = profile.displayName
        relationshipLabel = profile.relationshipLabel.isEmpty ? "自己" : profile.relationshipLabel
        gender = profile.gender
        birthYear = profile.birthYear
        birthMonth = profile.birthMonth
        birthDay = profile.birthDay
        birthHour = profile.birthHour
        birthMinute = profile.birthMinute
        placePrecision = BirthPlaceHonestyPolicy.kind(from: profile.birthPlacePrecision)
        if profile.cityId == BirthCity.unknown.id || placePrecision == .unknown {
            city = .unknown
            placePrecision = .unknown
        } else {
            city = BirthCity.presets.first(where: { $0.id == profile.cityId }) ?? .unknown
            if city.isUnknown { placePrecision = .unknown }
        }
    }

    @MainActor
    private func save() async {
        isSaving = true
        defer { isSaving = false }

        profile.displayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.relationshipLabel = relationshipLabel
        profile.gender = gender
        profile.birthYear = birthYear
        profile.birthMonth = birthMonth
        profile.birthDay = birthDay
        profile.birthHour = birthHour
        profile.birthMinute = birthMinute
        profile.apply(city: city, placePrecision: placePrecision)
        try? modelContext.save()

        await environment.applyBirthDataChange(on: profile)
        onSaved(profile)
        dismiss()
    }
}
