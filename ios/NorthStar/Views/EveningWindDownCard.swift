import SwiftUI
import SwiftData

/// Optional evening reflection card (NS-66 / NS-111).
///
/// Shown when Profile 「晚間收心」 is opted in. One question + one dual-reading
/// sentence + optional private SwiftData journal note (no social share).
/// Primary finish: save note **or** explicit 「收起今晚」 (journal optional).
struct EveningWindDownCard: View {
    let content: EveningWindDownContent
    let language: AppPreferencesStore.Language
    let profileId: UUID?
    let onShown: () -> Void
    let onJournalSaved: () -> Void
    /// NS-111 — finish tonight without requiring a journal note.
    let onCloseTonight: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var journalEntries: [EveningJournalEntry]

    @State private var draftNote: String = ""
    @State private var savedFlash = false
    @State private var didTrackShown = false

    init(
        content: EveningWindDownContent,
        language: AppPreferencesStore.Language = .zhHant,
        profileId: UUID? = nil,
        onShown: @escaping () -> Void = {},
        onJournalSaved: @escaping () -> Void = {},
        onCloseTonight: @escaping () -> Void = {}
    ) {
        self.content = content
        self.language = language
        self.profileId = profileId
        self.onShown = onShown
        self.onJournalSaved = onJournalSaved
        self.onCloseTonight = onCloseTonight
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(EveningWindDownL10n.string(EveningWindDownKeys.title, language: language))
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.9))
                .tracking(3)
                .accessibilityIdentifier("eveningWindDown.title")

            Text(content.question(language: language))
                .font(NorthStarType.display(22, weight: .medium))
                .foregroundStyle(Color.northStarParchment)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("eveningWindDown.question")

            Text(content.dualSentence(language: language))
                .font(NorthStarType.body(15))
                .foregroundStyle(Color.northStarParchment.opacity(0.88))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("eveningWindDown.dualSentence")

            Text(EveningWindDownL10n.string(EveningWindDownKeys.privateNote, language: language))
                .font(NorthStarType.caption(11))
                .foregroundStyle(Color.northStarParchment.opacity(0.45))
                .accessibilityIdentifier("eveningWindDown.privateHint")

            TextField(
                EveningWindDownL10n.string(EveningWindDownKeys.journalPlaceholder, language: language),
                text: $draftNote,
                axis: .vertical
            )
            .lineLimit(3...5)
            .font(NorthStarType.body(15))
            .foregroundStyle(Color.northStarParchment)
            .padding(12)
            .background(Color.northStarInk.opacity(0.35))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.northStarGold.opacity(0.25), lineWidth: 1)
            )
            .accessibilityIdentifier("eveningWindDown.journalField")

            Button(action: saveNote) {
                Text(
                    EveningWindDownL10n.string(
                        savedFlash ? EveningWindDownKeys.saved : EveningWindDownKeys.saveNote,
                        language: language
                    )
                )
            }
            .buttonStyle(NorthStarPrimaryButtonStyle())
            .accessibilityIdentifier("eveningWindDown.saveNote")

            // NS-111 — finite close without journaling (agency exit).
            Button(action: onCloseTonight) {
                Text(EveningCompleteCopy.resolve(language: language).closeCTA)
            }
            .buttonStyle(NorthStarSecondaryButtonStyle())
            .accessibilityIdentifier("eveningWindDown.closeTonight")
            .accessibilityLabel(EveningCompleteCopy.closeCTAEn)
            // Private by default — no social share affordance (NS-66).
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityIdentifier("eveningWindDown.card")
        .accessibilityElement(children: .contain)
        .onAppear {
            hydrateDraft()
            guard !didTrackShown else { return }
            didTrackShown = true
            onShown()
        }
    }

    private var matchingEntry: EveningJournalEntry? {
        EveningJournalStore.existing(
            dayKey: content.dayKey,
            profileId: profileId,
            in: journalEntries
        )
    }

    private func hydrateDraft() {
        if let existing = matchingEntry {
            draftNote = existing.noteText
        }
    }

    private func saveNote() {
        do {
            _ = try EveningJournalStore.save(
                dayKey: content.dayKey,
                profileId: profileId,
                noteText: draftNote,
                in: modelContext,
                existing: journalEntries
            )
            savedFlash = true
            onJournalSaved()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                savedFlash = false
            }
        } catch {
            // Best-effort local save; keep draft so the user can retry.
        }
    }
}
