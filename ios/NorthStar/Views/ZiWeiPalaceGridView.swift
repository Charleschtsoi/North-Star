import SwiftUI

/// Interactive 紫微 十二宮 traditional grid (NS-29 + NS-30 四化 + NS-31 大限).
///
/// Traditional square ring (4×3 outer palaces) + center info panel;
/// 14 majors + MVP 輔/煞 with brightness badges; color-coded 四化 toggles
/// (本命紅 / 大限綠 / 流年藍 / 流月橘) with 「三易合一」 when 流年 is on;
/// horizontal 大限 timeline (same UX as 八字 大運) updates the chart on tap.
struct ZiWeiPalaceGridView: View {
    let ziwei: ZiWeiChartPayload
    /// Overlay bundle (natal + current transit layers). When nil, natal-only from chart.
    var overlayBundle: SiHuaOverlayEngine.Bundle? = nil
    /// Year 天干 for fallback natal 四化 when API omits transforms.
    var yearStemZh: String = "甲"
    var gender: String = "male"
    var birthYear: Int = 1990

    @EnvironmentObject private var entitlements: EntitlementStore
    @State private var selectedStar: StarSelection?
    @State private var selectedPalace: PalacePayload?
    @State private var shimmer = false
    @State private var overlaySelection = SiHuaOverlaySelection.freeDefault
    @State private var showPaywall = false
    @State private var paywallHighlight: PremiumFeature = .sihuaOverlays
    /// 宮干四化 overlay toggle (NS-49) — premium-gated.
    @State private var gongGanEnabled = false
    /// Selected 大限 decade index (NS-31); nil until timeline bootstraps.
    @State private var selectedDaxianIndex: Int?
    @State private var showDaxianAIStub = false

    private var daxianTimeline: DaxianEngine.Timeline {
        DaxianEngine.timeline(
            ziwei: ziwei,
            yearStemZh: yearStemZh,
            gender: gender,
            birthYear: birthYear
        )
    }

    private var selectedDecade: DaxianEngine.Decade? {
        guard let idx = selectedDaxianIndex else { return daxianTimeline.currentDecade }
        return daxianTimeline.decade(at: idx)
    }

    private var resolvedBundle: SiHuaOverlayEngine.Bundle {
        // Always rebuild with selected 大限 so timeline taps update the chart (AC).
        SiHuaOverlayEngine.buildBundle(
            ziwei: ziwei,
            yearStemZh: yearStemZh,
            gender: gender,
            birthYear: birthYear,
            selectedDaxianIndex: selectedDaxianIndex ?? daxianTimeline.currentDecade?.index
        )
    }

    private var isPremiumOverlays: Bool {
        entitlements.allows(.sihuaOverlays)
    }

    private var isPremiumGongGan: Bool {
        entitlements.allows(.gongganSiHua)
    }

    private var isPremiumTimelines: Bool {
        entitlements.allows(.fullTimelines)
    }

    private var gongGanOverlay: GongGanSiHuaEngine.Overlay {
        GongGanSiHuaEngine.build(ziwei: ziwei, yearStemZh: yearStemZh)
    }

    private var byBranch: [Int: PalacePayload] {
        ZiWeiGridLayout.palaceByBranch(ziwei.palaces)
    }

    private var lifePalace: PalacePayload? {
        ziwei.palaces.first(where: \.isLife)
    }

    private var bodyPalace: PalacePayload? {
        ziwei.palaces.first(where: \.isBody)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            sihuaOverlayToggles
            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                let cell = side / CGFloat(ZiWeiGridLayout.gridSize)
                ZStack(alignment: .topLeading) {
                    // Outer 12 palace cells.
                    ForEach(0..<12, id: \.self) { branchIndex in
                        if let cellPos = ZiWeiGridLayout.cell(forBranchIndex: branchIndex),
                           let palace = byBranch[branchIndex] {
                            palaceCell(palace, cellSize: cell)
                                .frame(width: cell, height: cell)
                                .offset(
                                    x: CGFloat(cellPos.col) * cell,
                                    y: CGFloat(cellPos.row) * cell
                                )
                        }
                    }
                    // Center 2×2 info panel.
                    centerPanel
                        .frame(width: cell * 2, height: cell * 2)
                        .offset(x: cell, y: cell)
                }
                .frame(width: side, height: side, alignment: .topLeading)
                .frame(maxWidth: .infinity)
            }
            .aspectRatio(1, contentMode: .fit)
            .accessibilityIdentifier("ziwei.palaceGrid")

            daxianTimelineSection
            activeSihuaFootnote
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                shimmer = true
            }
            // Free tier: keep 本命 on; strip transit layers if entitlement lapsed.
            if !isPremiumOverlays {
                overlaySelection = .freeDefault
            }
            if !isPremiumGongGan {
                gongGanEnabled = false
            }
            bootstrapDaxianSelection()
        }
        .onChange(of: isPremiumOverlays) { _, premium in
            if !premium {
                overlaySelection = .freeDefault
            }
        }
        .onChange(of: isPremiumGongGan) { _, premium in
            if !premium {
                gongGanEnabled = false
            }
        }
        .sheet(item: $selectedStar) { selection in
            StarDetailSheet(selection: selection)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $selectedPalace) { palace in
            PalaceAnalysisSheet(
                palace: palace,
                allPalaces: ziwei.palaces,
                wuxingJu: ziwei.wuxingJu?.nameZh,
                sanYiHeYi: sanYiLabel(for: palace)
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showPaywall) {
            SoftPaywallView(highlight: paywallHighlight)
        }
        .sheet(isPresented: $showDaxianAIStub) {
            DaxianAIStubSheet(decade: selectedDecade)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let ju = ziwei.wuxingJu?.nameZh {
                Text(ju)
                    .font(NorthStarType.body(15, weight: .medium))
                    .foregroundStyle(Color.northStarCinnabar)
            }
            Text("十二宮")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
        }
    }

    // MARK: - 四化 overlay toggles (NS-30)

    private var sihuaOverlayToggles: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("四化疊加")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
            HStack(spacing: 8) {
                ForEach(SiHuaOverlayLayer.allCases) { layer in
                    overlayChip(layer)
                }
                gongGanChip
            }
            .accessibilityIdentifier("ziwei.sihuaOverlayToggles")
            if !isPremiumOverlays || !isPremiumGongGan {
                Text("免費版可看本命四化；流限疊加與宮干四化屬星命方案。")
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.5))
            }
        }
    }

    private var gongGanChip: some View {
        let on = gongGanEnabled
        let locked = !isPremiumGongGan
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                if !isPremiumGongGan {
                    paywallHighlight = .gongganSiHua
                    showPaywall = true
                } else {
                    gongGanEnabled.toggle()
                }
            }
        } label: {
            HStack(spacing: 4) {
                Circle()
                    .fill(Color.northStarGold.opacity(on ? 1 : 0.35))
                    .frame(width: 7, height: 7)
                Text("宮干")
                    .font(NorthStarType.caption(12))
                if locked {
                    Text("鎖")
                        .font(NorthStarType.caption(9))
                        .foregroundStyle(Color.northStarParchment.opacity(0.45))
                }
            }
            .foregroundStyle(on ? Color.northStarGold : Color.northStarParchment.opacity(0.55))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .overlay(
                Rectangle().stroke(
                    on ? Color.northStarGold.opacity(0.75) : Color.northStarGold.opacity(0.25),
                    lineWidth: on ? 1.2 : 0.8
                )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ziwei.gongGanToggle")
        .accessibilityLabel("宮干四化")
    }

    private func overlayChip(_ layer: SiHuaOverlayLayer) -> some View {
        let on = overlaySelection.isOn(layer)
        let locked = layer.requiresPremium && !isPremiumOverlays
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                let result = overlaySelection.toggle(layer, isPremium: isPremiumOverlays)
                if result == .paywall {
                    paywallHighlight = .sihuaOverlays
                    showPaywall = true
                }
            }
        } label: {
            HStack(spacing: 4) {
                Circle()
                    .fill(layer.accentColor.opacity(on ? 1 : 0.35))
                    .frame(width: 7, height: 7)
                Text(layer.titleZh)
                    .font(NorthStarType.caption(12))
                if locked {
                    Text("鎖")
                        .font(NorthStarType.caption(9))
                        .foregroundStyle(Color.northStarParchment.opacity(0.45))
                }
            }
            .foregroundStyle(on ? layer.accentColor : Color.northStarParchment.opacity(0.55))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .overlay(
                Rectangle().stroke(
                    on ? layer.accentColor.opacity(0.75) : Color.northStarGold.opacity(0.25),
                    lineWidth: on ? 1.2 : 0.8
                )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(layer.accessibilityIdentifier)
        .accessibilityValue(on ? "開" : (locked ? "鎖定" : "關"))
        .accessibilityLabel("\(layer.titleZh)四化，\(layer.colorHintZh)")
    }

    // MARK: - Center panel

    private var centerPanel: some View {
        VStack(spacing: 8) {
            Text("北辰")
                .font(NorthStarType.display(18, weight: .semibold))
                .foregroundStyle(Color.northStarParchment)
            if let ju = ziwei.wuxingJu?.nameZh {
                Text(ju)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
            }
            if let life = lifePalace {
                Text("命 · \(life.branch)")
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarCinnabar.opacity(0.9))
            }
            if let body = bodyPalace {
                Text("身 · \(body.branch)")
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.65))
            }
            if let decade = selectedDecade {
                Text("大限 · \(decade.labelZh)")
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(SiHuaOverlayLayer.daxian.accentColor.opacity(0.95))
                    .accessibilityIdentifier("ziwei.centerPanel.daxian")
            }
            let majors = ziwei.mingGongStars.prefix(3).joined(separator: " ")
            if !majors.isEmpty {
                Text(majors)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(8)
        .background(Color.northStarInkElevated.opacity(0.55))
        .overlay(
            Rectangle().stroke(Color.northStarGold.opacity(0.35), lineWidth: 1)
        )
        .accessibilityIdentifier("ziwei.centerPanel")
        .accessibilityLabel("紫微盤中心，\(ziwei.wuxingJu?.nameZh ?? "")，命宮主星 \(ziwei.mingGongStars.joined(separator: " "))")
    }

    // MARK: - Palace cell

    private func palaceCell(_ palace: PalacePayload, cellSize: CGFloat) -> some View {
        let sanYi = sanYiLabel(for: palace)
        let displayName = DaxianEngine.displayPalaceName(
            natalName: palace.name,
            branchIndex: palace.resolvedBranchIndex,
            selectedDecade: selectedDecade
        )
        let isDaxianLife = DaxianEngine.isDaxianLifePalace(
            branchIndex: palace.resolvedBranchIndex,
            selectedDecade: selectedDecade
        )
        return Button {
            selectedPalace = palace
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(displayName)
                        .font(NorthStarType.caption(cellSize < 88 ? 9 : 11))
                        .foregroundStyle(
                            isDaxianLife
                                ? SiHuaOverlayLayer.daxian.accentColor
                                : (palace.isLife ? Color.northStarCinnabar : Color.northStarGold)
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityIdentifier("ziwei.palace.daxianName.\(palace.resolvedBranchIndex)")
                    Spacer(minLength: 0)
                    Text(palace.branch)
                        .font(NorthStarType.caption(9))
                        .foregroundStyle(Color.northStarParchment.opacity(0.45))
                    if palace.isBody {
                        Text("身")
                            .font(NorthStarType.caption(8))
                            .foregroundStyle(Color.northStarGold.opacity(0.8))
                    }
                }
                if let sanYi {
                    Text(sanYi)
                        .font(NorthStarType.caption(cellSize < 88 ? 7 : 8))
                        .foregroundStyle(SiHuaOverlayLayer.liunian.accentColor.opacity(0.9))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .accessibilityIdentifier("ziwei.sanYiHeYi.\(palace.resolvedBranchIndex)")
                }
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(orderedStars(palace.stars)) { star in
                            starGlyph(star, palace: palace, compact: cellSize < 88)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.northStarInk.opacity(0.35))
            .overlay(
                Rectangle().stroke(
                    isDaxianLife
                        ? SiHuaOverlayLayer.daxian.accentColor.opacity(0.85)
                        : (palace.isLife ? Color.northStarCinnabar.opacity(0.75) : Color.northStarGold.opacity(0.2)),
                    lineWidth: (isDaxianLife || palace.isLife) ? 1.2 : 0.8
                )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ziwei.palace.\(palace.name)")
        .accessibilityLabel(sanYi.map { "\(palace.name)，\(palace.branch)，三易合一 \($0)" } ?? "\(palace.name)，\(palace.branch)")
    }

    private func sanYiLabel(for palace: PalacePayload) -> String? {
        SiHuaOverlayEngine.sanYiHeYiLabel(
            branchIndex: palace.resolvedBranchIndex,
            natalName: palace.name,
            bundle: resolvedBundle,
            liunianEnabled: overlaySelection.isOn(.liunian)
        )
    }

    private func orderedStars(_ stars: [PalaceStar]) -> [PalaceStar] {
        stars.sorted { a, b in
            rank(a) < rank(b)
        }
    }

    private func rank(_ star: PalaceStar) -> Int {
        if star.isMajor { return 0 }
        if star.isAuxiliary { return 1 }
        if star.isMalefic { return 2 }
        return 3
    }

    // MARK: - Star glyph + brightness badge

    private func starGlyph(_ star: PalaceStar, palace: PalacePayload, compact: Bool) -> some View {
        let level = star.resolvedBrightnessZh(branch: palace.branch)
        let glowing = StarBrightness.isGlowing(level)
        return Button {
            selectedStar = StarSelection(
                star: star,
                palaceName: palace.name,
                palaceBranch: palace.branch,
                brightnessZh: level
            )
        } label: {
            HStack(spacing: 3) {
                Text(star.nameZh)
                    .font(NorthStarType.caption(compact ? 9 : 10))
                    .foregroundStyle(starNameColor(star))
                    .opacity(StarBrightness.glyphOpacity(for: level))
                    .shadow(
                        color: glowing ? Color.northStarGold.opacity(shimmer ? 0.55 : 0.25) : .clear,
                        radius: glowing ? (shimmer ? 3.5 : 1.5) : 0
                    )
                if let level {
                    Text(level)
                        .font(NorthStarType.caption(7))
                        .foregroundStyle(StarBrightness.badgeColor(for: level))
                        .padding(.horizontal, 2)
                        .overlay(
                            Rectangle()
                                .stroke(StarBrightness.badgeColor(for: level).opacity(0.5), lineWidth: 0.6)
                        )
                        .accessibilityIdentifier("ziwei.brightness.\(star.nameZh)")
                }
                ForEach(overlayMarks(for: star)) { mark in
                    Text(mark.compactGlyph)
                        .font(NorthStarType.caption(7))
                        .foregroundStyle(mark.layer.accentColor.opacity(0.9))
                        .accessibilityIdentifier("ziwei.sihuaMark.\(mark.layer.rawValue).\(star.nameZh)")
                }
                ForEach(gongGanMarks(for: star)) { hit in
                    Text(hit.compactLabel)
                        .font(NorthStarType.caption(7))
                        .foregroundStyle(hit.type.accentColor.opacity(0.95))
                        .accessibilityIdentifier("ziwei.gongGanMark.\(hit.type.rawValue).\(star.nameZh)")
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ziwei.star.\(star.nameZh)")
        .accessibilityLabel("\(star.nameZh)\(level.map { "，\($0)" } ?? "")")
    }

    private func overlayMarks(for star: PalaceStar) -> [SiHuaOverlayMark] {
        SiHuaOverlayEngine.marks(
            forStar: star.nameZh,
            enabled: overlaySelection.enabled,
            bundle: resolvedBundle
        )
    }

    private func gongGanMarks(for star: PalaceStar) -> [GongGanSiHuaEngine.Hit] {
        GongGanSiHuaEngine.marks(
            forStar: star.nameZh,
            overlay: gongGanOverlay,
            enabled: gongGanEnabled && isPremiumGongGan
        )
    }

    private func starNameColor(_ star: PalaceStar) -> Color {
        if star.isMalefic { return Color.northStarParchment.opacity(0.7) }
        if star.isAuxiliary { return Color.northStarGold.opacity(0.9) }
        return Color.northStarParchment
    }

    // MARK: - 大限 timeline (NS-31)

    private var daxianTimelineSection: some View {
        let decades = daxianTimeline.decades
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("大限")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(3)
                Spacer()
                Text("\(daxianTimeline.directionZh) · 起限\(daxianTimeline.startAge)歲")
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.45))
            }

            if isPremiumTimelines {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(decades) { decade in
                            daxianChip(
                                decade,
                                selected: decade.index == (selectedDaxianIndex ?? daxianTimeline.currentDecade?.index)
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
                .accessibilityIdentifier("ziwei.daxianTimeline")

                if let decade = selectedDecade {
                    daxianDetail(for: decade)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("完整大限時間軸屬於星命方案。點選可預覽當前大限命宮。")
                        .font(NorthStarType.body(14))
                        .foregroundStyle(Color.northStarParchment.opacity(0.75))
                    // Free: still show current period highlighted (read-only peek).
                    if let current = daxianTimeline.currentDecade {
                        daxianChip(current, selected: true, tappable: false)
                            .accessibilityIdentifier("ziwei.daxian.currentPeek")
                    }
                    Button {
                        paywallHighlight = .fullTimelines
                        showPaywall = true
                    } label: {
                        Text("查看方案 · \(EntitlementDTO.lockedMonthlyPriceDisplay)")
                            .font(NorthStarType.body(14, weight: .medium))
                            .foregroundStyle(Color.northStarGold)
                    }
                    .accessibilityIdentifier("ziwei.daxianPaywall")
                }
                .padding(.vertical, 8)
            }
        }
    }

    private func daxianChip(
        _ decade: DaxianEngine.Decade,
        selected: Bool,
        tappable: Bool = true
    ) -> some View {
        let content = VStack(spacing: 6) {
            Text(decade.labelZh)
                .font(NorthStarType.display(18, weight: .medium))
                .foregroundStyle(selected ? Color.northStarParchment : Color.northStarParchment.opacity(0.75))
            Text(decade.ageRangeZh)
                .font(NorthStarType.caption(10))
                .foregroundStyle(
                    decade.isCurrent
                        ? SiHuaOverlayLayer.daxian.accentColor.opacity(selected ? 1 : 0.7)
                        : Color.northStarGold.opacity(selected ? 0.95 : 0.55)
                )
            if decade.isCurrent {
                Text("當前")
                    .font(NorthStarType.caption(9))
                    .foregroundStyle(SiHuaOverlayLayer.daxian.accentColor)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .overlay(
            Rectangle().stroke(
                selected
                    ? SiHuaOverlayLayer.daxian.accentColor.opacity(0.9)
                    : Color.northStarGold.opacity(0.22),
                lineWidth: selected ? 1.4 : 1
            )
        )

        return Group {
            if tappable {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedDaxianIndex = decade.index
                        // Ensure 大限 overlay layer is visible when exploring decades.
                        if isPremiumOverlays && !overlaySelection.isOn(.daxian) {
                            _ = overlaySelection.toggle(.daxian, isPremium: true)
                        }
                    }
                } label: {
                    content
                }
                .buttonStyle(.plain)
            } else {
                content
            }
        }
        .accessibilityIdentifier("ziwei.daxian.\(decade.index)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel("大限\(decade.labelZh)，\(decade.ageRangeZh)\(decade.isCurrent ? "，當前" : "")")
    }

    private func daxianDetail(for decade: DaxianEngine.Decade) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("大限命宮 · \(decade.lifeBranchZh) · \(decade.labelZh)")
                .font(NorthStarType.caption(12))
                .foregroundStyle(SiHuaOverlayLayer.daxian.accentColor)
                .tracking(2)
                .accessibilityIdentifier("ziwei.daxian.detail")

            Button {
                if DaxianEngine.AIInterpretationHook.canInvoke(isPremium: isPremiumTimelines) {
                    showDaxianAIStub = true
                } else {
                    paywallHighlight = .fullTimelines
                    showPaywall = true
                }
            } label: {
                HStack(spacing: 6) {
                    Text("AI 解讀此大限")
                        .font(NorthStarType.body(14, weight: .medium))
                    Text("Phase 2")
                        .font(NorthStarType.caption(10))
                        .foregroundStyle(Color.northStarParchment.opacity(0.45))
                }
                .foregroundStyle(Color.northStarGold)
            }
            .accessibilityIdentifier(DaxianEngine.AIInterpretationHook.accessibilityIdentifier)
        }
    }

    private func bootstrapDaxianSelection() {
        if selectedDaxianIndex == nil {
            selectedDaxianIndex = daxianTimeline.currentDecade?.index
                ?? daxianTimeline.decadeIndex(containingAge: daxianTimeline.referenceAge ?? daxianTimeline.startAge)
        }
    }

    // MARK: - 四化 footnote (active layers)

    private var activeSihuaFootnote: some View {
        let active = SiHuaOverlayLayer.allCases.compactMap { layer -> SiHuaOverlayEngine.LayerPayload? in
            guard overlaySelection.isOn(layer) else { return nil }
            return resolvedBundle.payload(for: layer)
        }
        return Group {
            if !active.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(active, id: \.layer) { payload in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(payload.layer.titleZh)四化 · \(payload.label)")
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(payload.layer.accentColor)
                                .tracking(2)
                            ForEach(payload.transforms) { mark in
                                Text("\(mark.kindZh)  ·  \(mark.starNameZh)")
                                    .font(NorthStarType.body(14))
                                    .foregroundStyle(Color.northStarParchment)
                            }
                        }
                    }
                }
                .padding(.top, 4)
                .accessibilityIdentifier("ziwei.sihuaFootnote")
            }
        }
    }
}

// MARK: - Selection models

struct StarSelection: Identifiable, Equatable {
    var id: String { "\(star.nameZh)-\(palaceName)-\(palaceBranch)" }
    let star: PalaceStar
    let palaceName: String
    let palaceBranch: String
    let brightnessZh: String?
}

// MARK: - Star detail sheet

struct StarDetailSheet: View {
    let selection: StarSelection

    private var star: PalaceStar { selection.star }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text(star.nameZh)
                            .font(NorthStarType.display(32))
                            .foregroundStyle(Color.northStarParchment)
                        HStack(spacing: 10) {
                            classBadge
                            if let level = selection.brightnessZh {
                                Text(level)
                                    .font(NorthStarType.caption(13))
                                    .foregroundStyle(StarBrightness.badgeColor(for: level))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .overlay(Rectangle().stroke(StarBrightness.badgeColor(for: level).opacity(0.5), lineWidth: 1))
                            }
                            if let kind = star.sihua?.kindZh {
                                Text(kind)
                                    .font(NorthStarType.caption(13))
                                    .foregroundStyle(Color.northStarCinnabar)
                            }
                        }
                        Text("落於 \(selection.palaceName)（\(selection.palaceBranch)）")
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        InterpretationCardLoader(
                            target: "star",
                            starNameZh: star.nameZh,
                            palaceNameZh: selection.palaceName,
                            palaceBranchZh: selection.palaceBranch,
                            brightnessZh: selection.brightnessZh,
                            sihuaKindZh: star.sihua?.kindZh
                        )
                        Text("此處是星曜在你命盤裡的位置說明，不是吉凶判決。")
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarParchment.opacity(0.45))
                            .padding(.top, 8)
                    }
                    .padding(24)
                }
            }
            .navigationTitle("星曜")
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("ziwei.starDetailSheet")
        }
    }

    private var classBadge: some View {
        let label: String = {
            if star.isMajor { return "主星" }
            if star.isAuxiliary { return "輔星" }
            if star.isMalefic { return "煞星" }
            return "星曜"
        }()
        return Text(label)
            .font(NorthStarType.caption(12))
            .foregroundStyle(Color.northStarGold)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .overlay(Rectangle().stroke(Color.northStarGold.opacity(0.4), lineWidth: 1))
    }
}

// MARK: - Palace analysis sheet

struct PalaceAnalysisSheet: View {
    let palace: PalacePayload
    let allPalaces: [PalacePayload]
    let wuxingJu: String?
    /// 「三易合一」 line when 流年 overlay is active (NS-30).
    var sanYiHeYi: String? = nil

    private var opposite: PalacePayload? {
        let opp = ZiWeiGridLayout.oppositeBranchIndex(palace.resolvedBranchIndex)
        return allPalaces.first { $0.resolvedBranchIndex == opp }
    }

    private var sanHe: [PalacePayload] {
        ZiWeiGridLayout.sanHePartners(of: palace.resolvedBranchIndex).compactMap { idx in
            allPalaces.first { $0.resolvedBranchIndex == idx }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(palace.name)
                                .font(NorthStarType.display(30))
                                .foregroundStyle(Color.northStarParchment)
                            Spacer()
                            Text(palace.branch)
                                .font(NorthStarType.display(22, weight: .medium))
                                .foregroundStyle(Color.northStarGold)
                        }
                        if let sanYiHeYi {
                            Text("三易合一")
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(SiHuaOverlayLayer.liunian.accentColor)
                                .tracking(2)
                            Text(sanYiHeYi)
                                .font(NorthStarType.body(14))
                                .foregroundStyle(Color.northStarParchment.opacity(0.85))
                                .accessibilityIdentifier("ziwei.palaceSheet.sanYiHeYi")
                        }
                        HStack(spacing: 8) {
                            if palace.isLife {
                                tag("命宮")
                            }
                            if palace.isBody {
                                tag("身宮")
                            }
                            if let wuxingJu {
                                tag(wuxingJu)
                            }
                        }
                        Text("宮內星曜")
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarGold)
                            .tracking(2)
                        if palace.stars.isEmpty {
                            Text("此宮暫無主星／輔煞落點。")
                                .font(NorthStarType.body(14))
                                .foregroundStyle(Color.northStarParchment.opacity(0.6))
                        } else {
                            ForEach(palace.stars) { star in
                                let level = star.resolvedBrightnessZh(branch: palace.branch)
                                HStack {
                                    Text(star.nameZh)
                                        .font(NorthStarType.body(15, weight: .medium))
                                        .foregroundStyle(Color.northStarParchment)
                                    Spacer()
                                    if let level {
                                        Text(level)
                                            .font(NorthStarType.caption(12))
                                            .foregroundStyle(StarBrightness.badgeColor(for: level))
                                    }
                                    if let kind = star.sihua?.kindZh {
                                        Text(kind)
                                            .font(NorthStarType.caption(12))
                                            .foregroundStyle(Color.northStarCinnabar)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                        if let opposite {
                            Text("對宮 · \(opposite.name)（\(opposite.branch)）")
                                .font(NorthStarType.body(14))
                                .foregroundStyle(Color.northStarParchment.opacity(0.8))
                                .padding(.top, 8)
                        }
                        if !sanHe.isEmpty {
                            Text("三合 · " + sanHe.map { "\($0.name)" }.joined(separator: "、"))
                                .font(NorthStarType.body(14))
                                .foregroundStyle(Color.northStarParchment.opacity(0.8))
                        }
                        InterpretationCardLoader(
                            target: "palace",
                            palaceNameZh: palace.name,
                            palaceBranchZh: palace.branch,
                            brightnessZh: palace.stars.compactMap { $0.resolvedBrightnessZh(branch: palace.branch) }.first,
                            sihuaKindZh: palace.stars.compactMap(\.sihua?.kindZh).first,
                            starsSummary: palace.stars.map(\.nameZh).joined(separator: "、")
                        )
                        Text("宮位描述生活領域；三方四正提示相關宮如何互相影響。這是地圖，不是判決。")
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarParchment.opacity(0.45))
                            .padding(.top, 10)
                    }
                    .padding(24)
                }
            }
            .navigationTitle("宮位")
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("ziwei.palaceAnalysisSheet")
        }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(NorthStarType.caption(11))
            .foregroundStyle(Color.northStarGold)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .overlay(Rectangle().stroke(Color.northStarGold.opacity(0.35), lineWidth: 1))
    }
}

// MARK: - 大限 AI stub sheet (NS-31 Phase 2 hook)

/// Premium Phase-2 stub — shows the interpretation prompt placeholder until
/// the dual-system LLM endpoint wires 大限 context (see NS-38 / NS-40).
struct DaxianAIStubSheet: View {
    let decade: DaxianEngine.Decade?

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground()
                VStack(alignment: .leading, spacing: 16) {
                    if let decade {
                        Text(decade.labelZh)
                            .font(NorthStarType.display(28))
                            .foregroundStyle(Color.northStarParchment)
                        Text(decade.ageRangeZh)
                            .font(NorthStarType.body(15))
                            .foregroundStyle(SiHuaOverlayLayer.daxian.accentColor)
                        Text(DaxianEngine.AIInterpretationHook.promptStub(for: decade))
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.8))
                            .lineSpacing(5)
                            .accessibilityIdentifier("ziwei.daxian.aiStub.prompt")
                    }
                    Text("AI 大限解讀將於 Phase 2 上線。此處已預留 premium hook。")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarParchment.opacity(0.5))
                    Spacer()
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("大限解讀")
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("ziwei.daxian.aiStubSheet")
        }
    }
}
