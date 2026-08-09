import SwiftUI
import SwiftData

/// Dual-chart home: online chart when available; offline birth summary otherwise.
struct ChartHomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Query private var profiles: [LocalUserProfile]
    @State private var system: ChartSystem = .bazi

    private var profile: LocalUserProfile? { profiles.first }

    enum ChartSystem: String, CaseIterable {
        case bazi = "八字"
        case ziwei = "紫微"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.beichenInk.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if let chart = environment.chart {
                            identityBlock(chart.identity)
                            Picker("系統", selection: $system) {
                                ForEach(ChartSystem.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                            }
                            .pickerStyle(.segmented)

                            switch system {
                            case .bazi:
                                baziSection(chart.bazi)
                            case .ziwei:
                                ziweiSection(chart.ziwei)
                            }
                        } else if let profile {
                            offlineChartPlaceholder(profile)
                        } else {
                            ProgressView()
                                .tint(Color.beichenCinnabar)
                                .frame(maxWidth: .infinity, minHeight: 240)
                        }

                        if let err = environment.chartError, environment.chart == nil {
                            Text(err)
                                .font(.footnote)
                                .foregroundStyle(Color.beichenCinnabar)
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("命盤")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.beichenInk, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("同步") { Task { await regenerate() } }
                        .foregroundStyle(Color.beichenGold)
                        .disabled(environment.isGeneratingChart || profile == nil)
                }
            }
            .task {
                if let profile {
                    await environment.syncChartIfPossible(for: profile)
                }
            }
        }
    }

    private func offlineChartPlaceholder(_ profile: LocalUserProfile) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("命盤尚未同步")
                .font(.system(size: 28, weight: .semibold, design: .serif))
                .foregroundStyle(Color.beichenParchment)
            Text("你仍可在「每日」查看今日指引。連上 API 後點右上角「同步」，即可載入八字與紫微雙盤。")
                .foregroundStyle(Color.beichenParchment.opacity(0.85))
            VStack(alignment: .leading, spacing: 8) {
                Text("出生摘要")
                    .font(.caption)
                    .foregroundStyle(Color.beichenGold)
                Text("\(profile.birthYear)年\(profile.birthMonth)月\(profile.birthDay)日 \(String(format: "%02d:%02d", profile.birthHour, profile.birthMinute))")
                    .foregroundStyle(Color.beichenParchment)
                Text("\(profile.cityNameZh) · \(profile.gender == "male" ? "男" : "女")")
                    .foregroundStyle(Color.beichenParchment.opacity(0.8))
            }
            .padding(.top, 8)

            if environment.isGeneratingChart {
                ProgressView("正在同步雙盤…")
                    .tint(Color.beichenCinnabar)
                    .foregroundStyle(Color.beichenParchment)
            }
        }
    }

    private func identityBlock(_ identity: ChartIdentity) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(identity.summary)
                .font(.system(size: 28, weight: .semibold, design: .serif))
                .foregroundStyle(Color.beichenParchment)
            HStack(spacing: 12) {
                if let gender = identity.genderZh { metaChip(gender) }
                if let ju = identity.wuxingJu { metaChip(ju) }
                if let city = profile?.cityNameZh { metaChip(city) }
            }
            Text("人格與節奏的雙系統速寫 — 非占卜斷語")
                .font(.caption)
                .foregroundStyle(Color.beichenGold.opacity(0.75))
        }
    }

    private func metaChip(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.beichenGold)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .overlay(Capsule().stroke(Color.beichenGold.opacity(0.35), lineWidth: 1))
    }

    private func baziSection(_ bazi: BaziChartPayload) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("四柱")
                .font(.headline)
                .foregroundStyle(Color.beichenGold)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                pillarCell("年柱", bazi.labels.year)
                pillarCell("月柱", bazi.labels.month)
                pillarCell("日柱", bazi.labels.day)
                pillarCell("時柱", bazi.labels.hour)
            }
            if let strength = bazi.elementStrength?.strengthLabelZh {
                Text("日主氣象：\(strength)")
                    .foregroundStyle(Color.beichenParchment)
            }
            if let lunar = bazi.birth?.lunar?.labelZh {
                Text("農曆：\(lunar)")
                    .font(.footnote)
                    .foregroundStyle(Color.beichenParchment.opacity(0.75))
            }
            if let ratios = bazi.elementStrength?.fiveElements?.ratiosZh {
                Text("五行比例")
                    .font(.headline)
                    .foregroundStyle(Color.beichenGold)
                ForEach(Array(ratios.keys.sorted()), id: \.self) { key in
                    let value = ratios[key] ?? 0
                    HStack {
                        Text(key).frame(width: 28, alignment: .leading)
                        GeometryReader { geo in
                            Capsule()
                                .fill(Color.beichenCinnabar.opacity(0.85))
                                .frame(width: max(4, geo.size.width * value))
                        }
                        .frame(height: 8)
                        Text("\(Int((value * 100).rounded()))%")
                            .font(.caption.monospacedDigit())
                            .frame(width: 40, alignment: .trailing)
                    }
                    .foregroundStyle(Color.beichenParchment)
                }
            }
        }
    }

    private func pillarCell(_ title: String, _ value: String) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.beichenGold)
            Text(value)
                .font(.system(size: 28, weight: .medium, design: .serif))
                .foregroundStyle(Color.beichenParchment)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.beichenGold.opacity(0.25), lineWidth: 1)
        )
    }

    private func ziweiSection(_ ziwei: ZiWeiChartPayload) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let ju = ziwei.wuxingJu?.nameZh {
                Text(ju)
                    .font(.headline)
                    .foregroundStyle(Color.beichenGold)
            }
            Text("十二宮")
                .font(.headline)
                .foregroundStyle(Color.beichenGold)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(ziwei.palaces) { palace in
                    palaceCell(palace)
                }
            }
            if let transforms = ziwei.sihua?.transforms, !transforms.isEmpty {
                Text("生年四化")
                    .font(.headline)
                    .foregroundStyle(Color.beichenGold)
                ForEach(Array(transforms.enumerated()), id: \.offset) { _, t in
                    Text("\(t.kindZh ?? "") · \(t.starNameZh ?? "")")
                        .foregroundStyle(Color.beichenParchment)
                }
            }
        }
    }

    private func palaceCell(_ palace: PalacePayload) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(palace.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palace.isLife ? Color.beichenCinnabar : Color.beichenGold)
                Spacer()
                Text(palace.branch)
                    .font(.caption2)
                    .foregroundStyle(Color.beichenParchment.opacity(0.7))
            }
            Text(palace.stars.map(\.nameZh).joined(separator: " "))
                .font(.caption2)
                .foregroundStyle(Color.beichenParchment)
                .lineLimit(3)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(
                    palace.isLife ? Color.beichenCinnabar.opacity(0.7) : Color.beichenGold.opacity(0.22),
                    lineWidth: palace.isLife ? 1.5 : 1
                )
        )
    }

    @MainActor
    private func regenerate() async {
        guard let profile else { return }
        _ = await environment.generateChart(for: profile)
    }
}
