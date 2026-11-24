import SwiftUI

/// 合盤 mutual visibility control (NS-119) — 摘要 default · full 命盤 opt-in.
///
/// Agency surface: explain what the friend sees, toggle 「互相可見命盤」,
/// show pending / mutual states, and gate 「查看對方命盤」 until mutual.
struct HepanVisibilityScopeView: View {
    let scope: HepanVisibilityScope
    let myOptIn: Bool
    let theirOptIn: Bool
    let language: AppPreferencesStore.Language
    let canPeek: Bool
    let onToggleFull: (Bool) -> Void
    let onPeek: () -> Void
    var onAppearTrack: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(scope.title(language: language))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .accessibilityIdentifier("hepan.visibility.title")

            Text(summaryBadge)
                .font(NorthStarType.body(15, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .accessibilityIdentifier("hepan.visibility.summaryBadge")

            Text(HepanVisibilityScope.sanitize(scope.explain(language: language)))
                .font(NorthStarType.caption(13))
                .foregroundStyle(Color.northStarParchment.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("hepan.visibility.explain")

            Text(birthHiddenLine)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))
                .accessibilityIdentifier("hepan.visibility.birthHidden")

            Toggle(isOn: Binding(
                get: { myOptIn },
                set: { onToggleFull($0) }
            )) {
                Text(fullToggleLabel)
                    .font(NorthStarType.body(15))
                    .foregroundStyle(Color.northStarParchment)
            }
            .tint(Color.northStarCinnabar)
            .accessibilityIdentifier("hepan.visibility.fullToggle")

            if scope == .pendingFull {
                Text(pendingLine)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                    .accessibilityIdentifier("hepan.visibility.pending")
            }

            if scope == .mutualFull {
                Text(language == .en
                      ? HepanVisibilityScope.SoftCopy.consentChromeEn
                      : HepanVisibilityScope.SoftCopy.consentChromeZh)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold)
                    .accessibilityIdentifier("hepan.visibility.consentChrome")

                Button(peekLabel) {
                    onPeek()
                }
                .buttonStyle(.plain)
                .font(NorthStarType.body(15, weight: .medium))
                .foregroundStyle(Color.northStarInk)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.northStarGold)
                .disabled(!canPeek)
                .accessibilityIdentifier("hepan.visibility.peekCTA")
            }

            Text(language == .en
                  ? HepanVisibilityScope.SoftCopy.freeSummaryNoteEn
                  : HepanVisibilityScope.SoftCopy.freeSummaryNoteZh)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityIdentifier("hepan.visibility.freeNote")
        }
        .onAppear { onAppearTrack?() }
    }

    private var summaryBadge: String {
        language == .en
            ? HepanVisibilityScope.SoftCopy.summaryLabelEn
            : HepanVisibilityScope.SoftCopy.summaryLabelZh
    }

    private var fullToggleLabel: String {
        language == .en
            ? HepanVisibilityScope.SoftCopy.fullToggleEn
            : HepanVisibilityScope.SoftCopy.fullToggleZh
    }

    private var birthHiddenLine: String {
        language == .en
            ? HepanVisibilityScope.SoftCopy.birthHiddenEn
            : HepanVisibilityScope.SoftCopy.birthHiddenZh
    }

    private var peekLabel: String {
        language == .en
            ? HepanVisibilityScope.SoftCopy.peekCTAEn
            : HepanVisibilityScope.SoftCopy.peekCTAZh
    }

    private var pendingLine: String {
        if myOptIn && !theirOptIn {
            return language == .en
                ? HepanVisibilityScope.SoftCopy.pendingMineEn
                : HepanVisibilityScope.SoftCopy.pendingMineZh
        }
        return language == .en
            ? HepanVisibilityScope.SoftCopy.pendingTheirsEn
            : HepanVisibilityScope.SoftCopy.pendingTheirsZh
    }
}

/// Minimal mutual-consent chart peek sheet (NS-119) — no raw birth fields.
struct HepanFriendChartPeekView: View {
    let username: String
    let dayMasterStem: String?
    let mingGongStars: [String]
    let language: AppPreferencesStore.Language
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(language == .en
                  ? HepanVisibilityScope.SoftCopy.consentChromeEn
                  : HepanVisibilityScope.SoftCopy.consentChromeZh)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold)
                .accessibilityIdentifier("hepan.visibility.peek.consent")

            Text("@\(username)")
                .font(NorthStarType.display(22))
                .foregroundStyle(Color.northStarParchment)

            if let stem = dayMasterStem, !stem.isEmpty {
                Text("日主 · \(stem)")
                    .font(NorthStarType.body(16))
                    .foregroundStyle(Color.northStarParchment)
            }

            if !mingGongStars.isEmpty {
                Text("命宮 · \(mingGongStars.joined(separator: " "))")
                    .font(NorthStarType.body(16))
                    .foregroundStyle(Color.northStarParchment)
            }

            Text(language == .en
                  ? HepanVisibilityScope.SoftCopy.birthHiddenEn
                  : HepanVisibilityScope.SoftCopy.birthHiddenZh)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarParchment.opacity(0.55))

            Button(language == .en ? "Close" : "關閉") {
                onDismiss()
            }
            .font(NorthStarType.body(15, weight: .medium))
            .foregroundStyle(Color.northStarGold)
            .accessibilityIdentifier("hepan.visibility.peek.close")
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.northStarInk)
        .accessibilityIdentifier("hepan.visibility.peek")
    }
}
