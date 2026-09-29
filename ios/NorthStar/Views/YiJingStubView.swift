import SwiftUI

/// Phase 3 stub module marker for 易經占卜 (NS-52).
///
/// Live hexagram draw + interpretation ship later — see
/// `docs/phase3/yijing-outline.md`. This type must remain a no-op for MVP.
enum YiJingModule {
    /// Product Spec §7 Phase 3 — placeholder until a dedicated story replaces it.
    static let isPhase3Stub = true

    /// Explicitly outside MVP critical path (natal dual-chart, Daily, 合盤, Profile).
    static let isMvpCriticalPath = false

    /// Explore / deep-link title (繁體中文).
    static let titleZh = "易經"

    /// Secondary label naming the Phase 3 module from Product Spec §2.4.
    static let moduleNameZh = "易經占卜"

    /// Outline doc path relative to repo root (contract for tests + future work).
    static let outlineDocPath = "docs/phase3/yijing-outline.md"

    /// Accessibility id for Explore entry.
    static let exploreCTAAccessibilityId = "explore.yijing.cta"

    /// Accessibility id for stub screen.
    static let stubAccessibilityId = "explore.yijing.stub"
}

/// Explore Phase 3 placeholder — documents hexagram scope without enabling draw.
///
/// First Explore viewport stays Q&A + 命理學堂; this screen is reached only via
/// a secondary CTA and never blocks onboarding or tab navigation.
struct YiJingStubView: View {
    var body: some View {
        ZStack {
            InkWashBackground(accent: .northStarGold)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    Text(YiJingModule.titleZh)
                        .font(NorthStarType.display(34))
                        .foregroundStyle(Color.northStarParchment)
                    Text("Phase 3 · 尚未開放")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .tracking(1)
                    Text(YiJingModule.moduleNameZh)
                        .font(NorthStarType.display(24))
                        .foregroundStyle(Color.northStarParchment.opacity(0.92))
                    Text("起卦與解卦會在 Phase 3 上線。目前只保留入口與設計大綱，不影響命盤、每日或合盤。")
                        .font(NorthStarType.body(15))
                        .foregroundStyle(Color.northStarParchment.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(5)
                    outlineSection
                    Text("不會在此擲幣或產出卦象結果。")
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarParchment.opacity(0.5))
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .navigationTitle(YiJingModule.titleZh)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier(YiJingModule.stubAccessibilityId)
    }

    private var outlineSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("已記錄的大綱")
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment)
            bullet("起卦：三枚銅錢法六爻，組成本卦／之卦")
            bullet("解卦：卦辭 · 象辭 · 動爻 → 可選 AI 白話卡")
            bullet("詳見倉庫 \(YiJingModule.outlineDocPath)")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(Color.northStarParchment.opacity(0.2), lineWidth: 1)
        )
        .accessibilityIdentifier("explore.yijing.outline")
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("·")
                .foregroundStyle(Color.northStarGold)
            Text(text)
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#if DEBUG
#Preview("YiJing stub") {
    NavigationStack {
        YiJingStubView()
    }
}
#endif
