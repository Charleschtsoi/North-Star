import SwiftUI

/// Soft paywall — shows **$7.99/mo** without hard-blocking natal charts (NS-42).
///
/// StoreKit billing arrives in NS-43; the CTA currently stubs a local + backend
/// `premium_until` grant so entitlement sync can be verified end-to-end.
struct SoftPaywallView: View {
    @EnvironmentObject private var entitlements: EntitlementStore
    @Environment(\.dismiss) private var dismiss

    var highlight: PremiumFeature?
    var onUnlocked: (() -> Void)?

    private var price: String {
        let display = entitlements.monthlyPriceDisplay
        return display.isEmpty ? EntitlementDTO.lockedMonthlyPriceDisplay : display
    }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        header
                        freeTierCard
                        premiumTierCard
                        cta
                        Text("本命盤（八字 + 紫微）永遠免費。訂閱只解鎖時間軸、合盤名額與深度解讀。")
                            .font(NorthStarType.caption(12))
                            .foregroundStyle(Color.northStarParchment.opacity(0.55))
                            .lineSpacing(3)
                    }
                    .padding(22)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("北辰星命")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("稍後") { dismiss() }
                        .foregroundStyle(Color.northStarGold)
                }
            }
        }
        .accessibilityIdentifier("paywall.soft")
        .onAppear {
            // NS-50 — paywall_view (freemium conversion funnel).
            AnalyticsService.shared.trackPaywallView(feature: highlight?.rawValue)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("溫柔升級")
                .font(NorthStarType.display(30))
                .foregroundStyle(Color.northStarParchment)
            Text("以 \(price) 展開完整時間軸與深度對讀。收費之後再接，先把界線說清楚。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .lineSpacing(4)
            Text(price)
                .font(NorthStarType.display(28))
                .foregroundStyle(Color.northStarGold)
                .accessibilityIdentifier("paywall.price")
        }
    }

    private var freeTierCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("免費")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .tracking(2)
            bullet("八字 + 紫微本命盤")
            bullet("每日一卡")
            bullet("合盤 1 位好友")
            bullet("雙盤摘要")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(Rectangle().stroke(Color.northStarGold.opacity(0.25), lineWidth: 1))
    }

    private var premiumTierCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("星命")
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarCinnabar)
                .tracking(2)
            ForEach(PremiumFeature.allCases, id: \.rawValue) { feature in
                bullet(feature.titleZh, emphasized: highlight == feature)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(Rectangle().stroke(Color.northStarCinnabar.opacity(0.35), lineWidth: 1))
    }

    private var cta: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    await entitlements.activateSoftPremiumStub()
                    onUnlocked?()
                    dismiss()
                }
            } label: {
                Text(entitlements.isSyncing ? "處理中…" : "以 \(price) 解鎖")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(entitlements.isSyncing)
            .accessibilityIdentifier("paywall.cta")

            Button("維持免費") { dismiss() }
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.7))
        }
    }

    private func bullet(_ text: String, emphasized: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("·")
                .foregroundStyle(emphasized ? Color.northStarCinnabar : Color.northStarGold)
            Text(text)
                .font(NorthStarType.body(15, weight: emphasized ? .medium : .regular))
                .foregroundStyle(
                    emphasized ? Color.northStarParchment : Color.northStarParchment.opacity(0.85)
                )
        }
    }
}
