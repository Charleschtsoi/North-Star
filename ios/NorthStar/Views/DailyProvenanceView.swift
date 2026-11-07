import SwiftUI

/// Collapsed-by-default 「何以如此」 dual provenance disclosure (NS-102).
///
/// Lives below the NS-99 skim fold. Never auto-expands on cold open. Free tier
/// shows grounding lines in clear ink — never blurred as a fear teaser.
struct DailyProvenanceView: View {
    let content: DailyProvenance.Content
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    /// Optional secondary hop to 命盤 (never required for reading provenance).
    var onOpenChart: (() -> Void)? = nil
    let onOpen: () -> Void
    let onBaziView: () -> Void
    let onZiweiView: () -> Void

    @State private var expanded = false
    @State private var baziViewFired = false
    @State private var ziweiViewFired = false

    var body: some View {
        if content.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                controlButton
                if expanded {
                    expandedBody
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            .accessibilityIdentifier("dailyProvenance.surface")
            .transaction { txn in
                if reduceMotion { txn.animation = nil }
            }
        }
    }

    // MARK: - Control

    private var controlButton: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) {
                expanded.toggle()
            }
            if expanded {
                onOpen()
                fireLineViewsIfNeeded()
            }
        } label: {
            HStack(spacing: 6) {
                Text(expanded ? copy.collapse : copy.control)
                    .font(NorthStarType.caption(12))
                    .foregroundStyle(Color.northStarGold.opacity(0.95))
                    .tracking(1.1)
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.northStarGold.opacity(0.75))
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("dailyProvenance.control")
        .accessibilityLabel(DailyProvenance.SoftCopy.controlEn)
        .accessibilityHint("Reveals short BaZi and Zi Wei grounding for today’s line")
    }

    // MARK: - Expanded

    private var expandedBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(content.lines) { line in
                lineBlock(line)
            }
            // Free tier: provenance stays readable — never a blur / SoftPaywall teaser.
            Text(copy.freeNote)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityIdentifier("dailyProvenance.freeReadable")
                .accessibilityHidden(true)

            if onOpenChart != nil {
                Button {
                    onOpenChart?()
                } label: {
                    Text(copy.chartHop)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarParchment.opacity(0.7))
                        .underline()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("dailyProvenance.chartHop")
                .accessibilityLabel(DailyProvenance.SoftCopy.chartHopEn)
            }
        }
        .padding(.top, 2)
        .accessibilityIdentifier("dailyProvenance.expanded")
        .onAppear { fireLineViewsIfNeeded() }
    }

    private func lineBlock(_ line: DailyProvenance.Line) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(language == .en ? line.labelEn : line.labelZh)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.7))
                .tracking(1.5)
            Text(line.text)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
                // Never blur free-tier provenance.
                .blur(radius: 0)
        }
        .accessibilityIdentifier(
            line.system == .bazi ? "dailyProvenance.baziLine" : "dailyProvenance.ziweiLine"
        )
    }

    private var copy: Copy {
        Copy.resolve(language: language)
    }

    private func fireLineViewsIfNeeded() {
        guard expanded else { return }
        if content.hasBazi, !baziViewFired {
            baziViewFired = true
            onBaziView()
        }
        if content.hasZiwei, !ziweiViewFired {
            ziweiViewFired = true
            onZiweiView()
        }
    }

    private struct Copy {
        let control: String
        let collapse: String
        let chartHop: String
        let freeNote: String

        static func resolve(language: AppPreferencesStore.Language) -> Copy {
            switch language {
            case .en:
                return Copy(
                    control: DailyProvenance.SoftCopy.controlEn,
                    collapse: DailyProvenance.SoftCopy.collapseEn,
                    chartHop: DailyProvenance.SoftCopy.chartHopEn,
                    freeNote: DailyProvenance.SoftCopy.freeReadableNoteEn
                )
            case .zhHant:
                return Copy(
                    control: DailyProvenance.SoftCopy.controlZh,
                    collapse: DailyProvenance.SoftCopy.collapseZh,
                    chartHop: DailyProvenance.SoftCopy.chartHopZh,
                    freeNote: DailyProvenance.SoftCopy.freeReadableNoteZh
                )
            }
        }
    }
}
