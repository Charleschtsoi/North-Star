import SwiftUI

/// 定盤輔助 — compare current ± adjacent 時辰 charts (NS-23).
///
/// Used as an onboarding step and re-opened from Profile. Prefers
/// ``POST /charts/dingpan`` for 命宮 / 主星 diffs; falls back to offline
/// 時辰 strip so the user can still confirm a selection without network.
struct DingpanAssistView: View {
    let request: ChartGenerateRequest
    let initialShichen: Shichen
    let initialHour: Int
    let initialMinute: Int
    /// When true, shows a confirm CTA that dismisses with the selection.
    let showsConfirmButton: Bool
    let onSelect: (_ hour: Int, _ minute: Int, _ shichen: Shichen) -> Void
    let onConfirm: (_ hour: Int, _ minute: Int, _ shichen: Shichen) -> Void

    @EnvironmentObject private var environment: AppEnvironment

    @State private var selectedOffset = 0
    @State private var payload: DingpanAssistResponse?
    @State private var offlineVariants: [DingpanOfflineVariant] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var appear = false

    init(
        request: ChartGenerateRequest,
        initialShichen: Shichen,
        initialHour: Int,
        initialMinute: Int,
        showsConfirmButton: Bool = true,
        onSelect: @escaping (_ hour: Int, _ minute: Int, _ shichen: Shichen) -> Void = { _, _, _ in },
        onConfirm: @escaping (_ hour: Int, _ minute: Int, _ shichen: Shichen) -> Void
    ) {
        self.request = request
        self.initialShichen = initialShichen
        self.initialHour = initialHour
        self.initialMinute = initialMinute
        self.showsConfirmButton = showsConfirmButton
        self.onSelect = onSelect
        self.onConfirm = onConfirm
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("定盤輔助")
                    .font(NorthStarType.display(32))
                    .foregroundStyle(Color.northStarParchment)
                Text("時辰差一刻，命宮就可能不同。比對相鄰時辰，確認你的盤。")
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment.opacity(0.65))
                    .lineSpacing(4)
            }

            if isLoading {
                ProgressView()
                    .tint(Color.northStarGold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else if let payload {
                onlineStrip(payload)
            } else {
                offlineStrip
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.85))
            }

            if showsConfirmButton {
                Button(action: confirmSelection) {
                    Text("確認此盤")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(NorthStarPrimaryButtonStyle())
                .padding(.top, 8)
            }

            Spacer(minLength: 0)
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 12)
        .task {
            withAnimation(.easeOut(duration: 0.45)) { appear = true }
            offlineVariants = DingpanAssistLogic.offlineSkeletonVariants(
                selected: initialShichen,
                hour: initialHour,
                minute: initialMinute
            )
            await loadDingpan()
        }
    }

    private func onlineStrip(_ payload: DingpanAssistResponse) -> some View {
        VStack(spacing: 12) {
            ForEach(payload.variants) { variant in
                Button {
                    selectedOffset = variant.offset
                    applySelection(hour: variant.hour, minute: variant.minute, notifyConfirm: false)
                } label: {
                    variantCard(
                        branch: variant.shichenBranch,
                        mingBranch: variant.mingGongBranch,
                        mingStars: variant.mingStarsLabelZh,
                        identity: variant.identitySummary,
                        isSelected: selectedOffset == variant.offset,
                        isCurrent: variant.isCurrent,
                        highlight: variant.hasHighlight && !variant.isCurrent
                    )
                }
                .accessibilityLabel(accessibilityLabel(for: variant))
            }
        }
    }

    private var offlineStrip: some View {
        VStack(spacing: 12) {
            ForEach(offlineVariants) { variant in
                Button {
                    selectedOffset = variant.offset
                    applySelection(hour: variant.hour, minute: variant.minute, notifyConfirm: false)
                } label: {
                    variantCard(
                        branch: variant.shichen.branchZh,
                        mingBranch: "—",
                        mingStars: "連線後比對命宮主星",
                        identity: "\(variant.shichen.branchZh)時 · \(variant.shichen.hourRangeLabelZh)",
                        isSelected: selectedOffset == variant.offset,
                        isCurrent: variant.isCurrent,
                        highlight: !variant.isCurrent
                    )
                }
            }
        }
    }

    private func variantCard(
        branch: String,
        mingBranch: String,
        mingStars: String,
        identity: String,
        isSelected: Bool,
        isCurrent: Bool,
        highlight: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(branch)時")
                    .font(NorthStarType.display(22, weight: .medium))
                    .foregroundStyle(Color.northStarParchment)
                if isCurrent {
                    Text("目前")
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarGold)
                        .tracking(1)
                }
                Spacer()
                if highlight {
                    Text("有變化")
                        .font(NorthStarType.caption(11))
                        .foregroundStyle(Color.northStarCinnabar)
                }
            }
            HStack(spacing: 16) {
                labeled("命宮", mingBranch)
                labeled("主星", mingStars)
            }
            Text(identity)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))
                .lineLimit(2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            Rectangle()
                .stroke(
                    isSelected ? Color.northStarCinnabar : Color.northStarParchment.opacity(0.12),
                    lineWidth: isSelected ? 1.5 : 1
                )
        )
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(NorthStarType.caption(10))
                .foregroundStyle(Color.northStarGold.opacity(0.8))
            Text(value)
                .font(NorthStarType.body(14, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
        }
    }

    private func accessibilityLabel(for variant: DingpanVariant) -> String {
        var parts = ["\(variant.shichenBranch)時", "命宮\(variant.mingGongBranch)", variant.mingStarsLabelZh]
        if variant.hasHighlight && !variant.isCurrent {
            parts.append("與目前不同")
        }
        return parts.joined(separator: "，")
    }

    @MainActor
    private func loadDingpan() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let result = try await environment.apiClient.fetchDingpan(request)
            payload = result
            selectedOffset = 0
            if let current = result.variants.first(where: \.isCurrent) {
                selectedOffset = current.offset
            }
        } catch {
            payload = nil
            errorMessage = "離線模式：仍可選擇相鄰時辰；連線後可看命宮主星差異。"
        }
    }

    private func confirmSelection() {
        applySelectionFromOffset(notifyConfirm: true)
    }

    private func applySelectionFromOffset(notifyConfirm: Bool) {
        if let payload, let chosen = payload.variants.first(where: { $0.offset == selectedOffset }) {
            applySelection(hour: chosen.hour, minute: chosen.minute, notifyConfirm: notifyConfirm)
            return
        }
        if let chosen = offlineVariants.first(where: { $0.offset == selectedOffset }) {
            applySelection(hour: chosen.hour, minute: chosen.minute, notifyConfirm: notifyConfirm)
        }
    }

    private func applySelection(hour: Int, minute: Int, notifyConfirm: Bool) {
        let clock = DingpanAssistLogic.confirmedClock(hour: hour, minute: minute)
        let shichen = Shichen.containing(hour: clock.hour)
        onSelect(clock.hour, clock.minute, shichen)
        if notifyConfirm {
            onConfirm(clock.hour, clock.minute, shichen)
        }
    }
}
