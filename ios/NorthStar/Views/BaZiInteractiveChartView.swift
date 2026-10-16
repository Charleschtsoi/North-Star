import SwiftUI

/// Interactive 八字 命盤 — pillars, 十神 overlay, 大運 timeline, radar, 神煞 (NS-28).
struct BaZiInteractiveChartView: View {
    let natal: NatalBaZi
    let gender: String
    let birthYear: Int
    let birthMonth: Int
    let birthDay: Int
    let birthHour: Int
    let birthMinute: Int
    /// Optional API ratios; falls back to on-device strength engine.
    var apiFiveElementRatios: [String: Double]? = nil
    var lunarLabelZh: String? = nil
    var dayMasterStrengthLabelZh: String? = nil

    @State private var showTenGods = false
    @State private var selectedDecadeIndex: Int = 0
    @State private var selectedAnnualYear: Int?
    @State private var selectedMonthlyIndex: Int?
    @State private var showPaywall = false
    @EnvironmentObject private var entitlements: EntitlementStore

    private var pattern: ChartPatternEngine.Snapshot {
        ChartPatternEngine.snapshot(for: natal)
    }

    private var ratios: [String: Double] {
        if let api = apiFiveElementRatios, !api.isEmpty { return api }
        return pattern.strength.fiveElements.ratios
    }

    private var timeline: DayunEngine.Timeline {
        DayunEngine.timeline(
            natal: natal,
            gender: gender,
            birthYear: birthYear,
            birthMonth: birthMonth,
            birthDay: birthDay,
            birthHour: birthHour,
            birthMinute: birthMinute
        )
    }

    private var shenShaHits: [ShenShaHit] {
        ShenShaEngine.annotate(natal: natal)
    }

    private var pillars: [(title: String, label: String)] {
        [
            ("年", natal.yearLabel),
            ("月", natal.monthLabel),
            ("日", natal.dayLabel),
            ("時", natal.hourLabel),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            fourPillarsSection
            tenGodsToggle
            dayMasterLine
            if let lunar = lunarLabelZh {
                Text(lunar)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
            }
            WuXingRadarView(ratios: ratios)
            ChartPatternSection(snapshot: pattern)
            dayunSection
            ShenShaSection(hits: shenShaHits)
        }
        .onAppear {
            bootstrapSelection()
        }
        .sheet(isPresented: $showPaywall) {
            SoftPaywallView(highlight: .fullTimelines)
                .environmentObject(entitlements)
        }
        .accessibilityIdentifier("bazi.interactiveChart")
    }

    // MARK: - 四柱 + color-coded 五行

    private var fourPillarsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("四柱")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
            HStack(spacing: 10) {
                ForEach(Array(pillars.enumerated()), id: \.offset) { _, item in
                    colorPillar(title: item.title, label: item.label)
                }
            }
            .accessibilityIdentifier("bazi.fourPillars")
        }
    }

    private func colorPillar(title: String, label: String) -> some View {
        let stem = String(label.prefix(1))
        let branch = String(label.suffix(1))
        let tenGod = TenGods.name(dayMasterStem: natal.dayMasterStem, otherStem: stem)
        return VStack(spacing: 8) {
            Text(title)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.8))
            HStack(spacing: 0) {
                Text(stem)
                    .foregroundStyle(WuXingColors.color(forStemZh: stem))
                Text(branch)
                    .foregroundStyle(WuXingColors.color(forBranchZh: branch))
            }
            .font(NorthStarType.display(22, weight: .medium))
            .accessibilityLabel("\(title)柱\(label)，\(WuXingColors.elementZh(ofStem: stem))\(WuXingColors.elementZh(ofBranch: branch))")
            if showTenGods {
                Text(title == "日" ? "日主" : tenGod)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarCinnabar.opacity(0.9))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .overlay(Rectangle().stroke(Color.northStarGold.opacity(0.2), lineWidth: 1))
        .accessibilityIdentifier("bazi.pillar.\(title)")
    }

    // MARK: - 十神 overlay toggle

    private var tenGodsToggle: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.22)) {
                showTenGods.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                Text(showTenGods ? "隱藏十神" : "顯示十神")
                    .font(NorthStarType.caption(13))
                Text(showTenGods ? "開" : "關")
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(showTenGods ? Color.northStarCinnabar : Color.northStarParchment.opacity(0.45))
            }
            .foregroundStyle(Color.northStarParchment.opacity(0.9))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .overlay(Rectangle().stroke(Color.northStarGold.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("bazi.tenGodsToggle")
        .accessibilityValue(showTenGods ? "顯示中" : "已隱藏")
    }

    private var dayMasterLine: some View {
        let strength = dayMasterStrengthLabelZh ?? pattern.strength.labelZh
        return VStack(alignment: .leading, spacing: 8) {
            Text("日主氣象  ·  \(natal.dayMasterLabelZh)  ·  \(strength)")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment)
            // NS-69 — pillar / 日主 secondary CTA to Explore.
            GlossaryLearnMoreLink(
                term: "日主",
                systemHint: "bazi",
                label: ChartExploreCatalog.learnCTAZh
            )
        }
    }

    // MARK: - 大運 + 流年/流月 drill-down

    private var dayunSection: some View {
        let decades = timeline.decades
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("大運")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(3)
                Spacer()
                Text("\(timeline.directionZh) · 起運約\(formatAge(timeline.startAgeYears))歲")
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.45))
            }

            if entitlements.allows(.fullTimelines) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(decades) { decade in
                            decadeChip(decade, selected: decade.index == selectedDecadeIndex)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .accessibilityIdentifier("bazi.dayunTimeline")

                if let decade = decades.first(where: { $0.index == selectedDecadeIndex }) {
                    drillDown(for: decade)
                }
            } else {
                // Soft gate — natal 四柱 stays free; full 大運 drill-down is premium.
                VStack(alignment: .leading, spacing: 10) {
                    Text("完整大運／流年時間軸屬於星命方案。")
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                    Button {
                        showPaywall = true
                    } label: {
                        Text("查看方案 · \(EntitlementDTO.lockedMonthlyPriceDisplay)")
                            .font(NorthStarType.body(14, weight: .medium))
                            .foregroundStyle(Color.northStarGold)
                    }
                    .accessibilityIdentifier("bazi.dayunPaywall")
                }
                .padding(.vertical, 8)
            }
        }
    }

    private func decadeChip(_ decade: DayunEngine.Decade, selected: Bool) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedDecadeIndex = decade.index
                selectedAnnualYear = nil
                selectedMonthlyIndex = nil
            }
        } label: {
            VStack(spacing: 6) {
                Text(decade.labelZh)
                    .font(NorthStarType.display(18, weight: .medium))
                    .foregroundStyle(selected ? Color.northStarParchment : Color.northStarParchment.opacity(0.75))
                Text(decade.ageRangeZh)
                    .font(NorthStarType.caption(10))
                    .foregroundStyle(Color.northStarGold.opacity(selected ? 0.95 : 0.55))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .overlay(
                Rectangle().stroke(
                    selected ? Color.northStarCinnabar.opacity(0.85) : Color.northStarGold.opacity(0.22),
                    lineWidth: selected ? 1.4 : 1
                )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("bazi.dayun.\(decade.index)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func drillDown(for decade: DayunEngine.Decade) -> some View {
        let annuals = DayunEngine.annuals(for: decade)
        VStack(alignment: .leading, spacing: 12) {
            Text("流年 · \(decade.labelZh)")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(annuals) { annual in
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                selectedAnnualYear = annual.year
                                selectedMonthlyIndex = nil
                            }
                        } label: {
                            VStack(spacing: 4) {
                                Text("\(annual.year)")
                                    .font(NorthStarType.caption(10))
                                    .foregroundStyle(Color.northStarGold.opacity(0.7))
                                Text(annual.labelZh)
                                    .font(NorthStarType.body(14, weight: .medium))
                                    .foregroundStyle(Color.northStarParchment)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .overlay(
                                Rectangle().stroke(
                                    selectedAnnualYear == annual.year
                                        ? Color.northStarCinnabar.opacity(0.8)
                                        : Color.northStarGold.opacity(0.2),
                                    lineWidth: 1
                                )
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("bazi.liunian.\(annual.year)")
                    }
                }
            }
            .accessibilityIdentifier("bazi.liunianDrilldown")

            if let year = selectedAnnualYear,
               let annual = annuals.first(where: { $0.year == year }) {
                liuyueBlock(annual: annual)
            }
        }
    }

    private func liuyueBlock(annual: DayunEngine.Annual) -> some View {
        let months = DayunEngine.monthlies(for: annual)
        return VStack(alignment: .leading, spacing: 10) {
            Text("流月 · \(annual.year)")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(months) { month in
                    Button {
                        selectedMonthlyIndex = month.monthIndex
                    } label: {
                        VStack(spacing: 3) {
                            Text(month.monthNameZh)
                                .font(NorthStarType.caption(10))
                                .foregroundStyle(Color.northStarGold.opacity(0.7))
                            Text(month.labelZh)
                                .font(NorthStarType.body(13, weight: .medium))
                                .foregroundStyle(Color.northStarParchment)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .overlay(
                            Rectangle().stroke(
                                selectedMonthlyIndex == month.monthIndex
                                    ? Color.northStarCinnabar.opacity(0.75)
                                    : Color.northStarGold.opacity(0.18),
                                lineWidth: 1
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("bazi.liuyue.\(month.monthIndex)")
                }
            }
            .accessibilityIdentifier("bazi.liuyueDrilldown")
        }
    }

    private func bootstrapSelection() {
        let age = max(0, Calendar.current.component(.year, from: Date()) - birthYear)
        if let idx = timeline.decadeIndex(containingAge: age) {
            selectedDecadeIndex = idx
        }
    }

    private func formatAge(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
