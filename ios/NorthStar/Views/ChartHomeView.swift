import SwiftUI
import SwiftData

/// 命盤 — dual summary + 八字/紫微 toggle (Co-Star restraint × 水墨).
struct ChartHomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Query private var profiles: [LocalUserProfile]
    @State private var system: ChartSystem = .bazi
    @State private var appear = false
    @State private var lastBirthFingerprint: String = ""

    private var profile: LocalUserProfile? { profiles.first }

    enum ChartSystem: String, CaseIterable {
        case bazi = "八字"
        case ziwei = "紫微"
    }

    /// 雙盤 identity always at top of 命盤 (NS-26).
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
                InkWashBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        header
                        // Spec §3.3 — 雙盤 Summary Card always visible at top.
                        if let dualIdentity {
                            DualIdentityCard(identity: dualIdentity, appear: appear)
                        }
                        if let chart = environment.chart {
                            systemPicker
                            switch system {
                            case .bazi: baziSection(chart.bazi)
                            case .ziwei: ziweiSection(chart.ziwei)
                            }
                        } else if let profile {
                            offline(profile)
                        }
                        if let err = environment.chartError, environment.chart == nil {
                            Text(err)
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarCinnabar)
                        }
                    }
                    .padding(22)
                    .padding(.bottom, 40)
                    .opacity(appear ? 1 : 0)
                    .offset(y: appear ? 0 : 12)
                }
            }
            .navigationBarHidden(true)
            .task {
                withAnimation(.easeOut(duration: 0.7)) { appear = true }
                lastBirthFingerprint = birthFingerprint
                if let profile {
                    await environment.syncChartIfPossible(for: profile)
                }
            }
            .onChange(of: birthFingerprint) { _, newValue in
                // Re-resolve identity when birth fields change (定盤 / profile edits).
                guard !newValue.isEmpty,
                      !lastBirthFingerprint.isEmpty,
                      newValue != lastBirthFingerprint
                else {
                    lastBirthFingerprint = newValue
                    return
                }
                lastBirthFingerprint = newValue
                guard let profile else { return }
                Task { await environment.applyBirthDataChange(on: profile) }
            }
        }
    }

    /// Triggers identity refresh when birth data that affects 排盤 changes.
    private var birthFingerprint: String {
        profile.map { DualIdentitySummary.birthFingerprint(for: $0) } ?? ""
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("命盤")
                    .font(NorthStarType.display(34))
                    .foregroundStyle(Color.northStarParchment)
                Text("八字 + 紫微")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                    .tracking(2)
            }
            Spacer()
            Button("同步") { Task { await regenerate() } }
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarCinnabar)
                .disabled(environment.isGeneratingChart || profile == nil)
        }
    }

    private var systemPicker: some View {
        HStack(spacing: 0) {
            ForEach(ChartSystem.allCases, id: \.self) { item in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { system = item }
                } label: {
                    Text(item.rawValue)
                        .font(NorthStarType.body(15, weight: .semibold))
                        .foregroundStyle(system == item ? Color.northStarParchment : Color.northStarParchment.opacity(0.4))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(system == item ? Color.northStarCinnabar : Color.clear)
                                .frame(height: 2)
                        }
                }
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.northStarParchment.opacity(0.1)).frame(height: 1)
        }
    }

    private func offline(_ profile: LocalUserProfile) -> some View {
        let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart)
        return VStack(alignment: .leading, spacing: 16) {
            Text(natal == nil ? "雙盤尚未同步" : "離線八字")
                .font(NorthStarType.display(28))
                .foregroundStyle(Color.northStarParchment)
            Text("每日指引已依生日排盤。連線後點「同步」，可升級完整八字細項與紫微十二宮。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .lineSpacing(5)

            if let natal {
                Text("四柱（裝置計算）")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(2)
                HStack(spacing: 10) {
                    pillar("年", natal.yearLabel)
                    pillar("月", natal.monthLabel)
                    pillar("日", natal.dayLabel)
                    pillar("時", natal.hourLabel)
                }
                NatalLifeBriefSection(brief: NatalLifeBriefEngine.brief(for: natal))
                    .padding(.top, 12)
                ChartPatternSection(snapshot: ChartPatternEngine.snapshot(for: natal))
                    .padding(.top, 8)
                ShenShaSection(hits: ShenShaEngine.annotate(natal: natal))
                    .padding(.top, 8)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("出生摘要")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(2)
                Text("\(profile.birthYear).\(profile.birthMonth).\(profile.birthDay)  \(String(format: "%02d:%02d", profile.birthHour, profile.birthMinute))")
                    .font(NorthStarType.display(22, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                Text("\(profile.cityNameZh)  ·  \(profile.gender == "male" ? "男" : "女")")
                    .font(NorthStarType.body(14))
                    .foregroundStyle(Color.northStarParchment.opacity(0.7))
            }
            .padding(.top, 8)
            Text(environment.chartSyncLabel)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
            if environment.isGeneratingChart {
                ProgressView("排盤中…")
                    .tint(Color.northStarCinnabar)
                    .foregroundStyle(Color.northStarParchment)
            }
        }
    }

    private func baziSection(_ bazi: BaziChartPayload) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("四柱")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
            HStack(spacing: 10) {
                pillar("年", bazi.labels.year)
                pillar("月", bazi.labels.month)
                pillar("日", bazi.labels.day)
                pillar("時", bazi.labels.hour)
            }
            if let strength = bazi.elementStrength?.strengthLabelZh {
                Text("日主氣象  ·  \(strength)")
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment)
            }
            if let lunar = bazi.birth?.lunar?.labelZh {
                Text(lunar)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
            }
            if let ratios = bazi.elementStrength?.fiveElements?.ratiosZh {
                Text("五行")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(3)
                    .padding(.top, 4)
                ForEach(Array(ratios.keys.sorted()), id: \.self) { key in
                    let value = ratios[key] ?? 0
                    HStack(spacing: 10) {
                        Text(key)
                            .font(NorthStarType.body(14, weight: .medium))
                            .frame(width: 22, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(Color.northStarParchment.opacity(0.08))
                                Rectangle()
                                    .fill(Color.northStarCinnabar.opacity(0.9))
                                    .frame(width: max(3, geo.size.width * value))
                            }
                        }
                        .frame(height: 3)
                        Text("\(Int((value * 100).rounded()))")
                            .font(NorthStarType.caption(12))
                            .monospacedDigit()
                            .frame(width: 28, alignment: .trailing)
                    }
                    .foregroundStyle(Color.northStarParchment)
                }
            }
            if let profile,
               let brief = NatalLifeBriefEngine.brief(for: profile, cachedChart: environment.chart) {
                NatalLifeBriefSection(brief: brief)
                    .padding(.top, 12)
            }
            if let profile,
               let natal = NatalBaZiCaster.resolve(for: profile, cachedChart: environment.chart) {
                ChartPatternSection(snapshot: ChartPatternEngine.snapshot(for: natal))
                    .padding(.top, 8)
                ShenShaSection(hits: ShenShaEngine.annotate(natal: natal))
                    .padding(.top, 8)
            }
        }
    }

    private func pillar(_ title: String, _ value: String) -> some View {
        VStack(spacing: 10) {
            Text(title)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.8))
            Text(value)
                .font(NorthStarType.display(22, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .overlay(Rectangle().stroke(Color.northStarGold.opacity(0.2), lineWidth: 1))
    }

    private func ziweiSection(_ ziwei: ZiWeiChartPayload) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if let ju = ziwei.wuxingJu?.nameZh {
                Text(ju)
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarCinnabar)
            }
            Text("十二宮")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                ForEach(ziwei.palaces) { palace in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(palace.name)
                                .font(NorthStarType.caption(11))
                                .foregroundStyle(palace.isLife ? Color.northStarCinnabar : Color.northStarGold)
                            Spacer()
                            Text(palace.branch)
                                .font(NorthStarType.caption(10))
                                .foregroundStyle(Color.northStarParchment.opacity(0.5))
                        }
                        Text(palace.stars.map(\.nameZh).joined(separator: " "))
                            .font(NorthStarType.caption(10))
                            .foregroundStyle(Color.northStarParchment.opacity(0.9))
                            .lineLimit(3)
                            .frame(maxWidth: .infinity, minHeight: 34, alignment: .topLeading)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
                    .overlay(
                        Rectangle().stroke(
                            palace.isLife ? Color.northStarCinnabar.opacity(0.7) : Color.northStarGold.opacity(0.18),
                            lineWidth: palace.isLife ? 1.2 : 1
                        )
                    )
                }
            }
            if let transforms = ziwei.sihua?.transforms, !transforms.isEmpty {
                Text("生年四化")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(3)
                    .padding(.top, 6)
                ForEach(Array(transforms.enumerated()), id: \.offset) { _, t in
                    Text("\(t.kindZh ?? "")  ·  \(t.starNameZh ?? "")")
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment)
                }
            }
        }
    }

    @MainActor
    private func regenerate() async {
        guard let profile else { return }
        _ = await environment.generateChart(for: profile)
    }
}
