import SwiftUI

/// Persistent 雙盤 identity card at the top of 命盤 (NS-26 / Spec §3.3).
///
/// Always shows 日主 · 命宮主星 (e.g. 「壬水 · 紫微天府」). When only offline
/// 八字 is available, 命宮 falls back to the dual-engine placeholder 「命宮」
/// until 紫微 sync fills 主星.
struct DualIdentityCard: View {
    let identity: DualIdentitySummary
    var appear: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("雙盤身份")
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(3)
                .accessibilityIdentifier("dualIdentity.eyebrow")

            Text(identity.summary)
                .font(NorthStarType.display(30))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("dualIdentity.summary")
                .accessibilityLabel(identity.summary)

            Text(supportingCopy)
                .font(NorthStarType.body(14))
                .foregroundStyle(Color.northStarParchment.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 8)
        .accessibilityIdentifier("dualIdentity.card")
    }

    private var supportingCopy: String {
        if identity.hasMingGongStars {
            return "你的雙盤身份。從這裡開始讀自己。"
        }
        return "日主已就緒。同步紫微後會補上命宮主星。"
    }
}
