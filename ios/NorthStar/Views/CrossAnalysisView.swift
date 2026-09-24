import SwiftUI

/// 雙盤對照 — side-by-side 八字×紫微 cross-analysis (NS-45 / Spec §2.3).
///
/// Shows shared theme highlights for 財運/事業/感情/健康. When systems diverge,
/// both perspectives are listed. Premium-gated via ``cross_analysis``.
struct CrossAnalysisView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var entitlements: EntitlementStore
    @EnvironmentObject private var activeProfileStore: ActiveProfileStore
    @Environment(\.locale) private var locale

    @ObservedObject var store: CrossAnalysisStore
    var identity: DualIdentitySummary?

    @State private var appear = false

    private var isEnglish: Bool {
        locale.language.languageCode?.identifier == "en"
    }

    private var isPremium: Bool {
        entitlements.allows(.crossAnalysis)
    }

    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    if let identity {
                        Text(identity.summary)
                            .font(NorthStarType.body(16))
                            .foregroundStyle(Color.northStarParchment.opacity(0.85))
                    }
                    if store.isLoading {
                        ProgressView()
                            .tint(Color.northStarGold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    } else if let report = store.report {
                        ForEach(report.themes) { theme in
                            themeBlock(theme)
                        }
                    } else if let err = store.errorMessage {
                        Text(err)
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarCinnabar)
                    } else if !isPremium {
                        lockedHint
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 48)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
            }
        }
        .navigationTitle("雙盤對讀")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("crossAnalysis.root")
        .sheet(isPresented: $store.showPaywall) {
            SoftPaywallView(highlight: .crossAnalysis) {
                Task { await reload() }
            }
            .environmentObject(entitlements)
        }
        .task {
            withAnimation(.easeOut(duration: 0.65)) { appear = true }
            await reload()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("雙盤對照")
                .font(NorthStarType.display(30))
                .foregroundStyle(Color.northStarParchment)
            Text("八字與紫微並讀。同頻處高亮；分歧時兩邊都留著。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var lockedHint: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("星命版可解鎖財運／事業／感情／健康整合報告。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
            Button("查看星命版") {
                store.showPaywall = true
            }
            .font(NorthStarType.body(15))
            .foregroundStyle(Color.northStarGold)
            .accessibilityIdentifier("crossAnalysis.paywall.cta")
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func themeBlock(_ theme: CrossAnalysisThemeDTO) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(theme.theme)
                .font(NorthStarType.display(22))
                .foregroundStyle(Color.northStarGold)
                .accessibilityIdentifier("crossAnalysis.theme.\(theme.theme)")

            // Shared theme highlights (AC1)
            FlowHighlightRow(labels: theme.sharedHighlights)

            Text(theme.unified(localeIsEnglish: isEnglish))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.9))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            // Side-by-side 八字 | 紫微
            HStack(alignment: .top, spacing: 14) {
                perspectiveColumn(
                    title: "八字",
                    body: theme.baziPerspective(localeIsEnglish: isEnglish),
                    signal: theme.baziSignal
                )
                perspectiveColumn(
                    title: "紫微",
                    body: theme.ziweiPerspective(localeIsEnglish: isEnglish),
                    signal: theme.ziweiSignal
                )
            }

            if theme.diverged {
                Text("視角分歧 · 兩邊都保留，不必急著合成一句話。")
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarCinnabar.opacity(0.9))
                    .accessibilityIdentifier("crossAnalysis.diverged.\(theme.theme)")
            }
        }
        .padding(.vertical, 6)
        .accessibilityIdentifier("crossAnalysis.block.\(theme.theme)")
    }

    private func perspectiveColumn(title: String, body: String, signal: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.85))
                .tracking(2)
            Text(signal)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))
                .lineLimit(2)
            Text(body)
                .font(NorthStarType.body(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func reload() async {
        store.configure(
            client: environment.apiClient,
            accessTokenProvider: { environment.authSessionStore.bearerToken }
        )
        await store.load(
            chart: environment.chart,
            identity: identity,
            isPremium: isPremium
        )
    }
}

/// Lightweight wrap of shared highlight labels (no card chrome).
private struct FlowHighlightRow: View {
    let labels: [String]

    var body: some View {
        // Simple wrapping via LazyVGrid — not pill clusters; hairline text marks.
        FlexibleHighlights(labels: labels)
            .accessibilityIdentifier("crossAnalysis.highlights")
    }
}

private struct FlexibleHighlights: View {
    let labels: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(labels, id: \.self) { label in
                Text(label)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarGold.opacity(0.8))
                    .tracking(1)
            }
        }
    }
}
