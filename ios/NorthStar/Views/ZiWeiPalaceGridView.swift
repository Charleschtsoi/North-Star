import SwiftUI

/// Interactive 紫微 十二宮 traditional grid (NS-29).
///
/// Traditional square ring (4×3 outer palaces) + center info panel;
/// 14 majors + MVP 輔/煞 with brightness badges; tap star / palace sheets.
struct ZiWeiPalaceGridView: View {
    let ziwei: ZiWeiChartPayload

    @State private var selectedStar: StarSelection?
    @State private var selectedPalace: PalacePayload?
    @State private var shimmer = false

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

            if let transforms = ziwei.sihua?.transforms, !transforms.isEmpty {
                sihuaSection(transforms)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                shimmer = true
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
                wuxingJu: ziwei.wuxingJu?.nameZh
            )
            .presentationDetents([.medium, .large])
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
        Button {
            selectedPalace = palace
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(palace.name)
                        .font(NorthStarType.caption(cellSize < 88 ? 9 : 11))
                        .foregroundStyle(palace.isLife ? Color.northStarCinnabar : Color.northStarGold)
                        .lineLimit(1)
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
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(orderedStars(palace.stars)) { star in
                            starGlyph(star, branch: palace.branch, compact: cellSize < 88)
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
                    palace.isLife ? Color.northStarCinnabar.opacity(0.75) : Color.northStarGold.opacity(0.2),
                    lineWidth: palace.isLife ? 1.2 : 0.8
                )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ziwei.palace.\(palace.name)")
        .accessibilityLabel("\(palace.name)，\(palace.branch)")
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

    private func starGlyph(_ star: PalaceStar, branch: String, compact: Bool) -> some View {
        let level = star.resolvedBrightnessZh(branch: branch)
        let glowing = StarBrightness.isGlowing(level)
        return Button {
            selectedStar = StarSelection(star: star, palaceBranch: branch, brightnessZh: level)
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
                if let kind = star.sihua?.kindZh, !kind.isEmpty {
                    Text(String(kind.suffix(1)))
                        .font(NorthStarType.caption(7))
                        .foregroundStyle(Color.northStarCinnabar.opacity(0.85))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ziwei.star.\(star.nameZh)")
        .accessibilityLabel("\(star.nameZh)\(level.map { "，\($0)" } ?? "")")
    }

    private func starNameColor(_ star: PalaceStar) -> Color {
        if star.isMalefic { return Color.northStarParchment.opacity(0.7) }
        if star.isAuxiliary { return Color.northStarGold.opacity(0.9) }
        return Color.northStarParchment
    }

    // MARK: - 四化 footnote

    private func sihuaSection(_ transforms: [SiHuaTransformPayload]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("生年四化")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(3)
            ForEach(Array(transforms.enumerated()), id: \.offset) { _, t in
                Text("\(t.kindZh ?? "")  ·  \(t.starNameZh ?? "")")
                    .font(NorthStarType.body(14))
                    .foregroundStyle(Color.northStarParchment)
            }
        }
        .padding(.top, 4)
    }
}

// MARK: - Selection models

struct StarSelection: Identifiable, Equatable {
    var id: String { "\(star.nameZh)-\(palaceBranch)" }
    let star: PalaceStar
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
                        Text("落於 \(selection.palaceBranch) 宮位")
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.75))
                        Text(detailCopy)
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.9))
                            .lineSpacing(5)
                        Text("此處是星曜在你命盤裡的位置說明，不是吉凶判決。深度解讀稍後由 AI 依宮位補上。")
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

    private var detailCopy: String {
        if star.isMajor {
            return "\(star.nameZh)是十四主星之一。亮度「\(selection.brightnessZh ?? "—")」描述它在\(selection.palaceBranch)宮的發揮空間——廟旺較能展開本質，陷不則需要更多照顧與節奏。"
        }
        if star.isAuxiliary {
            return "\(star.nameZh)屬輔星，常帶來資源、名聲或協助的質地。它修飾主星，而不是單獨定調整宮。"
        }
        if star.isMalefic {
            return "\(star.nameZh)屬煞星，標示張力、推動或變動——不是自動的不幸。把它讀成需要留意的節奏會更有用。"
        }
        return "\(star.nameZh)落在此宮，與同宮主星一起形成這個生活領域的質地。"
    }
}

// MARK: - Palace analysis sheet

struct PalaceAnalysisSheet: View {
    let palace: PalacePayload
    let allPalaces: [PalacePayload]
    let wuxingJu: String?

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
                        Text("宫位描述生活領域；三方四正提示相關宮如何互相影響。這是地圖，不是判決。")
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
