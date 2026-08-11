import SwiftUI

/// 格局 + 日主強弱 + 喜用神 — sparse 命盤 block (NS-12).
struct ChartPatternSection: View {
    let snapshot: ChartPatternEngine.Snapshot
    @State private var showYongShen = false
    @State private var showGeJu = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("格局與喜用")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)

            VStack(alignment: .leading, spacing: 8) {
                Text("\(snapshot.geJu.nameZh)  ·  日主\(snapshot.strength.labelZh)")
                    .font(NorthStarType.display(24, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                Text(snapshot.geJu.basisZh)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                Text(snapshot.geJu.summary)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
                Button("了解格局") { showGeJu = true }
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarCinnabar)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("喜用提要")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .tracking(2)
                Text(snapshot.yongShen.usefulGroups.joined(separator: " · "))
                    .font(NorthStarType.body(15, weight: .semibold))
                    .foregroundStyle(Color.northStarParchment)
                Text("五行偏向  ·  \(snapshot.yongShen.usefulElements.joined(separator: "、"))")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
                Text(snapshot.yongShen.summary)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
                Button("了解喜用") { showYongShen = true }
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarCinnabar)
            }

            Text("月令氣象 \(snapshot.strength.seasonPhaseZh)  ·  得令\(fmt(snapshot.strength.deLing)) 得地\(fmt(snapshot.strength.deDi)) 得勢\(fmt(snapshot.strength.deShi))")
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.4))
        }
        .sheet(isPresented: $showGeJu) {
            detailSheet(
                title: snapshot.geJu.nameZh,
                eyebrow: snapshot.geJu.basisZh,
                body: snapshot.geJu.summary,
                practice: snapshot.geJu.practice,
                disclaimer: "格局依月令本氣與十神關係初判。當成提綱，也當成常見代價的提醒。"
            )
        }
        .sheet(isPresented: $showYongShen) {
            detailSheet(
                title: "喜用 · \(snapshot.yongShen.strengthLabelZh)",
                eyebrow: "喜 \(snapshot.yongShen.usefulGroups.joined(separator: "、"))",
                body: snapshot.yongShen.summary,
                practice: snapshot.yongShen.practice,
                disclaimer: "喜用神依日主強弱規則建議生活節奏。這不是醫療或命運保證。"
            )
        }
    }

    private func fmt(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    private func detailSheet(
        title: String,
        eyebrow: String,
        body: String,
        practice: String,
        disclaimer: String
    ) -> some View {
        ZStack {
            Color.northStarVoid.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(title)
                        .font(NorthStarType.display(28, weight: .medium))
                        .foregroundStyle(Color.northStarParchment)
                    Text(eyebrow)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold)
                    Text(body)
                        .font(NorthStarType.body(16))
                        .foregroundStyle(Color.northStarParchment.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("可練習的節奏")
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarGold)
                            .tracking(2)
                        Text(practice)
                            .font(NorthStarType.body(16))
                            .foregroundStyle(Color.northStarParchment.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(disclaimer)
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarParchment.opacity(0.4))
                }
                .padding(24)
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
}
