import SwiftUI

/// Animated dual-chart reveal after onboarding 定盤 (NS-24 / Spec §3.1).
///
/// Stages: loading / error → 八字四柱 card-flip → 紫微十二宮 radial build →
/// summary card (五行 + 命宮主星). Honors `accessibilityReduceMotion`.
struct DualChartRevealView: View {
    @ObservedObject var controller: DualChartRevealController
    var onRetry: () -> Void
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                ScrollView {
                    contentBody
                        .padding(.horizontal, 24)
                        .padding(.vertical, 20)
                }
                footer
                    .padding(24)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            controller.reduceMotion = accessibilityReduceMotion
        }
        .onChange(of: accessibilityReduceMotion) { _, reduce in
            controller.reduceMotion = reduce
        }
        .accessibilityIdentifier("reveal.root")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("命盤生成")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
            Text(headerTitle)
                .font(NorthStarType.display(28))
                .foregroundStyle(Color.northStarParchment)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("reveal.header")
    }

    private var headerTitle: String {
        switch controller.phase {
        case .loading, .idle:
            return "正在排雙盤…"
        case .error:
            return "排盤遇到問題"
        case .baziFlip:
            return "八字四柱"
        case .ziweiBuild:
            return "紫微十二宮"
        case .summary:
            return "你的雙盤摘要"
        }
    }

    @ViewBuilder
    private var contentBody: some View {
        switch controller.phase {
        case .idle, .loading:
            loadingState
        case .error(let message):
            errorState(message)
        case .baziFlip, .ziweiBuild, .summary:
            if let content = controller.content {
                revealStages(content)
            } else {
                loadingState
            }
        }
    }

    private var loadingState: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 48)
            TaijiSpinnerView(size: 56)
            Text("八字 · 紫微 雙盤排盤中")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
            Spacer(minLength: 48)
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("reveal.loading")
    }

    private func errorState(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer(minLength: 36)
            Text(message)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
            Text("可重試同步，或以離線八字繼續。")
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarGold.opacity(0.8))
            Spacer(minLength: 36)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("reveal.error")
    }

    private func revealStages(_ content: DualChartRevealContent) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            baziPillarsSection(content)
            if content.hasZiWei || showsZiWeiSection {
                ziweiBuildSection(content)
            }
            if showsSummary {
                summaryCard(content)
                    .inkDissolve(visible: true)
            }
        }
    }

    private var showsZiWeiSection: Bool {
        switch controller.phase {
        case .ziweiBuild, .summary:
            return true
        default:
            return false
        }
    }

    private var showsSummary: Bool {
        if case .summary = controller.phase { return true }
        return false
    }

    private var visiblePillarCount: Int {
        switch controller.phase {
        case .baziFlip(let count):
            return count
        case .ziweiBuild, .summary:
            return DualChartRevealTiming.pillarCount
        default:
            return controller.reduceMotion ? DualChartRevealTiming.pillarCount : 0
        }
    }

    private var visiblePalaceCount: Int {
        switch controller.phase {
        case .ziweiBuild(let count):
            return count
        case .summary:
            return DualChartRevealTiming.palaceCount
        default:
            return controller.reduceMotion ? DualChartRevealTiming.palaceCount : 0
        }
    }

    // MARK: - 八字四柱 card-flip

    private func baziPillarsSection(_ content: DualChartRevealContent) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("四柱")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
            HStack(spacing: 10) {
                ForEach(Array(content.pillars.enumerated()), id: \.element.id) { index, pillar in
                    flipPillarCard(pillar, revealed: index < visiblePillarCount)
                }
            }
            .accessibilityIdentifier("reveal.baziPillars")
        }
    }

    private func flipPillarCard(_ pillar: DualChartRevealContent.Pillar, revealed: Bool) -> some View {
        let stem = String(pillar.label.prefix(1))
        let branch = String(pillar.label.suffix(1))
        return VStack(spacing: 8) {
            Text(pillar.title)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.8))
            HStack(spacing: 0) {
                Text(stem)
                    .foregroundStyle(WuXingColors.color(forStemZh: stem))
                Text(branch)
                    .foregroundStyle(WuXingColors.color(forBranchZh: branch))
            }
            .font(NorthStarType.display(22, weight: .medium))
            .opacity(revealed ? 1 : 0)
            .frame(height: 28)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .overlay(Rectangle().stroke(Color.northStarGold.opacity(0.25), lineWidth: 1))
        // Card-flip: edge-on (−90°) → face-up (0°); lands upright (NS-24 / InkMotion.pillarFlip).
        .rotation3DEffect(
            .degrees(revealed ? 0 : -90),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.55
        )
        .animation(
            controller.reduceMotion
                ? .none
                : .easeInOut(duration: InkMotion.pillarFlipDuration),
            value: revealed
        )
        .accessibilityIdentifier("motion.pillarFlip")
        .accessibilityIdentifier("reveal.pillar.\(pillar.title)")
        .accessibilityLabel(revealed ? "\(pillar.title)柱\(pillar.label)" : "\(pillar.title)柱未翻開")
    }

    // MARK: - 紫微十二宮 radial build

    private func ziweiBuildSection(_ content: DualChartRevealContent) -> some View {
        let ordered = content.radialPalaceOrder
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("十二宮")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(3)
                if let ju = content.wuxingJuZh {
                    Spacer()
                    Text(ju)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarCinnabar)
                }
            }
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4),
                spacing: 8
            ) {
                ForEach(Array(ordered.enumerated()), id: \.element.id) { index, palace in
                    palaceChip(palace, revealed: index < visiblePalaceCount)
                }
            }
            .accessibilityIdentifier("reveal.ziweiBuild")
        }
    }

    private func palaceChip(_ palace: PalacePayload, revealed: Bool) -> some View {
        VStack(spacing: 4) {
            Text(palace.name)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(revealed ? 0.9 : 0.25))
            Text(palace.branch)
                .font(NorthStarType.display(16, weight: .medium))
                .foregroundStyle(Color.northStarParchment.opacity(revealed ? 1 : 0.15))
            if revealed, let major = palace.stars.first(where: \.isMajor) {
                Text(major.nameZh)
                    .font(NorthStarType.caption(10))
                    .foregroundStyle(Color.northStarCinnabar.opacity(0.9))
                    .lineLimit(1)
            } else {
                Text(" ")
                    .font(NorthStarType.caption(10))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .overlay(
            Rectangle()
                .stroke(
                    Color.northStarGold.opacity(revealed ? 0.35 : 0.12),
                    lineWidth: palace.isLife && revealed ? 1.5 : 1
                )
        )
        .opacity(revealed ? 1 : 0.35)
        .scaleEffect(revealed ? 1 : 0.92)
        .animation(
            controller.reduceMotion
                ? .none
                : .easeOut(duration: DualChartRevealTiming.palaceStagger),
            value: revealed
        )
        .accessibilityIdentifier("reveal.palace.\(palace.name)")
        .accessibilityHidden(!revealed)
    }

    // MARK: - Summary: 五行 + 命宮主星

    private func summaryCard(_ content: DualChartRevealContent) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("雙盤摘要")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
                .accessibilityIdentifier("reveal.summary.eyebrow")

            Text(content.identitySummary)
                .font(NorthStarType.display(28))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("reveal.summary.identity")
                .accessibilityLabel(content.identitySummary)

            Text(mingGongLine(content))
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .accessibilityIdentifier("reveal.summary.mingGong")

            fiveElementsStrip(content.fiveElementRatios)
                .accessibilityIdentifier("reveal.summary.wuxing")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .accessibilityIdentifier("reveal.summary")
    }

    private func mingGongLine(_ content: DualChartRevealContent) -> String {
        // NS-108 — never claim 命宮主星 when identity is day-master / unknown-time led.
        if content.identitySummary.contains("時辰待確認") || content.identitySummary.contains("時辰不詳") {
            return BirthTimeHonestyCopy.chipZh
        }
        if content.mingGongStars.isEmpty {
            return "命宮主星：待同步紫微後補上"
        }
        let joined = DualIdentitySummary.mingLabel(from: content.mingGongStars)
        return "命宮主星：\(joined)"
    }

    private func fiveElementsStrip(_ ratios: [String: Double]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("五行")
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.85))
                .tracking(2)
            HStack(spacing: 8) {
                ForEach(WuXingColors.orderZh, id: \.self) { el in
                    let value = ratios[el] ?? 0
                    VStack(spacing: 6) {
                        Text(el)
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(WuXingColors.color(forElementZh: el))
                        GeometryReader { geo in
                            ZStack(alignment: .bottom) {
                                Rectangle()
                                    .fill(Color.northStarParchment.opacity(0.08))
                                Rectangle()
                                    .fill(WuXingColors.color(forElementZh: el).opacity(0.85))
                                    .frame(height: max(4, geo.size.height * CGFloat(min(max(value, 0), 1))))
                            }
                        }
                        .frame(height: 48)
                        Text("\(Int((value * 100).rounded()))")
                            .font(NorthStarType.caption(10))
                            .foregroundStyle(Color.northStarParchment.opacity(0.45))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 16) {
            if case .error = controller.phase {
                Button("重試") {
                    onRetry()
                }
                .font(NorthStarType.body(16, weight: .medium))
                .foregroundStyle(Color.northStarGold)
                .accessibilityIdentifier("reveal.retry")
            }
            Spacer()
            Button(action: primaryAction) {
                Text(primaryLabel)
                    .frame(minWidth: 132)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(!canContinue)
            .accessibilityIdentifier("reveal.continue")
        }
    }

    private var canContinue: Bool {
        switch controller.phase {
        case .summary, .error:
            return true
        default:
            return false
        }
    }

    private var primaryLabel: String {
        switch controller.phase {
        case .error:
            return "以離線繼續"
        case .summary:
            // NS-92 — reveal hands off to OnboardingClimaxView (今日指引), not Home/friends.
            return "繼續"
        default:
            return "請稍候"
        }
    }

    private func primaryAction() {
        onContinue()
    }
}

#Preview {
    let controller = DualChartRevealController()
    DualChartRevealView(
        controller: controller,
        onRetry: {},
        onContinue: {}
    )
    .onAppear {
        controller.reduceMotion = true
        controller.present(
            content: DualChartRevealContent(
                pillars: [
                    .init(title: "年", label: "庚午"),
                    .init(title: "月", label: "辛巳"),
                    .init(title: "日", label: "庚辰"),
                    .init(title: "時", label: "甲申"),
                ],
                fiveElementRatios: ["金": 0.3, "木": 0.15, "水": 0.2, "火": 0.2, "土": 0.15],
                dayMaster: "庚金",
                mingGongStars: ["紫微", "天府"],
                identitySummary: "庚金 · 紫微天府",
                palaces: [],
                wuxingJuZh: "土五局",
                hasZiWei: false
            )
        )
    }
}
