import SwiftUI

/// Soft paywall — StoreKit 2 monthly / yearly 星命版 (NS-43).
///
/// Locked list prices: **$7.99/mo** · **$59.99/yr** (Product Spec §6).
/// 水墨 design: ink wash canvas, gold/cinnabar accents, no casino pills.
/// Purchases go through StoreKit 2 → server ``/entitlements/verify``.
struct SoftPaywallView: View {
    @EnvironmentObject private var entitlements: EntitlementStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var highlight: PremiumFeature?
    var onUnlocked: (() -> Void)?

    @State private var selectedPlan: SubscriptionCatalog.Plan = .monthly

    private var storefront: String {
        let region = locale.region?.identifier.uppercased() ?? "US"
        if ["TW", "HK", "SG"].contains(region) { return region }
        return "US"
    }

    private var priceLabel: String {
        entitlements.storeKit.displayPrice(for: selectedPlan, storefront: storefront)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                InkWashBackground(accent: .northStarGold)
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        header
                        planPicker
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
            .task {
                await entitlements.storeKit.loadProducts()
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
            Text("以 \(priceLabel) 展開完整時間軸與深度對讀。收費之後再接，先把界線說清楚。")
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.75))
                .lineSpacing(4)
            Text(priceLabel)
                .font(NorthStarType.display(28))
                .foregroundStyle(Color.northStarGold)
                .accessibilityIdentifier("paywall.price")
        }
    }

    private var planPicker: some View {
        HStack(spacing: 12) {
            planChip(.monthly)
            planChip(.yearly)
        }
        .accessibilityIdentifier("paywall.plan_picker")
    }

    private func planChip(_ plan: SubscriptionCatalog.Plan) -> some View {
        let selected = selectedPlan == plan
        let label = entitlements.storeKit.displayPrice(for: plan, storefront: storefront)
        return Button {
            selectedPlan = plan
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.titleZh)
                    .font(NorthStarType.caption(12))
                    .tracking(2)
                Text(label)
                    .font(NorthStarType.body(15, weight: .medium))
            }
            .foregroundStyle(selected ? Color.northStarInk : Color.northStarParchment)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Color.northStarGold : Color.clear)
            .overlay(
                Rectangle().stroke(
                    selected ? Color.northStarGold : Color.northStarGold.opacity(0.35),
                    lineWidth: 1
                )
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("paywall.plan.\(plan.rawValue)")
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
                    await entitlements.purchase(selectedPlan)
                    if entitlements.isPremium {
                        onUnlocked?()
                        dismiss()
                    }
                }
            } label: {
                Text(entitlements.isSyncing ? "處理中…" : "以 \(priceLabel) 解鎖")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .disabled(entitlements.isSyncing)
            .accessibilityIdentifier("paywall.cta")

            Button {
                Task {
                    await entitlements.restorePurchases()
                    if entitlements.isPremium {
                        onUnlocked?()
                        dismiss()
                    }
                }
            } label: {
                Text("恢復購買")
                    .frame(maxWidth: .infinity)
            }
            .font(NorthStarType.body(15))
            .foregroundStyle(Color.northStarGold)
            .disabled(entitlements.isSyncing)
            .accessibilityIdentifier("paywall.restore")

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
