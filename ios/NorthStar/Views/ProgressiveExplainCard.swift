import SwiftUI

/// Shared 「白話先 · 想學再說」 explain card (NS-134).
///
/// `plainSummary` is always visible. `termDetail` expands in place behind
/// 「想學再說 / Learn the terms」 — never a new infinite article feed.
/// Dual-system cards keep 白話 for both lenses, then optional 術語 for 八字
/// and 紫微 separately.
struct ProgressiveExplainCard: View {
    let content: ProgressiveExplain.Content
    let language: AppPreferencesStore.Language
    /// Session depth preference — cold open always 白話.
    @ObservedObject var depthPreference: ProgressiveExplain.DepthPreference
    var onExpand: ((_ system: ProgressiveExplain.System?) -> Void)? = nil
    var onCollapse: (() -> Void)? = nil
    var onOpenGlossary: ((_ key: String) -> Void)? = nil
    var onOpenExplorePath: ((_ moduleId: String) -> Void)? = nil
    var onAppearCard: (() -> Void)? = nil
    var onDisappearCard: ((_ seconds: Int) -> Void)? = nil
    /// Optional secondary accessibility ids (e.g. NS-95 `dailyTerm.sheet.*`).
    var titleAccessibilityId: String? = nil
    var plainAccessibilityId: String? = nil

    @State private var expandedSystems: Set<ProgressiveExplain.System> = []
    @State private var appearedAt: Date?
    @State private var didApplyInitial = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            let titleText = content.title(language: language)
            if !titleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(titleText)
                    .font(NorthStarType.display(24))
                    .foregroundStyle(Color.northStarParchment)
                    .accessibilityIdentifier(titleAccessibilityId ?? "explain.card.title")
            }

            // Always-visible 白話 block.
            Text(content.plain(language: language))
                .font(NorthStarType.body(16))
                .foregroundStyle(Color.northStarParchment.opacity(0.92))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(plainAccessibilityId ?? "explain.card.plain")

            if content.isDualSystem {
                Text(copy.dualPlainNote)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarParchment.opacity(0.55))
                    .accessibilityIdentifier("explain.card.dualNote")
            }

            if content.isDualSystem {
                ForEach(dualSystems, id: \.self) { system in
                    disclosureControl(for: system)
                    if expandedSystems.contains(system) {
                        ForEach(content.termDetails.filter { $0.system == system }) { detail in
                            termBlock(detail)
                        }
                    }
                }
            } else {
                disclosureControl(for: nil)
                if isFullyExpanded {
                    ForEach(content.termDetails) { detail in
                        termBlock(detail)
                    }
                    if content.termDetails.isEmpty {
                        fallbackLinks
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("explain.card")
        .onAppear {
            applyInitialIfNeeded()
            appearedAt = Date()
            onAppearCard?()
        }
        .onDisappear {
            if let appearedAt {
                let seconds = max(0, Int(Date().timeIntervalSince(appearedAt)))
                onDisappearCard?(seconds)
            }
        }
    }

    // MARK: - Disclosure

    private var dualSystems: [ProgressiveExplain.System] {
        var order: [ProgressiveExplain.System] = []
        for detail in content.termDetails {
            if !order.contains(detail.system), detail.system == .bazi || detail.system == .ziwei {
                order.append(detail.system)
            }
        }
        return order
    }

    private var isFullyExpanded: Bool {
        if content.isDualSystem {
            return dualSystems.allSatisfy { expandedSystems.contains($0) }
        }
        return !expandedSystems.isEmpty
    }

    @ViewBuilder
    private func disclosureControl(for system: ProgressiveExplain.System?) -> some View {
        let expanded: Bool = {
            if let system { return expandedSystems.contains(system) }
            return !expandedSystems.isEmpty
        }()
        Button {
            toggle(system: system)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: expanded ? "chevron.down" : "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.northStarGold.opacity(0.9))
                Text(disclosureLabel(system: system, expanded: expanded))
                    .font(NorthStarType.caption(13))
                    .foregroundStyle(Color.northStarGold.opacity(0.95))
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(system.map { "explain.card.expand.\($0.rawValue)" } ?? "explain.card.expand")
        .accessibilityLabel(
            language == .en
                ? ProgressiveExplain.SoftCopy.expandEn
                : ProgressiveExplain.SoftCopy.expandZh
        )
    }

    private func disclosureLabel(system: ProgressiveExplain.System?, expanded: Bool) -> String {
        if expanded {
            return language == .en
                ? ProgressiveExplain.SoftCopy.collapseEn
                : ProgressiveExplain.SoftCopy.collapseZh
        }
        let base = language == .en
            ? ProgressiveExplain.SoftCopy.expandEn
            : ProgressiveExplain.SoftCopy.expandZh
        if let system {
            let lens = language == .en ? system.rawValue : system.labelZh
            return "\(base) · \(lens)"
        }
        return base
    }

    private func toggle(system: ProgressiveExplain.System?) {
        if let system {
            if expandedSystems.contains(system) {
                expandedSystems.remove(system)
                if expandedSystems.isEmpty {
                    depthPreference.record(.plain)
                    onCollapse?()
                }
            } else {
                expandedSystems.insert(system)
                depthPreference.record(.terms)
                onExpand?(system)
            }
        } else {
            if expandedSystems.isEmpty {
                // Expand all / shared.
                if content.termDetails.isEmpty {
                    expandedSystems.insert(.shared)
                } else {
                    for detail in content.termDetails {
                        expandedSystems.insert(detail.system)
                    }
                }
                depthPreference.record(.terms)
                onExpand?(nil)
            } else {
                expandedSystems.removeAll()
                depthPreference.record(.plain)
                onCollapse?()
            }
        }
    }

    private func applyInitialIfNeeded() {
        guard !didApplyInitial else { return }
        didApplyInitial = true
        // Cold open → never force jargon. Mid-session terms mode → expand.
        if depthPreference.initialExpanded {
            if content.isDualSystem {
                for system in dualSystems {
                    expandedSystems.insert(system)
                }
            } else if content.termDetails.isEmpty {
                expandedSystems.insert(.shared)
            } else {
                for detail in content.termDetails {
                    expandedSystems.insert(detail.system)
                }
            }
        }
    }

    // MARK: - Term block

    @ViewBuilder
    private func termBlock(_ detail: ProgressiveExplain.TermDetail) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(detail.system.labelZh)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarGold.opacity(0.8))
                    .tracking(1.2)
                Text(detail.term(language: language))
                    .font(NorthStarType.display(18))
                    .foregroundStyle(Color.northStarParchment)
            }
            .accessibilityIdentifier("explain.card.term.\(detail.system.rawValue)")

            VStack(alignment: .leading, spacing: 4) {
                Text(copy.mechanicLabel)
                    .font(NorthStarType.caption(11))
                    .foregroundStyle(Color.northStarParchment.opacity(0.5))
                Text(detail.mechanic(language: language))
                    .font(NorthStarType.body(14))
                    .foregroundStyle(Color.northStarParchment.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let placement = detail.placement(language: language) {
                Text(placement)
                    .font(NorthStarType.body(14))
                    .foregroundStyle(Color.northStarParchment.opacity(0.78))
                    .accessibilityIdentifier("explain.card.placement")
            } else {
                fallbackLinks(for: detail)
            }
        }
        .padding(.top, 4)
        .accessibilityIdentifier("explain.card.termBlock")
    }

    @ViewBuilder
    private var fallbackLinks: some View {
        HStack(spacing: 16) {
            if let key = content.termDetails.first?.glossaryKey ?? optionalGlossaryFromId, onOpenGlossary != nil {
                Button {
                    onOpenGlossary?(key)
                } label: {
                    Text(copy.glossaryLink)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .underline()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("explain.card.glossaryLink")
            }
            if let moduleId = content.termDetails.first?.exploreModuleId, onOpenExplorePath != nil {
                Button {
                    onOpenExplorePath?(moduleId)
                } label: {
                    Text(copy.pathLink)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .underline()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("explain.card.pathLink")
            }
        }
    }

    @ViewBuilder
    private func fallbackLinks(for detail: ProgressiveExplain.TermDetail) -> some View {
        HStack(spacing: 16) {
            if let key = detail.glossaryKey, onOpenGlossary != nil {
                Button {
                    onOpenGlossary?(key)
                } label: {
                    Text(copy.glossaryLink)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .underline()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("explain.card.glossaryLink")
            }
            if let moduleId = detail.exploreModuleId, onOpenExplorePath != nil {
                Button {
                    onOpenExplorePath?(moduleId)
                } label: {
                    Text(copy.pathLink)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.9))
                        .underline()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("explain.card.pathLink")
            }
        }
        .accessibilityIdentifier("explain.card.fallback")
    }

    private var optionalGlossaryFromId: String? {
        if content.id.hasPrefix("glossary.") {
            return String(content.id.dropFirst("glossary.".count))
        }
        return nil
    }

    private var copy: CopyBox {
        CopyBox(language: language)
    }

    private struct CopyBox {
        let language: AppPreferencesStore.Language
        var dualPlainNote: String {
            language == .en
                ? ProgressiveExplain.SoftCopy.dualPlainNoteEn
                : ProgressiveExplain.SoftCopy.dualPlainNoteZh
        }
        var mechanicLabel: String {
            language == .en
                ? ProgressiveExplain.SoftCopy.mechanicLabelEn
                : ProgressiveExplain.SoftCopy.mechanicLabelZh
        }
        var glossaryLink: String {
            language == .en
                ? ProgressiveExplain.SoftCopy.glossaryLinkEn
                : ProgressiveExplain.SoftCopy.glossaryLinkZh
        }
        var pathLink: String {
            language == .en
                ? ProgressiveExplain.SoftCopy.pathLinkEn
                : ProgressiveExplain.SoftCopy.pathLinkZh
        }
    }
}
