import SwiftUI
import SwiftData

/// Guided birth-data onboarding — Splash → Welcome → one focus per screen (NS-22).
struct OnboardingView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var navigation: AppNavigationStore
    @EnvironmentObject private var preferences: AppPreferencesStore
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var displayName = ""
    /// Empty until user picks — gender is required (NS-22).
    @State private var gender = ""
    @State private var calendarKind: BirthCalendarKind = .solar
    @State private var birthDate = Calendar.current.date(from: DateComponents(year: 1990, month: 5, day: 15)) ?? .now
    @State private var lunarYear = 1990
    @State private var lunarMonth = 5
    @State private var lunarDay = 15
    @State private var isLeapMonth = false
    @State private var selectedShichen = Shichen.containing(hour: 12)
    /// NS-108 — three-way precision: 確切 / 時辰 / 不詳 (replaces exact-only toggle).
    @State private var timePrecision: BirthTimePrecisionKind = .shichen
    @State private var birthHour = 12
    @State private var birthMinute = 0
    /// NS-137 — start unknown; never silently invent a birth city (HK default removed).
    @State private var city = BirthCity.unknown
    @State private var placePrecision: BirthPlacePrecisionKind = .unknown
    @State private var cityQuery = ""
    @State private var step = 0
    @State private var enableReminders = false
    @State private var isSaving = false
    @State private var isFillingGPS = false
    @State private var appear = false
    @State private var validationHint: String?
    @State private var dingpanRequest: ChartGenerateRequest?
    @StateObject private var revealController = DualChartRevealController()
    /// NS-150 — 「排盤中」 anticipation wait before NS-24 reveal.
    @StateObject private var chartBuildingController = OnboardingChartBuildingController()
    /// Draft profile held through the dual-chart reveal before marking onboarding complete (NS-24).
    @State private var pendingProfile: LocalUserProfile?
    /// NS-136 — dual-lens beat payload after reveal (before NS-92 climax).
    @State private var dualLensContent: OnboardingDualLensContent?
    /// NS-92 — climax identity payload after dual-lens beat.
    @State private var climaxContent: OnboardingClimaxContent?
    /// NS-93 — optional friends teaser (secondary climax path only; never mandatory).
    @State private var showFriendsTeaser = false
    /// NS-122 — cold-launch resume surface when an on-device draft exists.
    @State private var showDraftResume = false
    /// NS-122 — fire `onboarding_resume_shown` once per offer.
    @State private var didTrackResumeShown = false
    /// NS-123 — fire `onboarding_gender_shown` once per visit to the gender step.
    @State private var didTrackGenderShown = false
    /// NS-137 — fire `onboarding_city_shown` once per visit to the city step.
    @State private var didTrackCityShown = false
    /// NS-137 — fire `onboarding_city_skipped` at most once per capture.
    @State private var didTrackCitySkipped = false
    /// NS-151 — soft 立春 「了解更多」 expand.
    @State private var showLichunMore = false
    /// NS-151 — pending 西曆↔農曆 remap confirm (avoid silent drift).
    @State private var showCalendarRemapConfirm = false
    @State private var pendingCalendarKind: BirthCalendarKind?
    @State private var pendingRemapSummary = ""
    @State private var pendingSolarDate: Date?
    @State private var pendingLunarYear = 1990
    @State private var pendingLunarMonth = 1
    @State private var pendingLunarDay = 1
    @State private var pendingIsLeapMonth = false
    /// Suppresses remap `onChange` while applying a confirmed switch.
    @State private var isApplyingCalendarRemap = false

    /// 0 Splash · 1 Welcome · 2 Date · 3 Gender · 4 Time · 5 City · 6 定盤輔助 · 7 排盤中 · 8 雙盤揭示 · 9 兩種視角 · 10 今日指引 climax
    /// NS-123 — birth date precedes 「排盤用性別」; NS-150 inserts 「排盤中」; NS-136 dual-lens before climax.
    private let totalSteps = 11
    private let dingpanStepIndex = 6
    private let buildingChartsStep = 7
    private let revealStep = 8
    private let dualLensStep = 9
    private let climaxStep = 10
    private let genderStepIndex = OnboardingGenderWhy.onboardingStepIndex
    private let birthDateStepIndex = OnboardingCalendarWhy.onboardingStepIndex
    private let cityStepIndex = OnboardingCityWhy.onboardingStepIndex

    private var canContinueFromGender: Bool {
        OnboardingBirthValidation.isGenderSelected(gender)
    }

    private var resolvedYear: Int {
        calendarKind == .solar
            ? (Calendar.current.component(.year, from: birthDate))
            : lunarYear
    }

    private var draftGenerateRequest: ChartGenerateRequest {
        let ymd = draftBirthYMD()
        let clock = BirthTimeHonestyPolicy.engineClock(
            precision: timePrecision,
            exactHour: birthHour,
            exactMinute: birthMinute,
            shichen: selectedShichen
        )
        let coords = BirthPlaceHonestyPolicy.engineCoordinates(
            precision: placePrecision,
            city: city
        )
        return ChartGenerateRequest(
            calendar: calendarKind.rawValue,
            year: ymd.year,
            month: ymd.month,
            day: ymd.day,
            hour: clock.hour,
            minute: clock.minute,
            gender: gender.isEmpty ? "female" : gender,
            latitude: coords.latitude,
            longitude: coords.longitude,
            timezoneName: coords.timezoneName,
            isLeap: calendarKind == .lunar && isLeapMonth,
            sihuaSchool: "zhongzhou",
            displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? nil
                : displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: (showDraftResume || step <= 1) ? .northStarGold : .northStarCinnabar)
            if showDraftResume {
                // NS-122 — calm resume before Splash; no OS / Apple / friends prompts.
                OnboardingDraftResumeView(
                    language: preferences.language,
                    reduceMotion: reduceMotion,
                    onContinue: { continueFromDraft() },
                    onRestart: { restartFromDraft() }
                )
                .transition(.opacity)
            } else {
                VStack(spacing: 0) {
                    progress
                        .padding(.top, 16)
                        .opacity(step <= 1 ? 0 : 1)
                    if step == buildingChartsStep {
                        // NS-150 — dedicated 「排盤中」 wait; exit only when engines ready.
                        OnboardingChartBuildingView(
                            controller: chartBuildingController,
                            reduceMotion: reduceMotion,
                            language: preferences.language,
                            onRetry: {
                                Task { await runRevealGeneration(forceRetry: true) }
                            }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                    } else if step == revealStep {
                        DualChartRevealView(
                            controller: revealController,
                            onRetry: {
                                // Re-enter branded wait so failure recovery stays anticipation, not bare spinner.
                                withAnimation(.easeInOut(duration: reduceMotion ? 0.01 : 0.28)) {
                                    step = buildingChartsStep
                                }
                                Task { await runRevealGeneration(forceRetry: true) }
                            },
                            onContinue: { advanceToDualLens() }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                    } else if step == dualLensStep {
                        // NS-136 — finite 「兩種視角」 beat; peeks return here; primary → NS-92 climax.
                        OnboardingDualLensView(
                            content: dualLensContent ?? OnboardingDualLensBuilder.make(
                                identitySummary: DualIdentitySummary.productSpecExample
                            ),
                            reveal: revealController.content,
                            reduceMotion: reduceMotion,
                            onPrimaryContinue: {
                                AnalyticsService.shared.trackOnboardingDualLensContinued()
                                advanceToClimax()
                            },
                            onPeek: { kind in
                                switch kind {
                                case .bazi:
                                    AnalyticsService.shared.trackOnboardingDualLensPeekBazi()
                                case .ziwei:
                                    AnalyticsService.shared.trackOnboardingDualLensPeekZwds()
                                }
                            }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                    } else if step == climaxStep {
                        // NS-92 — identity + agency + Daily CTA (no paywall / OS dialog / forced friends).
                        // NS-93 — primary skips friends; secondary may open optional FriendsTeaserSheet.
                        OnboardingClimaxView(
                            content: climaxContent ?? OnboardingClimaxBuilder.make(
                                identitySummary: DualIdentitySummary.productSpecExample,
                                dayMaster: "壬水",
                                precision: timePrecision
                            ),
                            reduceMotion: reduceMotion,
                            onPrimaryDaily: {
                                Task {
                                    await finishOnboarding(
                                        routeToDaily: true,
                                        friendsOutcome: .skipped,
                                        friendsSource: "climax_primary"
                                    )
                                }
                            },
                            onSecondarySkip: {
                                AnalyticsService.shared.trackOnboardingWowSkippedSecondary()
                                showFriendsTeaser = true
                            },
                            onSoftRefine: {
                                Task {
                                    await finishOnboarding(
                                        routeToDaily: false,
                                        friendsOutcome: .skipped,
                                        friendsSource: "climax_soft_refine",
                                        routeToProfileDingpan: true
                                    )
                                }
                            }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                    } else {
                        Group {
                            switch step {
                            case 0: splashStep
                            case 1: welcomeStep
                            case 2: birthDateStep
                            case 3: genderStep
                            case 4: birthTimeStep
                            case 5: cityStep
                            default: dingpanStep
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(.horizontal, 24)
                        .id(step)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .trailing)),
                            removal: .opacity.combined(with: .move(edge: .leading))
                        ))
                        footer
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.easeOut(duration: reduceMotion ? 0.01 : 1.0)) { appear = true }
            offerDraftResumeIfNeeded()
        }
        // NS-93 — optional friends teaser; dismiss / skip never blocks onboarding completion.
        .sheet(isPresented: $showFriendsTeaser) {
            OnboardingFriendsTeaserSheet(
                reduceMotion: reduceMotion,
                onSkip: {
                    showFriendsTeaser = false
                    Task {
                        await finishOnboarding(
                            routeToDaily: false,
                            friendsOutcome: .skipped,
                            friendsSource: "friends_teaser_skip"
                        )
                    }
                },
                onStart: {
                    showFriendsTeaser = false
                    Task {
                        await finishOnboarding(
                            routeToDaily: false,
                            friendsOutcome: .started,
                            friendsSource: "friends_teaser_start"
                        )
                    }
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        // NS-151 — confirm when switching 西曆↔農曆 would change displayed day.
        .alert(
            OnboardingCalendarWhy.remapConfirmTitleZh,
            isPresented: $showCalendarRemapConfirm
        ) {
            Button(OnboardingCalendarWhy.remapConfirmCancelZh, role: .cancel) {
                pendingCalendarKind = nil
            }
            Button(OnboardingCalendarWhy.remapConfirmOKZh) {
                applyPendingCalendarRemap()
            }
        } message: {
            Text(pendingRemapSummary)
        }
    }

    private var progress: some View {
        GeometryReader { geo in
            // Progress covers birth steps only (Welcome…定盤); 排盤中 / reveal / dual-lens / climax are climax beats.
            let birthSteps = CGFloat(dingpanStepIndex)
            let t = CGFloat(max(step - 1, 1)) / birthSteps
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.northStarParchment.opacity(0.08))
                Rectangle()
                    .fill(Color.northStarCinnabar)
                    .frame(width: geo.size.width * min(t, 1))
                    .animation(.easeInOut(duration: 0.35), value: step)
            }
        }
        .frame(height: 2)
        .padding(.horizontal, 24)
        .opacity(
            (step == buildingChartsStep || step == revealStep || step == dualLensStep || step == climaxStep)
                ? 0 : 1
        )
    }

    // MARK: - Steps

    private var splashStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            BrandMark(size: 72)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 12)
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
            Spacer()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(Brand.appName) 啟動畫面")
    }

    private var welcomeStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer(minLength: 24)
            Text("歡迎")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
            Text(Brand.taglineZh)
                .font(NorthStarType.display(34))
                .foregroundStyle(Color.northStarParchment)
                .lineSpacing(6)
            Text("我們先記下你的出生資料，之後才能排出雙盤。")
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment.opacity(0.72))
                .lineSpacing(5)
            TextField(
                "",
                text: $displayName,
                prompt: Text("名字或暱稱（可留空）").foregroundStyle(Color.northStarParchment.opacity(0.35))
            )
            .font(NorthStarType.body(18, weight: .medium))
            .foregroundStyle(Color.northStarParchment)
            .padding(.top, 12)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.northStarGold.opacity(0.35)).frame(height: 1)
            }
            Spacer()
        }
        .padding(.top, 24)
    }

    private var genderStep: some View {
        VStack(alignment: .leading, spacing: 28) {
            // NS-123 — why-first 「排盤用」 framing before the control.
            stepTitle(
                OnboardingGenderWhy.titleZh,
                subtitle: OnboardingGenderWhy.whyZh
            )
            HStack(spacing: 16) {
                genderChoice(OnboardingGenderWhy.femaleLabelZh, value: "female")
                genderChoice(OnboardingGenderWhy.maleLabelZh, value: "male")
            }
            if let validationHint, step == genderStepIndex {
                Text(validationHint)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarCinnabar)
                    .accessibilityIdentifier("onboarding.genderValidation")
            }
            Spacer()
        }
        .padding(.top, 36)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding.genderStep")
        .onAppear {
            guard !didTrackGenderShown else { return }
            didTrackGenderShown = true
            AnalyticsService.shared.trackOnboardingGenderShown(step: genderStepIndex)
        }
    }

    private var birthDateStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            // NS-151 — why-first 「為何要選曆法」 before / with the picker.
            stepTitle(
                OnboardingCalendarWhy.titleZh,
                subtitle: OnboardingCalendarWhy.whyZh
            )
            Text(OnboardingCalendarWhy.whyEn)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))

            Picker("曆法", selection: $calendarKind) {
                ForEach(BirthCalendarKind.allCases, id: \.self) { kind in
                    Text(kind.labelZh).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .colorScheme(.dark)
            .accessibilityIdentifier("onboarding.calendarSystem")
            .accessibilityLabel(
                OnboardingCalendarWhy.accessibilitySummaryZh(
                    kind: calendarKind,
                    isLeapMonth: calendarKind == .lunar && isLeapMonth
                )
            )
            .accessibilityHint(OnboardingCalendarWhy.whyZh)
            .onChange(of: calendarKind) { oldKind, newKind in
                handleCalendarKindChange(from: oldKind, to: newKind)
            }

            if calendarKind == .solar {
                DatePicker(
                    "出生日期",
                    selection: $birthDate,
                    in: solarDateRange,
                    displayedComponents: .date
                )
                .datePickerStyle(.wheel)
                .labelsHidden()
                .colorScheme(.dark)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("onboarding.solarDatePicker")
            } else {
                lunarPickers
            }

            lichunSoftCallout

            Spacer()
        }
        .padding(.top, 28)
        .accessibilityIdentifier("onboarding.birthDateStep")
    }

    /// Soft 立春 note + optional 「了解更多」 — never blocks continue (NS-151).
    private var lichunSoftCallout: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(OnboardingCalendarWhy.lichunNoteZh)
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("onboarding.lichunNote")

            Button {
                let willExpand = !showLichunMore
                showLichunMore = willExpand
                if willExpand {
                    AnalyticsService.shared.trackOnboardingLichunNoteExpanded(
                        step: birthDateStepIndex
                    )
                }
            } label: {
                Text(
                    showLichunMore
                        ? OnboardingCalendarWhy.collapseZh
                        : OnboardingCalendarWhy.expandZh
                )
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .underline()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("onboarding.lichunExpand")

            if showLichunMore {
                Text(OnboardingCalendarWhy.lichunMoreZh)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.65))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("onboarding.lichunMore")
            }
        }
    }

    private var lunarPickers: some View {
        let options = LunarCalendarTable.monthOptions(year: lunarYear)
        let maxDay = LunarCalendarTable.monthDays(
            year: lunarYear,
            month: lunarMonth,
            isLeap: isLeapMonth
        ) ?? 30
        return HStack {
            Picker("年", selection: $lunarYear) {
                ForEach(OnboardingBirthValidation.minYear...OnboardingBirthValidation.maxYear, id: \.self) { y in
                    Text("\(y)").tag(y)
                }
            }
            .pickerStyle(.wheel)
            .accessibilityLabel("農曆年")
            .onChange(of: lunarYear) { _, newYear in
                sanitizeLunarMonthSelection(forYear: newYear)
            }

            Picker("月", selection: lunarMonthOptionBinding(options: options)) {
                ForEach(options) { option in
                    Text(option.labelZh)
                        .tag(option)
                        .accessibilityLabel(option.accessibilityLabelZh)
                }
            }
            .pickerStyle(.wheel)
            .accessibilityLabel(
                isLeapMonth
                    ? "農曆月，閏月"
                    : "農曆月"
            )
            .accessibilityIdentifier("onboarding.lunarMonth")

            Picker("日", selection: $lunarDay) {
                ForEach(1...maxDay, id: \.self) { d in
                    Text("\(d)").tag(d)
                }
            }
            .pickerStyle(.wheel)
            .accessibilityLabel("農曆日")
        }
        .frame(height: 160)
        .colorScheme(.dark)
        .accessibilityIdentifier("onboarding.lunarPickers")
    }

    private func lunarMonthOptionBinding(
        options: [LunarMonthOption]
    ) -> Binding<LunarMonthOption> {
        Binding(
            get: {
                let current = LunarMonthOption(month: lunarMonth, isLeap: isLeapMonth)
                if options.contains(current) { return current }
                return options.first ?? LunarMonthOption(month: 1, isLeap: false)
            },
            set: { option in
                lunarMonth = option.month
                let wasLeap = isLeapMonth
                isLeapMonth = option.isLeap
                let maxDay = LunarCalendarTable.monthDays(
                    year: lunarYear,
                    month: option.month,
                    isLeap: option.isLeap
                ) ?? 30
                if lunarDay > maxDay { lunarDay = maxDay }
                if option.isLeap, !wasLeap {
                    AnalyticsService.shared.trackOnboardingLeapMonthUsed(
                        step: birthDateStepIndex,
                        year: lunarYear,
                        month: option.month
                    )
                }
            }
        )
    }

    private func sanitizeLunarMonthSelection(forYear year: Int) {
        let options = LunarCalendarTable.monthOptions(year: year)
        let current = LunarMonthOption(month: lunarMonth, isLeap: isLeapMonth)
        if !options.contains(current) {
            let fallback = options.first { $0.month == lunarMonth && !$0.isLeap }
                ?? options.first
                ?? LunarMonthOption(month: 1, isLeap: false)
            lunarMonth = fallback.month
            isLeapMonth = fallback.isLeap
        }
        let maxDay = LunarCalendarTable.monthDays(
            year: year,
            month: lunarMonth,
            isLeap: isLeapMonth
        ) ?? 30
        if lunarDay > maxDay { lunarDay = maxDay }
    }

    /// NS-151 — intercept system switch; remap honestly or confirm before drift.
    private func handleCalendarKindChange(from oldKind: BirthCalendarKind, to newKind: BirthCalendarKind) {
        guard oldKind != newKind, !isApplyingCalendarRemap else { return }
        // Revert segmented control until the user confirms (or apply silently if unchanged).
        isApplyingCalendarRemap = true
        calendarKind = oldKind
        isApplyingCalendarRemap = false

        switch newKind {
        case .lunar:
            let parts = Calendar.current.dateComponents([.year, .month, .day], from: birthDate)
            let sy = parts.year ?? 1990
            let sm = parts.month ?? 1
            let sd = parts.day ?? 1
            guard let lunar = LunarCalendarTable.solarToLunar(year: sy, month: sm, day: sd) else {
                return
            }
            pendingCalendarKind = .lunar
            pendingLunarYear = lunar.year
            pendingLunarMonth = lunar.month
            pendingLunarDay = lunar.day
            pendingIsLeapMonth = lunar.isLeap
            pendingRemapSummary = OnboardingCalendarWhy.remapSummaryZh(
                kind: .lunar,
                year: lunar.year,
                month: lunar.month,
                day: lunar.day,
                isLeap: lunar.isLeap
            )
            // Same civil day always remaps numbers — confirm when display would change.
            let numbersChanged = lunar.year != sy || lunar.month != sm || lunar.day != sd || lunar.isLeap
            if numbersChanged {
                showCalendarRemapConfirm = true
            } else {
                applyPendingCalendarRemap()
            }
        case .solar:
            guard let solar = LunarCalendarTable.lunarToSolar(
                year: lunarYear,
                month: lunarMonth,
                day: lunarDay,
                isLeap: isLeapMonth
            ) else { return }
            var comps = DateComponents()
            comps.year = solar.year
            comps.month = solar.month
            comps.day = solar.day
            guard let date = Calendar.current.date(from: comps) else { return }
            pendingCalendarKind = .solar
            pendingSolarDate = date
            pendingRemapSummary = OnboardingCalendarWhy.remapSummaryZh(
                kind: .solar,
                year: solar.year,
                month: solar.month,
                day: solar.day,
                isLeap: false
            )
            let numbersChanged =
                solar.year != lunarYear || solar.month != lunarMonth || solar.day != lunarDay
            if numbersChanged {
                showCalendarRemapConfirm = true
            } else {
                applyPendingCalendarRemap()
            }
        }
    }

    private func applyPendingCalendarRemap() {
        guard let kind = pendingCalendarKind else { return }
        isApplyingCalendarRemap = true
        calendarKind = kind
        switch kind {
        case .lunar:
            lunarYear = pendingLunarYear
            lunarMonth = pendingLunarMonth
            lunarDay = pendingLunarDay
            isLeapMonth = pendingIsLeapMonth
            if isLeapMonth {
                AnalyticsService.shared.trackOnboardingLeapMonthUsed(
                    step: birthDateStepIndex,
                    year: lunarYear,
                    month: lunarMonth
                )
            }
        case .solar:
            if let date = pendingSolarDate {
                birthDate = date
            }
            isLeapMonth = false
        }
        isApplyingCalendarRemap = false
        pendingCalendarKind = nil
        AnalyticsService.shared.trackOnboardingCalendarSystemSelected(
            step: birthDateStepIndex,
            value: kind.rawValue
        )
    }

    private var birthTimeStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            stepTitle("出生時辰", subtitle: "確切、時辰，或不詳——不詳也能看今日指引。")

            // NS-108 — explicit three-way control (exact / 時辰 / 不詳).
            Picker("時辰精度", selection: $timePrecision) {
                ForEach(BirthTimePrecisionKind.allCases, id: \.self) { kind in
                    Text(kind.labelZh).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .colorScheme(.dark)
            .accessibilityIdentifier("onboarding.timePrecision")
            .accessibilityLabel("出生時辰精度")
            .onChange(of: timePrecision) { _, kind in
                if kind == .unknown {
                    AnalyticsService.shared.trackOnboardingTimePrecisionUnknown()
                } else if kind == .exact {
                    birthHour = selectedShichen.representativeHour
                } else {
                    birthHour = selectedShichen.representativeHour
                    birthMinute = 0
                }
            }

            if timePrecision == .unknown {
                Text(BirthTimeHonestyPolicy.unknownTimeLabelZh)
                    .font(NorthStarType.display(28, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier("onboarding.timeUnknownLabel")
                    .accessibilityLabel("時辰不詳")
                Text("不會用正午或某個時辰假裝你選過。今日以日主為主；之後可用定盤再確認。")
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.65))
                    .lineSpacing(4)
                    .accessibilityIdentifier("onboarding.timeUnknownHonesty")
            } else if timePrecision == .shichen {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 10)], spacing: 10) {
                    ForEach(Shichen.all) { item in
                        Button {
                            selectedShichen = item
                            birthHour = item.representativeHour
                            birthMinute = 0
                        } label: {
                            VStack(spacing: 4) {
                                Text(item.branchZh)
                                    .font(NorthStarType.display(22, weight: .medium))
                                Text(item.hourRangeLabelZh)
                                    .font(NorthStarType.caption(10))
                                    .opacity(0.7)
                            }
                            .foregroundStyle(
                                selectedShichen.id == item.id
                                    ? Color.northStarParchment
                                    : Color.northStarParchment.opacity(0.45)
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(
                                        selectedShichen.id == item.id
                                            ? Color.northStarCinnabar
                                            : Color.northStarParchment.opacity(0.15),
                                        lineWidth: selectedShichen.id == item.id ? 1.5 : 1
                                    )
                            )
                        }
                        .accessibilityLabel("\(item.branchZh)時 \(item.hourRangeLabelZh)")
                    }
                }
                Text("已選 \(selectedShichen.branchZh)時（\(selectedShichen.hourRangeLabelZh)）")
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarParchment.opacity(0.65))
            } else {
                HStack {
                    Picker("時", selection: $birthHour) {
                        ForEach(0..<24, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.wheel)
                    .onChange(of: birthHour) { _, hour in
                        selectedShichen = Shichen.containing(hour: hour)
                    }
                    Text("時").foregroundStyle(Color.northStarGold)
                    Picker("分", selection: $birthMinute) {
                        ForEach(0..<60, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
                    }
                    .pickerStyle(.wheel)
                    Text("分").foregroundStyle(Color.northStarGold)
                }
                .frame(height: 120)
                .colorScheme(.dark)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 24)
    }

    private var cityStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            stepTitle(OnboardingCityWhy.titleZh, subtitle: OnboardingCityWhy.whyZh)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(OnboardingCityWhy.titleZh)。\(OnboardingCityWhy.whyZh)")
                .accessibilityIdentifier("onboarding.city.why")

            Text(OnboardingCityWhy.whyEn)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityHidden(true)

            // Primary: searchable curated list (offline) — never requires CLLocation.
            CitySearchField(
                query: $cityQuery,
                selected: $city,
                placePrecision: placePrecision,
                onSelect: { item in
                    city = item
                    placePrecision = .exact
                    AnalyticsService.shared.trackOnboardingCitySelected(
                        step: cityStepIndex,
                        cityId: item.id,
                        precision: placePrecision.rawValue
                    )
                }
            )

            // Secondary GPS — convenience only; denial never blocks (NS-137).
            Button {
                Task { await fillCityFromGPS() }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        if isFillingGPS {
                            ProgressView().tint(Color.northStarGold)
                        }
                        Text(OnboardingCityWhy.gpsCTAZh)
                            .font(NorthStarType.body(15, weight: .medium))
                            .foregroundStyle(Color.northStarGold)
                    }
                    Text(OnboardingCityWhy.gpsHintZh)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(isFillingGPS)
            .accessibilityIdentifier("onboarding.city.gps")
            .accessibilityLabel(OnboardingCityWhy.gpsCTAZh)
            .accessibilityHint(OnboardingCityWhy.gpsHintZh)

            Button {
                skipCityPlace()
            } label: {
                Text(BirthPlaceHonestyCopy.skipCTAZh)
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarParchment.opacity(0.75))
            }
            .accessibilityIdentifier("onboarding.city.skip")
            .accessibilityLabel(BirthPlaceHonestyCopy.skipCTAZh)

            if BirthPlaceHonestyPolicy.requiresHonesty(placePrecision) {
                Text(BirthPlaceHonestyCopy.noteZh)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .lineSpacing(3)
                    .accessibilityIdentifier("onboarding.city.honesty")
                    .accessibilityLabel(BirthPlaceHonestyCopy.noteZh)
            }

            Text(Brand.privacyPromiseZh)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .lineSpacing(3)

            Spacer(minLength: 0)
        }
        .padding(.top, 24)
        .onAppear {
            guard !didTrackCityShown else { return }
            didTrackCityShown = true
            AnalyticsService.shared.trackOnboardingCityShown(step: cityStepIndex)
        }
    }

    private var dingpanStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            DingpanAssistView(
                request: dingpanRequest ?? draftGenerateRequest,
                initialShichen: selectedShichen,
                initialHour: timePrecision == .exact ? birthHour : selectedShichen.representativeHour,
                initialMinute: timePrecision == .exact ? birthMinute : 0,
                showsConfirmButton: false,
                onSelect: { hour, minute, shichen in
                    selectedShichen = shichen
                    birthHour = hour
                    birthMinute = minute
                    timePrecision = minute != 0 ? .exact : .shichen
                },
                onConfirm: { _, _, _ in }
            )

            // NS-86 / NS-93 — interest only; moved off city step (NS-137: no notification chrome there).
            Toggle(isOn: $enableReminders) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("明天提醒我（可略過）")
                        .font(NorthStarType.body(15, weight: .medium))
                        .foregroundStyle(Color.northStarParchment)
                    Text("僅記錄意願 · 不會跳出系統通知對話框")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                }
            }
            .tint(Color.northStarCinnabar)
            .accessibilityIdentifier("onboarding.remindersInterest")
        }
        .padding(.top, 24)
        .onAppear {
            if dingpanRequest == nil {
                dingpanRequest = draftGenerateRequest
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 16) {
            if step > 0 {
                Button("返回") {
                    validationHint = nil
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
                        Text(primaryLabel)
                    }
                }
                .frame(minWidth: 132)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(isSaving || (step == genderStepIndex && !canContinueFromGender && validationHint != nil))
        }
        .padding(24)
    }

    private var primaryLabel: String {
        switch step {
        case 0: return "開始"
        case dingpanStepIndex: return "確認此盤"
        default: return "繼續"
        }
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
            validationHint = nil
            // NS-123 — selection telemetry with step index (engine value only).
            AnalyticsService.shared.trackOnboardingGenderSelected(
                step: genderStepIndex,
                value: value
            )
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
        .accessibilityLabel("\(OnboardingGenderWhy.titleZh)，\(label)")
        .accessibilityHint(OnboardingGenderWhy.whyZh)
    }

    private var solarDateRange: ClosedRange<Date> {
        let cal = Calendar.current
        let start = cal.date(from: DateComponents(year: OnboardingBirthValidation.minYear, month: 1, day: 1))!
        let end = cal.date(from: DateComponents(year: OnboardingBirthValidation.maxYear, month: 12, day: 31))!
        return start...end
    }

    private func draftBirthYMD() -> (year: Int, month: Int, day: Int) {
        if calendarKind == .solar {
            let parts = Calendar.current.dateComponents([.year, .month, .day], from: birthDate)
            return (
                OnboardingBirthValidation.clampYear(parts.year ?? 1990),
                parts.month ?? 1,
                parts.day ?? 1
            )
        }
        return (
            OnboardingBirthValidation.clampYear(lunarYear),
            lunarMonth,
            lunarDay
        )
    }

    private func primaryAction() {
        // NS-123 — gender required at step 3 (after birth date); kind hint, no shame.
        if step == genderStepIndex, !OnboardingBirthValidation.isGenderSelected(gender) {
            validationHint = OnboardingGenderWhy.validationHintZh
            return
        }
        // After 定盤 → 「排盤中」(NS-150) → dual chart reveal (NS-24), not yet Home.
        if step == dingpanStepIndex {
            Task { await beginReveal() }
            return
        }
        // NS-137 — leaving city with unknown precision counts as honest skip (no silent invent).
        if step == cityStepIndex, BirthPlaceHonestyPolicy.requiresHonesty(placePrecision) {
            city = .unknown
            if !didTrackCitySkipped {
                didTrackCitySkipped = true
                AnalyticsService.shared.trackOnboardingCitySkipped(step: cityStepIndex)
            }
        }
        // NS-108 — unknown time skips 定盤 (soft refine later via Profile).
        // City remains step 5 after NS-123 reorder (Date=2 · Gender=3 · Time=4 · City=5).
        if step == cityStepIndex, BirthTimeHonestyPolicy.shouldSkipOnboardingDingpan(timePrecision) {
            validationHint = nil
            if cityStepIndex >= OnboardingDraft.minResumeStep {
                persistInProgressDraft(at: cityStepIndex)
            }
            Task { await beginReveal() }
            return
        }
        if step < dingpanStepIndex {
            validationHint = nil
            if step + 1 == dingpanStepIndex {
                dingpanRequest = draftGenerateRequest
            }
            let next = step + 1
            withAnimation(.easeInOut(duration: 0.28)) { step = next }
            // NS-122 — persist draft once past Welcome (and on each later advance).
            if next >= OnboardingDraft.minResumeStep {
                persistInProgressDraft(at: next)
            }
            return
        }
    }

    /// Explicit 「暫時略過」 — reduced precision honesty (NS-137).
    private func skipCityPlace() {
        city = .unknown
        placePrecision = .unknown
        cityQuery = ""
        if !didTrackCitySkipped {
            didTrackCitySkipped = true
            AnalyticsService.shared.trackOnboardingCitySkipped(step: cityStepIndex)
        }
    }

    /// Optional one-shot GPS → nearest curated city (NS-137); denial never blocks.
    @MainActor
    private func fillCityFromGPS() async {
        AnalyticsService.shared.trackOnboardingCityGPSTapped(step: cityStepIndex)
        isFillingGPS = true
        defer { isFillingGPS = false }
        #if canImport(CoreLocation)
        let filler = BirthPlaceGPSFiller()
        switch await filler.fillNearestCity() {
        case .city(let nearest):
            city = nearest
            placePrecision = .approx
            cityQuery = nearest.nameZh
            AnalyticsService.shared.trackOnboardingCitySelected(
                step: cityStepIndex,
                cityId: nearest.id,
                precision: placePrecision.rawValue
            )
        case .denied:
            AnalyticsService.shared.trackOnboardingCityGPSDenied(step: cityStepIndex)
        case .failed:
            break
        }
        #else
        AnalyticsService.shared.trackOnboardingCityGPSDenied(step: cityStepIndex)
        #endif
    }

    // MARK: - NS-122 draft resume

    /// Cold launch: offer 「接著排盤」 when an on-device draft exists (no account required).
    private func offerDraftResumeIfNeeded() {
        guard OnboardingDraftStore.shouldOfferResume(hasCompletedOnboarding: false) else {
            showDraftResume = false
            return
        }
        showDraftResume = true
        if !didTrackResumeShown, let draft = OnboardingDraftStore.draft() {
            didTrackResumeShown = true
            AnalyticsService.shared.trackOnboardingResumeShown(step: draft.lastStep)
        }
    }

    /// Restore fields and land on the last incomplete capture step.
    private func continueFromDraft() {
        guard let draft = OnboardingDraftStore.draft() else {
            showDraftResume = false
            return
        }
        applyDraft(draft)
        AnalyticsService.shared.trackOnboardingResumeContinued(step: draft.lastStep)
        withAnimation(.easeInOut(duration: reduceMotion ? 0.01 : 0.28)) {
            showDraftResume = false
            step = OnboardingDraft.clampedStep(draft.lastStep)
        }
    }

    /// Discard draft and return to Splash — no shame copy.
    private func restartFromDraft() {
        OnboardingDraftStore.discard()
        AnalyticsService.shared.trackOnboardingResumeRestarted()
        resetCaptureFieldsToDefaults()
        didTrackGenderShown = false
        didTrackCityShown = false
        didTrackCitySkipped = false
        withAnimation(.easeInOut(duration: reduceMotion ? 0.01 : 0.28)) {
            showDraftResume = false
            step = 0
            appear = true
        }
    }

    private func applyDraft(_ draft: OnboardingDraft) {
        displayName = draft.displayName
        gender = draft.gender
        calendarKind = BirthCalendarKind(rawValue: draft.calendarKind) ?? .solar
        birthDate = Date(timeIntervalSinceReferenceDate: draft.birthDateEpoch)
        lunarYear = draft.lunarYear
        lunarMonth = draft.lunarMonth
        lunarDay = draft.lunarDay
        isLeapMonth = draft.isLeapMonth
        timePrecision = BirthTimePrecisionKind(rawValue: draft.timePrecision) ?? .shichen
        birthHour = draft.birthHour
        birthMinute = draft.birthMinute
        selectedShichen = OnboardingDraftStore.resolveShichen(id: draft.shichenId)
        city = OnboardingDraftStore.resolveCity(id: draft.cityId)
        placePrecision = OnboardingDraftStore.resolvePlacePrecision(raw: draft.placePrecision)
        cityQuery = city.isUnknown ? "" : city.nameZh
        dingpanRequest = nil
        validationHint = nil
    }

    private func resetCaptureFieldsToDefaults() {
        displayName = ""
        gender = ""
        calendarKind = .solar
        birthDate = Calendar.current.date(from: DateComponents(year: 1990, month: 5, day: 15)) ?? .now
        lunarYear = 1990
        lunarMonth = 5
        lunarDay = 15
        isLeapMonth = false
        selectedShichen = Shichen.containing(hour: 12)
        timePrecision = .shichen
        birthHour = 12
        birthMinute = 0
        city = .unknown
        placePrecision = .unknown
        cityQuery = ""
        enableReminders = false
        dingpanRequest = nil
        validationHint = nil
        pendingProfile = nil
        dualLensContent = nil
        climaxContent = nil
    }

    /// Write on-device draft (UserDefaults) — no account / cloud.
    private func persistInProgressDraft(at stepIndex: Int) {
        OnboardingDraftStore.save(
            displayName: displayName,
            gender: gender,
            calendarKind: calendarKind,
            birthDate: birthDate,
            lunarYear: lunarYear,
            lunarMonth: lunarMonth,
            lunarDay: lunarDay,
            isLeapMonth: isLeapMonth,
            timePrecision: timePrecision,
            birthHour: birthHour,
            birthMinute: birthMinute,
            shichen: selectedShichen,
            city: city,
            placePrecision: placePrecision,
            lastStep: stepIndex
        )
        AnalyticsService.shared.trackOnboardingDraftSaved(step: stepIndex)
    }

    /// Persist draft profile (onboarding incomplete), then 「排盤中」 + generate charts (NS-150 → NS-24).
    @MainActor
    private func beginReveal() async {
        guard OnboardingBirthValidation.isGenderSelected(gender) else {
            validationHint = OnboardingGenderWhy.validationHintZh
            step = genderStepIndex
            return
        }
        isSaving = true
        defer { isSaving = false }

        let profile = makeDraftProfile(markComplete: false)
        if pendingProfile == nil {
            modelContext.insert(profile)
            pendingProfile = profile
        } else if let pending = pendingProfile {
            copyBirthFields(from: profile, onto: pending)
        }
        if let pending = pendingProfile, let natal = NatalBaZiCaster.cast(from: pending) {
            NatalBaZiCaster.persist(natal, onto: pending)
        }
        try? modelContext.save()

        // NS-50 — birth data submitted before dual-chart reveal.
        AnalyticsService.shared.trackBirthSubmit(
            calendarKind: calendarKind.rawValue,
            precision: timePrecision.rawValue
        )

        let cityHint = BirthPlaceHonestyPolicy.requiresHonesty(placePrecision)
            ? nil
            : (city.isUnknown ? nil : city.nameZh)
        chartBuildingController.start(cityNameZh: cityHint)
        withAnimation(.easeInOut(duration: reduceMotion ? 0.01 : 0.28)) {
            step = buildingChartsStep
        }
        await runRevealGeneration(forceRetry: false)
    }

    @MainActor
    private func runRevealGeneration(forceRetry: Bool) async {
        guard let profile = pendingProfile else { return }
        if forceRetry {
            let cityHint = BirthPlaceHonestyPolicy.requiresHonesty(placePrecision)
                ? nil
                : (city.isUnknown ? nil : city.nameZh)
            chartBuildingController.retry(cityNameZh: cityHint)
            if step != buildingChartsStep {
                withAnimation(.easeInOut(duration: reduceMotion ? 0.01 : 0.28)) {
                    step = buildingChartsStep
                }
            }
        }

        let ok = await environment.generateChart(for: profile)
        let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart)
            ?? NatalBaZiCaster.cast(from: profile)

        if let content = DualChartRevealContent.from(
            chart: environment.chart,
            natal: natal,
            precision: timePrecision
        ) {
            await chartBuildingController.markReady(reduceMotion: reduceMotion)
            revealController.present(content: content)
            withAnimation(.easeInOut(duration: reduceMotion ? 0.01 : 0.28)) {
                step = revealStep
            }
            return
        }

        let message = environment.chartError
            ?? (ok ? "無法解析命盤" : "網路或伺服器暫時無法排盤")
        // Offline natal still lets the user finish onboarding.
        if let natal, let offline = DualChartRevealContent.from(
            chart: nil,
            natal: natal,
            precision: timePrecision
        ) {
            await chartBuildingController.markReady(reduceMotion: reduceMotion)
            revealController.present(content: offline)
            withAnimation(.easeInOut(duration: reduceMotion ? 0.01 : 0.28)) {
                step = revealStep
            }
            return
        }
        chartBuildingController.markFailed(message: message)
        // Keep DualChartRevealController in sync if the host later lands on reveal error.
        revealController.fail(message)
    }

    /// NS-136 — leave dual-chart reveal for the finite 「兩種視角」 beat (before NS-92).
    @MainActor
    private func advanceToDualLens() {
        let reveal = revealController.content
        dualLensContent = OnboardingDualLensBuilder.make(
            identitySummary: reveal?.identitySummary
                ?? DualIdentitySummary.productSpecExample
        )
        withAnimation(.easeInOut(duration: reduceMotion ? 0.01 : 0.28)) {
            step = dualLensStep
        }
    }

    /// NS-92 — leave dual-lens beat for the calm climax (identity + Daily CTA).
    @MainActor
    private func advanceToClimax() {
        let reveal = revealController.content
        climaxContent = OnboardingClimaxBuilder.make(
            identitySummary: reveal?.identitySummary
                ?? DualIdentitySummary.productSpecExample,
            dayMaster: reveal?.dayMaster ?? "",
            precision: timePrecision
        )
        withAnimation(.easeInOut(duration: reduceMotion ? 0.01 : 0.28)) {
            step = climaxStep
        }
    }

    /// Mark onboarding complete after climax / optional friends teaser (NS-24 + NS-92 + NS-93).
    ///
    /// - Parameters:
    ///   - routeToDaily: Primary CTA lands on free 每日.
    ///   - friendsOutcome: Skip is first-class; start never auto-requests contacts.
    ///   - friendsSource: Analytics provenance for friends skip/start.
    ///   - routeToProfileDingpan: Soft NS-108 refine CTA → Profile (NS-23 entry).
    ///
    /// Never calls the OS notification auth API (NS-86 owns that dialog).
    @MainActor
    private func finishOnboarding(
        routeToDaily: Bool,
        friendsOutcome: OnboardingFriendsOutcome,
        friendsSource: String,
        routeToProfileDingpan: Bool = false
    ) async {
        guard let profile = pendingProfile else { return }
        isSaving = true
        defer { isSaving = false }

        if routeToProfileDingpan {
            AnalyticsService.shared.trackOnboardingDingpanInviteTap(source: "onboarding_climax")
        }

        if routeToDaily {
            AnalyticsService.shared.trackOnboardingToDailyTap()
            if timePrecision == .unknown {
                AnalyticsService.shared.trackOnboardingUnknownToDaily()
            }
        }

        switch friendsOutcome {
        case .skipped:
            AnalyticsService.shared.trackOnboardingFriendsSkipped(source: friendsSource)
        case .started:
            AnalyticsService.shared.trackOnboardingFriendsStarted(source: friendsSource)
        }

        profile.hasCompletedOnboarding = true
        profile.isPrimary = true
        profile.relationshipLabel = "自己"
        // NS-122 — clear mid-flow draft atomically with completed profile save.
        OnboardingDraftStore.clear()
        try? modelContext.save()

        // NS-86 / NS-93 — persist interest only; OS dialog waits for post-value soft-ask.
        NotificationPermissionCoordinator.markInterestedInReminders(enableReminders)
        // Do not call the OS authorization API on onboarding finish (soft-ask owns that).
        // NS-93 — assert zero OS prompts from this path (QA: status stays notDetermined).
        AnalyticsService.shared.trackOnboardingOsPermissionBlocked()
        // NS-92 / NS-93 — climax exit never presents a hard paywall or mandatory friends gate.
        // Address-book sync stays opt-in later (NS-90); never auto-prompted here.

        if routeToProfileDingpan {
            // Soft refine — Profile hosts 定盤 (NS-23); invitational, not a gate.
            navigation.selectedTab = .profile
        } else if routeToDaily {
            // Land on free 每日 (NS-32) with onboarding_wow source — not empty Home chrome.
            navigation.selectedTab = .daily
            AnalyticsService.shared.trackDailyOpen(source: OnboardingClimaxContent.dailySource)
        } else if friendsOutcome == .started {
            // Optional invite path — 合盤 tab; contacts stay opt-in (NS-90).
            navigation.selectedTab = .match
        }

        // Best-effort sync if reveal used offline content.
        if environment.chart == nil {
            await environment.syncChartIfPossible(for: profile)
        }
    }

    private func makeDraftProfile(markComplete: Bool) -> LocalUserProfile {
        let ymd = draftBirthYMD()
        let clock = BirthTimeHonestyPolicy.engineClock(
            precision: timePrecision,
            exactHour: birthHour,
            exactMinute: birthMinute,
            shichen: selectedShichen
        )

        let profile = LocalUserProfile(
            displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines),
            gender: gender,
            birthYear: ymd.year,
            birthMonth: ymd.month,
            birthDay: ymd.day,
            birthHour: clock.hour,
            birthMinute: clock.minute,
            calendarKind: calendarKind.rawValue,
            isLeapMonth: calendarKind == .lunar && isLeapMonth,
            birthTimePrecision: timePrecision.rawValue
        )
        profile.apply(city: city, placePrecision: placePrecision)
        profile.hasCompletedOnboarding = markComplete
        profile.isPrimary = true
        profile.relationshipLabel = "自己"
        return profile
    }

    private func copyBirthFields(from source: LocalUserProfile, onto target: LocalUserProfile) {
        target.displayName = source.displayName
        target.gender = source.gender
        target.birthYear = source.birthYear
        target.birthMonth = source.birthMonth
        target.birthDay = source.birthDay
        target.birthHour = source.birthHour
        target.birthMinute = source.birthMinute
        target.calendarKind = source.calendarKind
        target.isLeapMonth = source.isLeapMonth
        target.birthTimePrecision = source.birthTimePrecision
        target.cityId = source.cityId
        target.cityNameZh = source.cityNameZh
        target.latitude = source.latitude
        target.longitude = source.longitude
        target.timezoneName = source.timezoneName
        target.birthPlacePrecision = source.birthPlacePrecision
    }
}

#Preview {
    OnboardingView()
        .environmentObject(
            AppEnvironment(
                stage: .dev,
                apiBaseURL: URL(string: "http://127.0.0.1:8000")!
            )
        )
        .environmentObject(AppNavigationStore())
        .environmentObject(AppPreferencesStore())
        .modelContainer(for: LocalUserProfile.self, inMemory: true)
}
