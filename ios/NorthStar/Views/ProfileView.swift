import SwiftUI
import SwiftData
import UIKit
import UserNotifications

struct ProfileView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var entitlements: EntitlementStore
    @EnvironmentObject private var preferences: AppPreferencesStore
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LocalUserProfile.createdAt) private var profiles: [LocalUserProfile]
    @State private var remindersOn = DailyReminderScheduler.isEnabled
    @State private var eveningWindDownOn = PushCadenceSettings.eveningWindDownEnabled
    @State private var eveningHour = PushCadenceSettings.eveningHour
    /// NS-87 — morning ritual clock (default 08:00 local).
    @State private var morningSendDate = ProfileView.dateFromMorningMinutes(
        PushCadenceSettings.morningReminderMinutes
    )
    @State private var morningQuietHint: String?
    /// NS-77 — 「早晨開啟時先看每日」 (default ON).
    @State private var morningOpenDailyOn = ColdOpenDaypartPolicy.preferDailyOnMorningOpen
    @State private var statusMessage: String?
    @State private var showDingpan = false
    @State private var showBirthEditor = false
    @State private var editorProfile: LocalUserProfile?
    @State private var showAddChart = false
    @State private var showPaywall = false
    @State private var showPauseSheet = false
    @State private var pauseStatusLabel: String? = GuidancePauseSettings.statusLabelZh()
    @State private var isGuidancePaused = GuidancePauseSettings.isPaused
    /// NS-114 — auto-cooldown after consecutive morning ignores.
    @State private var isPushCooldown = PushCooldownSettings.isInCooldown
    @State private var cooldownNotice: String?
    /// NS-153 — reactivation quiet after ignored 節氣 / dormant touches.
    @State private var isReactivationQuiet = ReactivationQuietSettings.isQuiet
    @State private var reactivationQuietNotice: String?
    /// NS-86 — Settings recovery when OS notifications are denied.
    @State private var showSettingsRecovery = false
    /// NS-129 — honest OS auth status (通知中心試用中 / 鎖屏提醒已開 / 已關閉).
    @State private var pushAuthStatusLabel: String = NotificationPermissionGateway.profileNotDeterminedZh
    @State private var pushAuthKind: NotificationPermissionGateway.AuthKind = .notDetermined
    /// NS-125 — widget glance-mode face picker (free; no paywall).
    @State private var widgetGlanceMode = WidgetGlanceModeSettings.load()
    /// NS-126 — optional morning cue stack 「接在…之後」.
    @State private var morningStackCue: String? = MorningStackCue.load()
    /// NS-140 — pending 「昨夜所念」 preview line (nil when unset).
    @State private var morningSeedPreview: String? = ProfileView.morningSeedPreviewLine()
    /// NS-141 — 「醒神漸顯」 staging toggle (default ON).
    @State private var morningRevealEnabled = MorningRevealCoordinator.isEnabled()

    private var savedCharts: [LocalUserProfile] {
        profiles.filter(\.hasCompletedOnboarding)
    }

    private var profile: LocalUserProfile? {
        activeProfileStore.resolve(from: profiles)
    }

    /// NS-63 — daypart identity greeting source for Profile.
    private var dualIdentity: DualIdentitySummary? {
        DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: profile.flatMap { NatalBaZiCaster.resolve(for: $0, cachedChart: environment.chart) },
            profile: profile
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        Text("我的")
                            .font(NorthStarType.display(34))
                            .foregroundStyle(Color.northStarParchment)

                        // NS-63 — reusable 日主·命宮 daypart greeting (Profile surface).
                        IdentityGreetingView(
                            model: IdentityGreetingModel.resolve(identity: dualIdentity),
                            language: preferences.language
                        )
                        .accessibilityIdentifier("identityGreeting.surface.profile")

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
                                Button {
                                    editorProfile = profile
                                } label: {
                                    Text(preferences.text(zh: "編輯出生資料", en: "Edit birth data"))
                                        .font(NorthStarType.body(16, weight: .medium))
                                        .foregroundStyle(Color.northStarParchment)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .overlay(
                                            Rectangle()
                                                .stroke(Color.northStarGold.opacity(0.45), lineWidth: 1)
                                        )
                                }
                                .accessibilityLabel("編輯出生資料並重排盤")

                                Button {
                                    showDingpan = true
                                } label: {
                                    Text("定盤輔助")
                                        .font(NorthStarType.body(16, weight: .medium))
                                        .foregroundStyle(Color.northStarParchment)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .overlay(
                                            Rectangle()
                                                .stroke(Color.northStarGold.opacity(0.45), lineWidth: 1)
                                        )
                                }
                                .accessibilityLabel("開啟定盤輔助，比對相鄰時辰")
                            }

                            section("通知") {
                                // NS-129 — honest authorization status (trial / lock-screen / off).
                                row(
                                    preferences.language == .en ? "Status" : "狀態",
                                    pushAuthStatusLabel
                                )
                                .accessibilityIdentifier("profile.pushAuthStatus")

                                // NS-142 — calm interruption promise next to notification prefs.
                                Text(
                                    preferences.language == .en
                                        ? PushInterruptionPolicy.settingsNoteEn
                                        : PushInterruptionPolicy.settingsNoteZh
                                )
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarGold.opacity(0.75))
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("profile.pushInterruptionNote")
                                .accessibilityLabel(PushInterruptionPolicy.settingsNoteZh)

                                // NS-143 — 「稍後再看」 explanation (no new OS permission).
                                Text(
                                    preferences.language == .en
                                        ? MorningSnoozeCopy.settingsNoteEn
                                        : MorningSnoozeCopy.settingsNoteZh
                                )
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarGold.opacity(0.7))
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("profile.pushSnoozeNote")
                                .accessibilityLabel(MorningSnoozeCopy.settingsNoteZh)

                                // NS-115 — purpose-driven categories (not a vague single dump).
                                // No marketing / 「升級」 category; no unread red-dot FOMO badge.
                                Toggle(isOn: $remindersOn) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(NotificationCategory.morningDaily.title(
                                            language: preferences.language
                                        ))
                                            .font(NorthStarType.body(16, weight: .medium))
                                            .foregroundStyle(Color.northStarParchment)
                                        Text(NotificationCategory.morningDaily.benefit(
                                            language: preferences.language
                                        ))
                                            .font(NorthStarType.caption(12))
                                            .foregroundStyle(Color.northStarGold.opacity(0.75))
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                .tint(Color.northStarCinnabar)
                                .accessibilityIdentifier("profile.dailyMorningReminders")
                                .accessibilityLabel(
                                    NotificationCategory.morningDaily.title(
                                        language: preferences.language
                                    )
                                )
                                .accessibilityHint(
                                    NotificationCategory.morningDaily.benefit(
                                        language: preferences.language
                                    )
                                )
                                .onChange(of: remindersOn) { _, on in
                                    Task { await updateReminders(on, profile: profile) }
                                }

                                // NS-114 — cooldown shows on morning category row (≠ OS denied).
                                if isPushCooldown {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(preferences.language == .en
                                              ? PushCooldownSettings.profileStatusEn
                                              : PushCooldownSettings.profileStatusZh)
                                            .font(NorthStarType.caption(13))
                                            .foregroundStyle(Color.northStarGold.opacity(0.9))
                                            .accessibilityIdentifier("profile.pushCooldownStatus")
                                        Button {
                                            Task { await resumePushCooldown(profile: profile) }
                                        } label: {
                                            Text(preferences.language == .en
                                                  ? PushCooldownSettings.resumeCTAEn
                                                  : PushCooldownSettings.resumeCTAZh)
                                                .font(NorthStarType.body(15, weight: .medium))
                                                .foregroundStyle(Color.northStarCinnabar)
                                        }
                                        .accessibilityIdentifier("profile.pushCooldownResume")
                                    }
                                    .padding(.vertical, 4)
                                }

                                if let cooldownNotice {
                                    Text(cooldownNotice)
                                        .font(NorthStarType.caption(12))
                                        .foregroundStyle(Color.northStarParchment.opacity(0.8))
                                        .accessibilityIdentifier("profile.pushCooldownNotice")
                                }

                                // NS-153 — soft line while reactivation quiet (agency, not guilt).
                                if isReactivationQuiet {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(preferences.language == .en
                                              ? ReactivationQuietSettings.profileStatusEn
                                              : ReactivationQuietSettings.profileStatusZh)
                                            .font(NorthStarType.caption(13))
                                            .foregroundStyle(Color.northStarGold.opacity(0.9))
                                            .accessibilityIdentifier("profile.reactivationQuietStatus")
                                        Button {
                                            Task { await resumeReactivationQuiet(profile: profile) }
                                        } label: {
                                            Text(preferences.language == .en
                                                  ? ReactivationQuietSettings.resumeCTAEn
                                                  : ReactivationQuietSettings.resumeCTAZh)
                                                .font(NorthStarType.body(15, weight: .medium))
                                                .foregroundStyle(Color.northStarCinnabar)
                                        }
                                        .accessibilityIdentifier("profile.reactivationQuietResume")
                                    }
                                    .padding(.vertical, 4)
                                }

                                if let reactivationQuietNotice {
                                    Text(reactivationQuietNotice)
                                        .font(NorthStarType.caption(12))
                                        .foregroundStyle(Color.northStarParchment.opacity(0.8))
                                        .accessibilityIdentifier("profile.reactivationQuietNotice")
                                }

                                if remindersOn {
                                    // NS-87 — user-chosen morning ritual clock
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(preferences.language == .en
                                              ? PushCadenceSettings.morningTimeLabelEn
                                              : PushCadenceSettings.morningTimeLabelZh)
                                            .font(NorthStarType.body(16, weight: .medium))
                                            .foregroundStyle(Color.northStarParchment)
                                        DatePicker(
                                            "",
                                            selection: $morningSendDate,
                                            displayedComponents: .hourAndMinute
                                        )
                                        .labelsHidden()
                                        .tint(Color.northStarCinnabar)
                                        .accessibilityIdentifier("profile.morningSendTime")
                                        .accessibilityLabel(
                                            preferences.language == .en
                                                ? PushCadenceSettings.morningTimeLabelEn
                                                : PushCadenceSettings.morningTimeLabelZh
                                        )
                                        .onChange(of: morningSendDate) { _, date in
                                            Task { await updateMorningSendTime(date, profile: profile) }
                                        }
                                        Text(preferences.language == .en
                                              ? PushCadenceSettings.morningTimeInviteEn
                                              : PushCadenceSettings.morningTimeInviteZh)
                                            .font(NorthStarType.caption(12))
                                            .foregroundStyle(Color.northStarGold.opacity(0.75))
                                        if let morningQuietHint {
                                            Text(morningQuietHint)
                                                .font(NorthStarType.caption(12))
                                                .foregroundStyle(Color.northStarCinnabar.opacity(0.9))
                                                .accessibilityIdentifier("profile.morningQuietHint")
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }

                                // NS-77 — morning cold-open lands on 每日 (default ON; no guilt copy)
                                Toggle(isOn: $morningOpenDailyOn) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(preferences.language == .en
                                              ? ColdOpenDaypartPolicy.settingTitleEn
                                              : ColdOpenDaypartPolicy.settingTitleZh)
                                            .font(NorthStarType.body(16, weight: .medium))
                                            .foregroundStyle(Color.northStarParchment)
                                        Text(preferences.language == .en
                                              ? ColdOpenDaypartPolicy.settingDetailEn
                                              : ColdOpenDaypartPolicy.settingDetailZh)
                                            .font(NorthStarType.caption(12))
                                            .foregroundStyle(Color.northStarGold.opacity(0.75))
                                    }
                                }
                                .tint(Color.northStarCinnabar)
                                .accessibilityIdentifier("profile.morningOpenDaily")
                                .onChange(of: morningOpenDailyOn) { _, on in
                                    ColdOpenDaypartPolicy.preferDailyOnMorningOpen = on
                                    statusMessage = on
                                        ? "已開啟早晨先看每日"
                                        : "已關閉早晨先看每日（保留上次分頁）"
                                }

                                // NS-115 / NS-66 / NS-97 — evening category independent of morning.
                                Toggle(isOn: $eveningWindDownOn) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(NotificationCategory.eveningWindDown.title(
                                            language: preferences.language
                                        ))
                                            .font(NorthStarType.body(16, weight: .medium))
                                            .foregroundStyle(Color.northStarParchment)
                                        Text(NotificationCategory.eveningWindDown.benefit(
                                            language: preferences.language
                                        ))
                                            .font(NorthStarType.caption(12))
                                            .foregroundStyle(Color.northStarGold.opacity(0.75))
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                .tint(Color.northStarCinnabar)
                                .accessibilityIdentifier("profile.eveningWindDown")
                                .accessibilityLabel(
                                    NotificationCategory.eveningWindDown.title(
                                        language: preferences.language
                                    )
                                )
                                .accessibilityHint(
                                    NotificationCategory.eveningWindDown.benefit(
                                        language: preferences.language
                                    )
                                )
                                .onChange(of: eveningWindDownOn) { _, on in
                                    Task { await updateEveningWindDown(on, profile: profile) }
                                }

                                if eveningWindDownOn {
                                    // NS-66 — user-chosen local evening window
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("晚間提醒時段")
                                            .font(NorthStarType.body(16, weight: .medium))
                                            .foregroundStyle(Color.northStarParchment)
                                        Picker("晚間提醒時段", selection: $eveningHour) {
                                            ForEach(EveningWindDownLibrary.allowedEveningHours, id: \.self) { hour in
                                                Text(String(format: "%02d:00", hour)).tag(hour)
                                            }
                                        }
                                        .pickerStyle(.segmented)
                                        .accessibilityIdentifier("profile.eveningWindow")
                                        .onChange(of: eveningHour) { _, hour in
                                            Task { await updateEveningHour(hour, profile: profile) }
                                        }
                                        Text("僅在所選時段發送本地提醒 · 計入每日上限")
                                            .font(NorthStarType.caption(12))
                                            .foregroundStyle(Color.northStarGold.opacity(0.75))
                                    }
                                    .padding(.vertical, 4)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("安靜時段")
                                        .font(NorthStarType.body(16, weight: .medium))
                                        .foregroundStyle(Color.northStarParchment)
                                    Text("預設 \(PushCadenceSettings.quietHoursLabelZh) · 此時段不推播")
                                        .font(NorthStarType.caption(12))
                                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                                }
                                .padding(.vertical, 6)
                                .accessibilityIdentifier("profile.quietHours")

                                // NS-70 — intentional Pause ritual (agency mute)
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(GuidancePauseSettings.string(
                                        GuidancePauseSettings.KeysL10n.title,
                                        language: preferences.language
                                    ))
                                    .font(NorthStarType.body(16, weight: .medium))
                                    .foregroundStyle(Color.northStarParchment)

                                    if isGuidancePaused, let pauseStatusLabel {
                                        Text(pauseStatusLabel)
                                            .font(NorthStarType.caption(13))
                                            .foregroundStyle(Color.northStarGold.opacity(0.9))
                                            .accessibilityIdentifier("profile.pauseStatus")

                                        Button {
                                            Task { await resumePauseEarly(profile: profile) }
                                        } label: {
                                            Text(GuidancePauseSettings.string(
                                                GuidancePauseSettings.KeysL10n.earlyResume,
                                                language: preferences.language
                                            ))
                                            .font(NorthStarType.body(15, weight: .medium))
                                            .foregroundStyle(Color.northStarCinnabar)
                                        }
                                        .accessibilityIdentifier("profile.pauseEarlyResume")
                                    } else {
                                        Text(GuidancePauseSettings.string(
                                            GuidancePauseSettings.KeysL10n.subtitle,
                                            language: preferences.language
                                        ))
                                        .font(NorthStarType.caption(12))
                                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                                        .fixedSize(horizontal: false, vertical: true)

                                        Button {
                                            showPauseSheet = true
                                        } label: {
                                            Text(preferences.language == .en ? "Choose a pause" : "選擇暫停時長")
                                                .font(NorthStarType.body(15, weight: .medium))
                                                .foregroundStyle(Color.northStarParchment)
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 12)
                                                .overlay(
                                                    Rectangle()
                                                        .stroke(Color.northStarGold.opacity(0.45), lineWidth: 1)
                                                )
                                        }
                                        .accessibilityIdentifier("profile.pauseOpen")
                                    }
                                }
                                .padding(.vertical, 6)
                                .accessibilityIdentifier("profile.guidancePause")
                            }

                            section("已存命盤") {
                                ForEach(savedCharts, id: \.id) { chart in
                                    Button {
                                        selectChart(chart)
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(chart.chartListTitle)
                                                    .font(NorthStarType.body(15, weight: .medium))
                                                    .foregroundStyle(Color.northStarParchment)
                                                Text("\(chart.birthYear).\(chart.birthMonth).\(chart.birthDay)")
                                                    .font(NorthStarType.caption(12))
                                                    .foregroundStyle(Color.northStarGold.opacity(0.75))
                                            }
                                            Spacer()
                                            if chart.id == profile.id {
                                                Text("使用中")
                                                    .font(NorthStarType.caption(11))
                                                    .foregroundStyle(Color.northStarCinnabar)
                                            }
                                        }
                                        .padding(.vertical, 6)
                                    }
                                }

                                Button {
                                    showAddChart = true
                                } label: {
                                    Text("新增命盤")
                                        .font(NorthStarType.body(16, weight: .medium))
                                        .foregroundStyle(Color.northStarParchment)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .overlay(
                                            Rectangle()
                                                .stroke(Color.northStarGold.opacity(0.45), lineWidth: 1)
                                        )
                                }
                            }

                            section("顯示") {
                                Picker("語言", selection: $preferences.language) {
                                    ForEach(AppPreferencesStore.Language.allCases) { language in
                                        Text(language.labelZh).tag(language)
                                    }
                                }
                                .tint(Color.northStarGold)

                                Picker("外觀", selection: $preferences.appearance) {
                                    ForEach(AppPreferencesStore.Appearance.allCases) { mode in
                                        Text(mode.labelZh).tag(mode)
                                    }
                                }
                                .tint(Color.northStarGold)
                                .onChange(of: preferences.language) { _, language in
                                    Task { await syncRemotePreferences(language: language) }
                                }
                                .onChange(of: preferences.appearance) { _, appearance in
                                    Task { await syncRemotePreferences(appearance: appearance) }
                                }
                            }

                            // NS-126 / NS-140 / NS-141 — cue + seed + 醒神漸顯.
                            section(preferences.text(
                                zh: MorningStackCue.Copy.settingsTitleZh,
                                en: MorningStackCue.Copy.settingsTitleEn
                            )) {
                                MorningRevealSettingsToggle(
                                    language: preferences.language,
                                    isOn: $morningRevealEnabled
                                )
                                .onChange(of: morningRevealEnabled) { _, on in
                                    MorningRevealCoordinator.setEnabled(on)
                                }
                                .accessibilityIdentifier("profile.morningReveal")

                                MorningStackCueEditor(
                                    language: preferences.language,
                                    cue: $morningStackCue,
                                    onSet: { stem in
                                        _ = MorningStackCue.set(stem)
                                        AnalyticsService.shared.trackMorningCueSet(
                                            cue: stem,
                                            surface: "settings"
                                        )
                                    },
                                    onClear: {
                                        MorningStackCue.clear()
                                        AnalyticsService.shared.trackMorningCueCleared(
                                            surface: "settings"
                                        )
                                    }
                                )
                                .padding(.top, 16)
                                .accessibilityIdentifier("profile.morningStackCue")

                                MorningSeedEditor(
                                    language: preferences.language,
                                    pendingPreview: $morningSeedPreview,
                                    onClear: {
                                        MorningSeed.clear()
                                        morningSeedPreview = nil
                                        AnalyticsService.shared.trackMorningSeedCleared(
                                            surface: "settings"
                                        )
                                    }
                                )
                                .padding(.top, 16)
                                .accessibilityIdentifier("profile.morningSeed")
                            }

                            // NS-125 — widget face picker; free basic glance (no SoftPaywall).
                            section(preferences.text(zh: "小工具", en: "Widget")) {
                                Text(preferences.text(
                                    zh: "主畫面／鎖定畫面要看什麼",
                                    en: "What the Home / Lock Screen glances"
                                ))
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarGold.opacity(0.75))

                                Picker(
                                    preferences.text(zh: "小工具樣式", en: "Widget face"),
                                    selection: $widgetGlanceMode
                                ) {
                                    ForEach(WidgetGlanceMode.allCases) { mode in
                                        Text(mode.pickerLabel(
                                            languageIsEnglish: preferences.language == .en
                                        ))
                                        .tag(mode)
                                    }
                                }
                                .tint(Color.northStarGold)
                                .accessibilityIdentifier("profile.widgetGlanceMode")
                                .accessibilityLabel(preferences.text(
                                    zh: "小工具樣式",
                                    en: "Widget glance mode"
                                ))
                                .onChange(of: widgetGlanceMode) { _, mode in
                                    WidgetDailyPublisher.setGlanceMode(mode)
                                }

                                Text(widgetGlanceMode.detailZh)
                                    .font(NorthStarType.caption(12))
                                    .foregroundStyle(Color.northStarParchment.opacity(0.7))
                                    .accessibilityIdentifier("profile.widgetGlanceMode.detail")
                            }

                            section("四化派別") {
                                NavigationLink {
                                    SiHuaSchoolSettingsView()
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(preferences.sihuaSchool.labelZh)
                                                .font(NorthStarType.body(16, weight: .medium))
                                                .foregroundStyle(Color.northStarParchment)
                                            Text(preferences.sihuaSchool.detailZh)
                                                .font(NorthStarType.caption(12))
                                                .foregroundStyle(Color.northStarGold.opacity(0.75))
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .foregroundStyle(Color.northStarGold.opacity(0.7))
                                    }
                                    .padding(.vertical, 6)
                                }
                                .accessibilityLabel("設定四化派別")
                            }

                            section("訂閱") {
                                row(
                                    "方案",
                                    entitlements.isPremium ? "星命（進階）" : "免費"
                                )
                                row("價格", EntitlementDTO.lockedMonthlyPriceDisplay)
                                if entitlements.isPremium {
                                    Button {
                                        Task { await entitlements.clearPremium() }
                                    } label: {
                                        Text("恢復免費（測試）")
                                    }
                                    .buttonStyle(NorthStarPrimaryButtonStyle())
                                } else {
                                    Button {
                                        showPaywall = true
                                    } label: {
                                        Text("了解星命方案 · \(EntitlementDTO.lockedMonthlyPriceDisplay)")
                                    }
                                    .buttonStyle(NorthStarPrimaryButtonStyle())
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

                        Link(Brand.privacyPolicyLinkZh, destination: Brand.privacyPolicyURL)
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarGold.opacity(0.85))
                            .accessibilityIdentifier("profile_privacy_policy_link")

                        Text(Brand.wellnessFooterZh)
                            .font(NorthStarType.caption(11))
                            .foregroundStyle(Color.northStarParchment.opacity(0.35))
                    }
                    .padding(22)
                    .padding(.bottom, 40)
                }
            }
            .navigationBarHidden(true)
            .preferredColorScheme(preferences.appearance.colorScheme)
            .task {
                await environment.refreshHealth()
                _ = activeProfileStore.resolve(from: profiles)
            }
            .sheet(isPresented: $showDingpan) {
                if let profile {
                    dingpanSheet(for: profile)
                }
            }
            .sheet(isPresented: $showBirthEditor) {
                if let editorProfile {
                    BirthDataEditorView(profile: editorProfile) { updated in
                        statusMessage = "已更新出生資料並重排盤"
                        activeProfileStore.select(updated)
                    }
                    .environmentObject(environment)
                    .environmentObject(preferences)
                }
            }
            .sheet(isPresented: $showAddChart) {
                AddSavedChartView { created in
                    activeProfileStore.select(created)
                    statusMessage = "已新增命盤"
                    Task { await environment.applyBirthDataChange(on: created) }
                }
                .environmentObject(preferences)
            }
            .sheet(isPresented: $showPaywall) {
                SoftPaywallView(highlight: .fullTimelines)
                    .environmentObject(entitlements)
            }
            .sheet(isPresented: $showPauseSheet) {
                GuidancePauseSheet(
                    isPaused: isGuidancePaused,
                    statusLabel: pauseStatusLabel,
                    onStartDays: { days in
                        guard let profile else { return }
                        Task { await startPause(days: days, profile: profile) }
                    },
                    onStartCustom: { date in
                        guard let profile else { return }
                        Task { await startPause(until: date, profile: profile) }
                    },
                    onResumeEarly: {
                        guard let profile else { return }
                        Task { await resumePauseEarly(profile: profile) }
                    }
                )
                .environmentObject(preferences)
            }
            .alert(
                preferences.language == .en
                    ? "Notifications are off"
                    : "通知權限已關閉",
                isPresented: $showSettingsRecovery
            ) {
                Button(preferences.language == .en ? "Open Settings" : "打開系統設定") {
                    AnalyticsService.shared.trackSettingsRecoveryOpened(source: "profile_toggle")
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button(preferences.language == .en ? "Not now" : "暫時不用", role: .cancel) {
                    remindersOn = false
                }
            } message: {
                Text(
                    preferences.language == .en
                        ? "To enable morning reminders, allow Notifications for 北辰 in Settings."
                        : "若要開啟晨間提醒，請到系統設定允許北辰的通知。"
                )
            }
            .onAppear {
                refreshPauseStatus()
                morningStackCue = MorningStackCue.load()
                morningRevealEnabled = MorningRevealCoordinator.isEnabled()
                morningSeedPreview = ProfileView.morningSeedPreviewLine(
                    language: preferences.language
                )
                // NS-114 — visiting Profile notifications/habits is a meaningful open.
                noteProfileNotificationsVisit(profile: profile)
            }
            .task {
                await entitlements.refresh()
                await refreshPushAuthStatus()
            }
        }
    }

    private func refreshPauseStatus() {
        _ = GuidancePauseSettings.consumeAutoExpiryIfNeeded()
        isGuidancePaused = GuidancePauseSettings.isPaused
        pauseStatusLabel = GuidancePauseSettings.statusLabelZh()
        isPushCooldown = PushCooldownSettings.isInCooldown
        if cooldownNotice == nil {
            cooldownNotice = PushCooldownSettings.consumeCooldownNotice()
        }
        isReactivationQuiet = ReactivationQuietSettings.isQuiet
        if reactivationQuietNotice == nil {
            reactivationQuietNotice = ReactivationQuietSettings.consumeQuietNotice()
        }
    }

    /// NS-129 — refresh Profile 「通知中心試用中 / 鎖屏提醒已開 / 已關閉」.
    @MainActor
    private func refreshPushAuthStatus() async {
        let status = await NotificationPermissionCoordinator.currentAuthorizationStatus()
        let kind = NotificationPermissionGateway.authKind(from: status)
        pushAuthKind = kind
        pushAuthStatusLabel = NotificationPermissionGateway.profileStatusLabel(
            kind: kind,
            language: preferences.language
        )
        AnalyticsService.shared.trackPushAuthStatus(kind)
    }

    /// NS-114 — Profile notifications visit exits cooldown and resumes NS-87 clock once.
    @MainActor
    private func noteProfileNotificationsVisit(profile: LocalUserProfile?) {
        let exited = PushCooldownSettings.noteMeaningfulOpen(reason: .profileNotifications)
        isPushCooldown = PushCooldownSettings.isInCooldown
        guard exited else { return }
        AnalyticsService.shared.trackPushCooldownExited(reason: "profile_notifications")
        guard let profile else { return }
        Task {
            await PushNotificationService.syncPushCooldown(
                apiClient: environment.apiClient,
                accessToken: environment.authSessionStore.bearerToken,
                cooldownActive: false,
                morningIgnoreStreak: 0,
                signal: "profile_notifications"
            )
            if remindersOn || eveningWindDownOn {
                await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
            }
        }
    }

    @MainActor
    private func resumePushCooldown(profile: LocalUserProfile) async {
        let exited = PushCooldownSettings.noteMeaningfulOpen(reason: .resumeCTA)
        isPushCooldown = PushCooldownSettings.isInCooldown
        if exited {
            AnalyticsService.shared.trackPushCooldownExited(reason: "resume_cta")
        }
        await PushNotificationService.syncPushCooldown(
            apiClient: environment.apiClient,
            accessToken: environment.authSessionStore.bearerToken,
            cooldownActive: false,
            morningIgnoreStreak: 0,
            signal: "resume_cta"
        )
        if remindersOn || eveningWindDownOn {
            await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
        }
        statusMessage = preferences.language == .en
            ? "Morning reminders resumed"
            : "已恢復晨間提醒"
    }

    /// NS-153 — optional 「恢復季節提醒」 exits reactivation quiet (agency).
    @MainActor
    private func resumeReactivationQuiet(profile: LocalUserProfile) async {
        let exited = ReactivationQuietSettings.recordMeaningfulOpen(reason: .resumeCTA)
        isReactivationQuiet = ReactivationQuietSettings.isQuiet
        if exited {
            AnalyticsService.shared.trackReactivationQuietExited(reason: "resume_cta")
        }
        await PushNotificationService.syncReactivationQuiet(
            apiClient: environment.apiClient,
            accessToken: environment.authSessionStore.bearerToken,
            quietActive: false,
            ignoreStreak: 0,
            signal: "resume_cta"
        )
        if remindersOn || eveningWindDownOn {
            await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
        }
        statusMessage = preferences.language == .en
            ? "Seasonal reminders resumed"
            : "已恢復季節提醒"
    }

    @MainActor
    private func startPause(days: Int, profile: LocalUserProfile) async {
        let identity = DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
        let until = GuidancePauseSettings.startPause(days: days, identityLine: identity)
        AnalyticsService.shared.trackPauseStarted(days: days, until: until)
        await PushNotificationService.syncPause(
            apiClient: environment.apiClient,
            accessToken: environment.authSessionStore.bearerToken,
            pauseUntil: until
        )
        // Clear pending morning/evening locals while paused.
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [
                DailyReminderScheduler.notificationID,
                DailyReminderScheduler.eveningNotificationID,
            ]
        )
        republishWidget(profile: profile)
        refreshPauseStatus()
        statusMessage = GuidancePauseSettings.statusLabelZh() ?? "已暫停每日指引"
    }

    @MainActor
    private func startPause(until endDate: Date, profile: LocalUserProfile) async {
        let identity = DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
        let until = GuidancePauseSettings.startPause(until: endDate, identityLine: identity)
        AnalyticsService.shared.trackPauseStarted(days: nil, until: until)
        await PushNotificationService.syncPause(
            apiClient: environment.apiClient,
            accessToken: environment.authSessionStore.bearerToken,
            pauseUntil: until
        )
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [
                DailyReminderScheduler.notificationID,
                DailyReminderScheduler.eveningNotificationID,
            ]
        )
        republishWidget(profile: profile)
        refreshPauseStatus()
        statusMessage = GuidancePauseSettings.statusLabelZh() ?? "已暫停每日指引"
    }

    @MainActor
    private func resumePauseEarly(profile: LocalUserProfile) async {
        GuidancePauseSettings.resumeEarly()
        AnalyticsService.shared.trackPauseEarlyResume()
        AnalyticsService.shared.trackPauseEnded(reason: "early_resume")
        await PushNotificationService.clearPause(
            apiClient: environment.apiClient,
            accessToken: environment.authSessionStore.bearerToken
        )
        if remindersOn || eveningWindDownOn {
            await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
        }
        republishWidget(profile: profile)
        refreshPauseStatus()
        statusMessage = "已提早恢復每日指引"
    }

    @MainActor
    private func republishWidget(profile: LocalUserProfile) {
        let guidance = DailyGuidanceLibrary.guidance(
            profile: profile,
            cachedChart: environment.chart
        )
        let identity = DualIdentitySummary.resolve(
            chart: environment.chart,
            natal: NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart),
            profile: profile
        )?.summary
        WidgetDailyPublisher.publish(
            guidance: guidance,
            identity: identity,
            isPremium: environment.entitlementStore.isPremium,
            isRead: MorningRitualStore.isComplete()
        )
    }

    @MainActor
    private func selectChart(_ chart: LocalUserProfile) {
        activeProfileStore.select(chart)
        Task { await environment.applyBirthDataChange(on: chart) }
        statusMessage = "已切換命盤"
    }

    @MainActor
    private func syncRemotePreferences(
        language: AppPreferencesStore.Language? = nil,
        appearance: AppPreferencesStore.Appearance? = nil
    ) async {
        guard let token = environment.authSessionStore.bearerToken else { return }
        do {
            _ = try await environment.apiClient.updateProfileSettings(
                accessToken: token,
                locale: (language ?? preferences.language).rawValue,
                appearance: (appearance ?? preferences.appearance).rawValue
            )
        } catch {
            // Local prefs remain source of truth offline / for guests.
        }
    }

    @ViewBuilder
    private func dingpanSheet(for profile: LocalUserProfile) -> some View {
        let shichen = Shichen.containing(hour: profile.birthHour)
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarCinnabar)
                DingpanAssistView(
                    request: profile.makeGenerateRequest(),
                    initialShichen: shichen,
                    initialHour: profile.birthHour,
                    initialMinute: profile.birthMinute,
                    showsConfirmButton: true,
                    onSelect: { _, _, _ in },
                    onConfirm: { hour, minute, _ in
                        applyDingpanConfirm(profile: profile, hour: hour, minute: minute)
                        showDingpan = false
                    }
                )
                .padding(22)
            }
            .navigationTitle("定盤輔助")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("關閉") { showDingpan = false }
                        .foregroundStyle(Color.northStarGold)
                }
            }
            .preferredColorScheme(preferences.appearance.colorScheme)
        }
    }

    @MainActor
    private func applyDingpanConfirm(profile: LocalUserProfile, hour: Int, minute: Int) {
        let clock = DingpanAssistLogic.confirmedClock(hour: hour, minute: minute)
        profile.birthHour = clock.hour
        profile.birthMinute = clock.minute
        profile.birthTimePrecision = clock.precision.rawValue
        try? modelContext.save()
        statusMessage = "已確認 \(Shichen.containing(hour: clock.hour).branchZh)時命盤"
        // NS-26: birth change must refresh 雙盤 identity (clear stale chart first).
        Task { await environment.applyBirthDataChange(on: profile) }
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
            let status = await NotificationPermissionCoordinator.currentAuthorizationStatus()
            // NS-86 / NS-129 — denied / Turn Off → Settings only (no soft-ask nag, no immediate re-prompt).
            if NotificationPermissionCoordinator.shouldOfferSettingsRecovery(osStatus: status) {
                remindersOn = false
                showSettingsRecovery = true
                await refreshPushAuthStatus()
                return
            }
            // Intentional Profile toggle may upgrade provisional → alert (user-initiated).
            let granted = await DailyReminderScheduler.requestAuthorization()
            if granted {
                // NS-114 — morning category toggle interaction exits cooldown (permission stays).
                let exited = PushCooldownSettings.noteMeaningfulOpen(reason: .masterToggle)
                isPushCooldown = PushCooldownSettings.isInCooldown
                if exited {
                    AnalyticsService.shared.trackPushCooldownExited(reason: "master_toggle")
                    await PushNotificationService.syncPushCooldown(
                        apiClient: environment.apiClient,
                        accessToken: environment.authSessionStore.bearerToken,
                        cooldownActive: false,
                        morningIgnoreStreak: 0,
                        signal: "master_toggle"
                    )
                }
                DailyReminderScheduler.isEnabled = true
                // NS-156 — intentional Profile grant also defers first send to next ritual.
                _ = PostAllowConfirm.stampFirstGuidanceEligibleAtIfNeeded()
                await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
                await PushNotificationService.enableRemotePush(
                    apiClient: environment.apiClient,
                    accessToken: environment.authSessionStore.bearerToken
                )
                await PushNotificationService.syncFirstGuidanceEligibleAt(
                    apiClient: environment.apiClient,
                    accessToken: environment.authSessionStore.bearerToken
                )
                AnalyticsService.shared.trackPushOptIn(granted: true)
                AnalyticsService.shared.trackPushCategoryToggled(
                    category: .morningDaily,
                    enabled: true
                )
                statusMessage = preferences.language == .en
                    ? "Morning guidance on · \(PushCadenceSettings.morningWindowLabelZh)"
                    : "已開啟晨間指引 · \(PushCadenceSettings.morningWindowLabelZh)"
                await refreshPushAuthStatus()
            } else {
                remindersOn = false
                DailyReminderScheduler.disableMorningCategory()
                // Fresh denial from this intentional request — offer Settings once.
                let after = await NotificationPermissionCoordinator.currentAuthorizationStatus()
                await refreshPushAuthStatus()
                if after == .denied {
                    showSettingsRecovery = true
                } else {
                    statusMessage = "請在系統設定允許通知"
                }
            }
        } else {
            // NS-115 — morning OFF cancels morning locals / skips morning remote;
            // does NOT revoke OS permission or turn off evening category.
            DailyReminderScheduler.disableMorningCategory()
            await PushNotificationService.disableRemotePush(
                apiClient: environment.apiClient,
                accessToken: environment.authSessionStore.bearerToken,
                reason: "category_morning_off"
            )
            AnalyticsService.shared.trackPushCategoryToggled(
                category: .morningDaily,
                enabled: false
            )
            // Reschedule evening-only if that category remains on.
            if eveningWindDownOn {
                await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
            }
            statusMessage = preferences.language == .en
                ? "Morning guidance off — evening unchanged"
                : "已關閉晨間指引 · 晚間收束不變"
        }
    }

    @MainActor
    private func updateEveningWindDown(_ on: Bool, profile: LocalUserProfile) async {
        PushCadenceSettings.eveningWindDownEnabled = on
        if !on {
            NotificationCategory.eveningWindDown.cancelPendingLocals()
        }
        await PushNotificationService.syncCadencePreferences(
            apiClient: environment.apiClient,
            accessToken: environment.authSessionStore.bearerToken
        )
        AnalyticsService.shared.trackPushCategoryToggled(
            category: .eveningWindDown,
            enabled: on
        )
        // NS-115 — evening toggle reschedules regardless of morning category.
        await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
        statusMessage = on
            ? (preferences.language == .en
                ? "Evening wind-down on"
                : "已開啟晚間收束")
            : (preferences.language == .en
                ? "Evening wind-down off — morning unchanged"
                : "已關閉晚間收束 · 晨間指引不變")
    }

    @MainActor
    private func updateEveningHour(_ hour: Int, profile: LocalUserProfile) async {
        PushCadenceSettings.eveningHour = hour
        eveningHour = PushCadenceSettings.eveningHour
        if eveningWindDownOn {
            await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
        }
        statusMessage = "晚間提醒設為 \(PushCadenceSettings.eveningWindowLabelZh)"
    }

    /// NS-87 — persist ritual clock, clamp out of quiet hours, reschedule same session.
    @MainActor
    private func updateMorningSendTime(_ date: Date, profile: LocalUserProfile) async {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: date)
        let minute = cal.component(.minute, from: date)
        let clamped = PushCadenceSettings.setMorningSendTime(hour: hour, minute: minute)
        morningSendDate = Self.dateFromMorningMinutes(PushCadenceSettings.morningReminderMinutes)
        if clamped {
            morningQuietHint = preferences.language == .en
                ? PushCadenceSettings.morningQuietHintEn
                : PushCadenceSettings.morningQuietHintZh
        } else {
            morningQuietHint = nil
        }
        AnalyticsService.shared.trackPushSendTimeSet(
            hour: PushCadenceSettings.morningSendHour,
            minute: PushCadenceSettings.morningSendMinute,
            clamped: clamped
        )
        await PushNotificationService.syncCadencePreferences(
            apiClient: environment.apiClient,
            accessToken: environment.authSessionStore.bearerToken
        )
        if remindersOn || eveningWindDownOn {
            await DailyReminderScheduler.scheduleMorningReminder(profile: profile)
        }
        statusMessage = preferences.language == .en
            ? "Morning reminder set to \(PushCadenceSettings.morningWindowLabelZh)"
            : "晨間提醒設為 \(PushCadenceSettings.morningWindowLabelZh)"
    }

    /// Anchor DatePicker selection on a fixed civil day (time-of-day only).
    private static func dateFromMorningMinutes(_ minutes: Int) -> Date {
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 1
        comps.day = 15
        comps.hour = minutes / 60
        comps.minute = minutes % 60
        comps.second = 0
        return Calendar.current.date(from: comps) ?? Date()
    }

    /// NS-140 — Settings preview for a pending seed (no empty dashed nag).
    private static func morningSeedPreviewLine(
        language: AppPreferencesStore.Language = .zhHant,
        defaults: UserDefaults = .standard
    ) -> String? {
        guard let pending = MorningSeed.loadPending(defaults: defaults) else { return nil }
        if language == .en {
            return MorningSeed.Copy.pendingPreviewPrefixEn
                + pending.forDay
                + MorningSeed.Copy.pendingPreviewSuffixEn
                + " · "
                + pending.text
        }
        return MorningSeed.Copy.pendingPreviewPrefixZh
            + pending.forDay
            + MorningSeed.Copy.pendingPreviewSuffixZh
            + " · "
            + pending.text
    }

    @MainActor
    private func syncChart(_ profile: LocalUserProfile) async {
        statusMessage = nil
        let ok = await environment.generateChart(for: profile)
        statusMessage = ok ? "雙盤已同步" : (environment.chartError ?? "同步失敗，可先看每日指引")
    }
}


struct AddSavedChartView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var preferences: AppPreferencesStore

    let onCreated: (LocalUserProfile) -> Void

    @State private var displayName = ""
    @State private var relationshipLabel = "朋友"
    @State private var gender = "female"
    @State private var birthYear = 1992
    @State private var birthMonth = 8
    @State private var birthDay = 15
    @State private var birthHour = 10
    @State private var birthMinute = 0

    private let relationshipPresets = ["朋友", "母親", "父親", "伴侶", "家人"]

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("為其他人建立命盤")
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.8))

                        TextField("稱呼", text: $displayName)
                            .padding(12)
                            .background(Color.northStarParchment.opacity(0.08))
                            .foregroundStyle(Color.northStarParchment)

                        Picker("關係", selection: $relationshipLabel) {
                            ForEach(relationshipPresets, id: \.self) { Text($0).tag($0) }
                        }
                        .tint(Color.northStarGold)

                        Picker("性別", selection: $gender) {
                            Text("女").tag("female")
                            Text("男").tag("male")
                        }
                        .pickerStyle(.segmented)

                        Stepper("年 \(birthYear)", value: $birthYear, in: 1900...2100)
                            .foregroundStyle(Color.northStarParchment)
                        Stepper("月 \(birthMonth)", value: $birthMonth, in: 1...12)
                            .foregroundStyle(Color.northStarParchment)
                        Stepper("日 \(birthDay)", value: $birthDay, in: 1...31)
                            .foregroundStyle(Color.northStarParchment)
                        Stepper("時 \(birthHour)", value: $birthHour, in: 0...23)
                            .foregroundStyle(Color.northStarParchment)

                        Button("新增") { create() }
                            .buttonStyle(NorthStarPrimaryButtonStyle())
                    }
                    .padding(22)
                }
            }
            .navigationTitle("新增命盤")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(Color.northStarGold)
                }
            }
            .preferredColorScheme(preferences.appearance.colorScheme)
        }
    }

    private func create() {
        let profile = LocalUserProfile(
            displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines),
            gender: gender,
            birthYear: birthYear,
            birthMonth: birthMonth,
            birthDay: birthDay,
            birthHour: birthHour,
            birthMinute: birthMinute,
            hasCompletedOnboarding: true,
            isPrimary: false,
            relationshipLabel: relationshipLabel
        )
        modelContext.insert(profile)
        try? modelContext.save()
        onCreated(profile)
        dismiss()
    }
}
