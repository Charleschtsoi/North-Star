import SwiftUI

/// Finite 「何以如此」 sheet for 合盤 dual provenance (NS-133).
///
/// Control sits near NS-105 weather / NS-118 today glance. One dismissible sheet —
/// no nested “ask more” feed. Free tier shows grounding in clear ink (never blur /
/// SoftPaywall teaser). Optional 「在命盤看看」 hops to **self** chart only.
struct HepanWhyProvenanceView: View {
    let content: HepanWhyProvenance.Content
    let language: AppPreferencesStore.Language
    let reduceMotion: Bool
    /// Soft self-chart hop (NS-69); never friend full chart unless NS-119 mutual.
    var onOpenSelfChart: (() -> Void)? = nil
    let onOpen: (_ dualShown: Bool) -> Void
    let onComplete: () -> Void
    let onDualShown: () -> Void

    @State private var showSheet = false
    @State private var dualShownFired = false

    var body: some View {
        if content.isEmpty {
            EmptyView()
        } else {
            Button {
                showSheet = true
                onOpen(content.showsDual)
                fireDualShownIfNeeded()
            } label: {
                HStack(spacing: 6) {
                    Text(copy.control)
                        .font(NorthStarType.caption(12))
                        .foregroundStyle(Color.northStarGold.opacity(0.95))
                        .tracking(1.1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color.northStarGold.opacity(0.75))
                }
                .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hepanWhy.control")
            .accessibilityLabel(HepanWhyProvenance.SoftCopy.controlEn)
            .accessibilityHint("Opens a short BaZi and Zi Wei grounding sheet for this pair")
            .sheet(isPresented: $showSheet, onDismiss: {
                onComplete()
            }) {
                sheetBody
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .transaction { txn in
                if reduceMotion { txn.animation = nil }
            }
        }
    }

    // MARK: - Sheet

    private var sheetBody: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    pairHeader
                    dualGroundingLabel
                    ForEach(content.bullets) { bullet in
                        bulletBlock(bullet)
                    }
                    if let note = content.softDivergeNote(language: language) {
                        Text(note)
                            .font(NorthStarType.body(14))
                            .foregroundStyle(Color.northStarParchment.opacity(0.72))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("hepanWhy.softDiverge")
                    }
                    agencyBlock
                    freeNote
                    if content.allowsSelfChartHop, onOpenSelfChart != nil {
                        Button {
                            onOpenSelfChart?()
                            showSheet = false
                        } label: {
                            Text(copy.chartHop)
                                .font(NorthStarType.caption(12))
                                .foregroundStyle(Color.northStarParchment.opacity(0.7))
                                .underline()
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("hepanWhy.chartHop")
                        .accessibilityLabel(HepanWhyProvenance.SoftCopy.chartHopEn)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 20)
            }
            .background(Color.northStarInk.ignoresSafeArea())
            .navigationTitle(copy.sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(copy.dismiss) {
                        showSheet = false
                    }
                    .accessibilityIdentifier("hepanWhy.dismiss")
                }
            }
            .accessibilityIdentifier("hepanWhy.sheet")
            .onAppear { fireDualShownIfNeeded() }
        }
        // Never SoftPaywall / blur as a fear teaser on free MVP.
        .blur(radius: 0)
    }

    private var pairHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(copy.pairHeader)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.7))
                .tracking(1.5)
            Text("@\(content.friendUsername) · \(content.lens.label(language: language))")
                .font(NorthStarType.body(15, weight: .medium))
                .foregroundStyle(Color.northStarParchment.opacity(0.9))
                .accessibilityIdentifier("hepanWhy.pairHeader")
        }
    }

    private var dualGroundingLabel: some View {
        Text(language == .en
             ? HepanWhyProvenance.SoftCopy.dualGroundingEn
             : HepanWhyProvenance.SoftCopy.dualGroundingZh)
            .font(NorthStarType.caption(11))
            .foregroundStyle(Color.northStarGold.opacity(0.55))
            .accessibilityIdentifier("hepanWhy.dualLabel")
    }

    private func bulletBlock(_ bullet: HepanWhyProvenance.Bullet) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(language == .en ? bullet.labelEn : bullet.labelZh)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.7))
                .tracking(1.5)
            Text(bullet.text)
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
                .blur(radius: 0)
        }
        .accessibilityIdentifier(
            bullet.system == .bazi ? "hepanWhy.baziBullet" : "hepanWhy.ziweiBullet"
        )
    }

    private var agencyBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(copy.agencyLabel)
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarGold.opacity(0.7))
                .tracking(1.5)
            Text(content.agency(language: language))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityIdentifier("hepanWhy.agency")
    }

    private var freeNote: some View {
        Text(copy.freeNote)
            .font(NorthStarType.caption(11))
            .foregroundStyle(Color.northStarParchment.opacity(0.45))
            .accessibilityIdentifier("hepanWhy.freeReadable")
            .accessibilityHidden(true)
    }

    private var copy: Copy {
        Copy.resolve(language: language)
    }

    private func fireDualShownIfNeeded() {
        guard content.showsDual, !dualShownFired else { return }
        dualShownFired = true
        onDualShown()
    }

    private struct Copy {
        let control: String
        let sheetTitle: String
        let pairHeader: String
        let agencyLabel: String
        let dismiss: String
        let chartHop: String
        let freeNote: String

        static func resolve(language: AppPreferencesStore.Language) -> Copy {
            switch language {
            case .en:
                return Copy(
                    control: HepanWhyProvenance.SoftCopy.controlEn,
                    sheetTitle: HepanWhyProvenance.SoftCopy.sheetTitleEn,
                    pairHeader: HepanWhyProvenance.SoftCopy.pairHeaderEn,
                    agencyLabel: HepanWhyProvenance.SoftCopy.agencyLabelEn,
                    dismiss: HepanWhyProvenance.SoftCopy.dismissEn,
                    chartHop: HepanWhyProvenance.SoftCopy.chartHopEn,
                    freeNote: HepanWhyProvenance.SoftCopy.freeNoteEn
                )
            case .zhHant:
                return Copy(
                    control: HepanWhyProvenance.SoftCopy.controlZh,
                    sheetTitle: HepanWhyProvenance.SoftCopy.sheetTitleZh,
                    pairHeader: HepanWhyProvenance.SoftCopy.pairHeaderZh,
                    agencyLabel: HepanWhyProvenance.SoftCopy.agencyLabelZh,
                    dismiss: HepanWhyProvenance.SoftCopy.dismissZh,
                    chartHop: HepanWhyProvenance.SoftCopy.chartHopZh,
                    freeNote: HepanWhyProvenance.SoftCopy.freeNoteZh
                )
            }
        }
    }
}
