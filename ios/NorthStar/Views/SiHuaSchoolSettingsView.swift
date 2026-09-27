import SwiftData
import SwiftUI

/// Profile → 四化派別 configuration (NS-48).
///
/// Choose 中州派 (default) / 三合派 / 自訂, edit custom stem→祿權科忌 map,
/// then regenerate the dual chart with the selected table.
struct SiHuaSchoolSettingsView: View {
    @EnvironmentObject private var preferences: AppPreferencesStore
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @Query(sort: \LocalUserProfile.createdAt) private var profiles: [LocalUserProfile]
    @Environment(\.dismiss) private var dismiss

    @State private var statusMessage: String?
    @State private var isSaving = false

    private var profile: LocalUserProfile? {
        activeProfileStore.resolve(from: profiles)
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("四化派別")
                        .font(NorthStarType.display(28))
                        .foregroundStyle(Color.northStarParchment)

                    Text("選擇生年四化（祿權科忌）所用派別。變更後會以新表重排紫微盤。")
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarGold.opacity(0.85))

                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(AppPreferencesStore.SihuaSchool.allCases) { school in
                            schoolRow(school)
                        }
                    }

                    if preferences.sihuaSchool == .custom {
                        customMappingSection
                    }

                    Button {
                        Task { await applyAndRegenerate() }
                    } label: {
                        Text(isSaving ? "套用中…" : "套用並重排盤")
                    }
                    .buttonStyle(NorthStarPrimaryButtonStyle())
                    .disabled(isSaving)
                    .accessibilityLabel("套用四化派別並重新排盤")

                    if let statusMessage {
                        Text(statusMessage)
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarCinnabar)
                    }
                }
                .padding(22)
            }
        }
        .navigationTitle("四化派別")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(preferences.appearance.colorScheme)
    }

    private func schoolRow(_ school: AppPreferencesStore.SihuaSchool) -> some View {
        Button {
            preferences.sihuaSchool = school
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: preferences.sihuaSchool == school
                      ? "largecircle.fill.circle"
                      : "circle")
                    .foregroundStyle(Color.northStarCinnabar)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(school.labelZh)
                            .font(NorthStarType.body(16, weight: .medium))
                            .foregroundStyle(Color.northStarParchment)
                        if school == .zhongzhou {
                            Text("預設")
                                .font(NorthStarType.caption(11))
                                .foregroundStyle(Color.northStarGold)
                        }
                    }
                    Text(school.detailZh)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                }
                Spacer()
            }
            .padding(.vertical, 10)
        }
        .accessibilityLabel(school.labelZh)
    }

    private var customMappingSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("自訂對照表")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)

            Text("為每一天干指定化祿／化權／化科／化忌星曜。")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.75))

            ForEach(AppPreferencesStore.stemsZh, id: \.self) { stem in
                stemEditors(stem: stem)
            }

            Button {
                preferences.sihuaCustomTable = AppPreferencesStore.defaultCustomTable()
            } label: {
                Text("重設為中州派")
                    .font(NorthStarType.body(14, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .overlay(
                        Rectangle()
                            .stroke(Color.northStarGold.opacity(0.45), lineWidth: 1)
                    )
            }
            .accessibilityLabel("將自訂表重設為中州派")
        }
    }

    private func stemEditors(stem: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(stem)
                .font(NorthStarType.body(15, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
            ForEach(AppPreferencesStore.kindKeys, id: \.key) { kind in
                HStack {
                    Text(kind.labelZh)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold)
                        .frame(width: 44, alignment: .leading)
                    Picker(
                        kind.labelZh,
                        selection: binding(stem: stem, kind: kind.key)
                    ) {
                        ForEach(AppPreferencesStore.mappableStarsZh, id: \.self) { star in
                            Text(star).tag(star)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(Color.northStarParchment)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func binding(stem: String, kind: String) -> Binding<String> {
        Binding(
            get: {
                preferences.sihuaCustomTable[stem]?[kind]
                    ?? AppPreferencesStore.defaultCustomTable()[stem]?[kind]
                    ?? "紫微"
            },
            set: { newValue in
                var table = preferences.sihuaCustomTable
                var row = table[stem] ?? AppPreferencesStore.defaultCustomTable()[stem] ?? [:]
                row[kind] = newValue
                table[stem] = row
                preferences.sihuaCustomTable = table
            }
        )
    }

    @MainActor
    private func applyAndRegenerate() async {
        isSaving = true
        defer { isSaving = false }
        if let token = environment.authSessionStore.bearerToken {
            do {
                _ = try await environment.apiClient.updateProfileSettings(
                    accessToken: token,
                    locale: preferences.language.rawValue,
                    appearance: preferences.appearance.rawValue,
                    sihuaSchool: preferences.sihuaSchool.rawValue,
                    sihuaCustomTable: preferences.sihuaSchool == .custom
                        ? preferences.sihuaCustomTable
                        : nil
                )
            } catch {
                // Local preference remains source of truth offline.
            }
        }
        guard let profile else {
            statusMessage = "已儲存派別（尚無命盤可重排）"
            return
        }
        await environment.applyBirthDataChange(on: profile)
        statusMessage = "已以\(preferences.sihuaSchool.labelZh)重排命盤"
    }
}
