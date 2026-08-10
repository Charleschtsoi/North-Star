import SwiftUI

/// Sparse natal life brief for 命盤 — 子平日主 × 月令 × 十神 (NS-85).
struct NatalLifeBriefSection: View {
    let brief: NatalLifeBrief

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 8) {
                Text("命理簡述")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(2)
                Text(brief.schoolFrame)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                Text("\(brief.dayMasterLabelZh)  ·  \(brief.elementTitle)")
                    .font(NorthStarType.display(26, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                    .padding(.top, 4)
                Text(brief.stemFlavor)
                    .font(NorthStarType.body(14))
                    .foregroundStyle(Color.northStarParchment.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
                Text(brief.character)
                    .font(NorthStarType.body(16))
                    .foregroundStyle(Color.northStarParchment.opacity(0.9))
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }

            combinationBlock

            VStack(alignment: .leading, spacing: 18) {
                Text("生活四象")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(2)
                ForEach(brief.areas) { area in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(area.title)
                            .font(NorthStarType.body(15, weight: .semibold))
                            .foregroundStyle(Color.northStarCinnabar)
                        Text(area.body)
                            .font(NorthStarType.body(15))
                            .foregroundStyle(Color.northStarParchment.opacity(0.88))
                            .fixedSize(horizontal: false, vertical: true)
                        Text("留意  ·  \(area.watch)")
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarGold.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("人生裡值得留意")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(2)
                ForEach(Array(brief.lifeWatchouts.enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .top, spacing: 10) {
                        Text("·")
                            .foregroundStyle(Color.northStarCinnabar)
                        Text(line)
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Text(brief.disclaimer)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.4))
                .lineSpacing(3)
        }
    }

    private var combinationBlock: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("四柱組合")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)

            comboRow(title: brief.monthOrderLabel, body: brief.seasonNote)
            comboRow(
                title: "月干十神  ·  \(brief.monthStemTenGod)",
                body: brief.monthOfficerNote
            )
            comboRow(title: "年支根基", body: brief.yearRootNote)
            comboRow(title: "時柱輔佐", body: brief.hourAssistNote)
        }
    }

    private func comboRow(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(NorthStarType.body(14, weight: .semibold))
                .foregroundStyle(Color.northStarParchment)
            Text(body)
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
