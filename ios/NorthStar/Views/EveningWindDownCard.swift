import SwiftUI
import SwiftData

/// Optional evening reflection card (NS-66 / NS-111 / NS-140).
///
/// Shown when Profile 「晚間收心」 is opted in. One question + one dual-reading
/// sentence + optional private SwiftData journal note (no social share).
/// NS-140 — optional 「留給明天」 seed before 「今晚已收」.
/// Primary finish: save note **or** explicit 「收起今晚」 (journal optional).
struct EveningWindDownCard: View {
    let content: EveningWindDownContent
    let language: AppPreferencesStore.Language
    let profileId: UUID?
    let onShown: () -> Void
    let onJournalSaved: () -> Void
    /// NS-111 — finish tonight without requiring a journal note.
    let onCloseTonight: () -> Void
    /// NS-140 — optional park of 「昨夜所念」 for tomorrow (before close).
    let onMorningSeedSet: (String) -> Void
    /// NS-145 — optional private kept 「今日一句」 context (never replaces seed).
    var keptDailyLine: String? = nil
    var onKeptLineDismiss: (() -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Query private var journalEntries: [EveningJournalEntry]

    @State private var draftNote: String = ""
    @State private var morningSeedDraft: String = ""
    @State private var savedFlash = false
    @State private var seedSavedFlash = false
    @State private var didTrackShown = false
    @State private var keptLineDismissedLocally = false

    init(
        content: EveningWindDownContent,
        language: AppPreferencesStore.Language = .zhHant,
        profileId: UUID? = nil,
        onShown: @escaping () -> Void = {},
        onJournalSaved: @escaping () -> Void = {},
        onCloseTonight: @escaping () -> Void = {},
        onMorningSeedSet: @escaping (String) -> Void = { _ in },
        keptDailyLine: String? = nil,
        onKeptLineDismiss: (() -> Void)? = nil
    ) {
        self.content = content
        self.language = language
        self.profileId = profileId
        self.onShown = onShown
        self.onJournalSaved = onJournalSaved
        self.onCloseTonight = onCloseTonight
        self.onMorningSeedSet = onMorningSeedSet
        self.keptDailyLine = keptDailyLine
        self.onKeptLineDismiss = onKeptLineDismiss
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

            // NS-145 — soft kept-line context; dismissible; does not replace NS-140 seed.
            if let kept = keptDailyLine, !kept.isEmpty, !keptLineDismissedLocally {
                DailyLineBookmarkCrumb(
                    line: kept,
                    language: language,
                    onDismiss: {
                        keptLineDismissedLocally = true
                        onKeptLineDismiss?()
                    },
                    onAppearReshown: {}
                )
                .accessibilityIdentifier("eveningWindDown.keptLine")
            }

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

            // NS-140 — optional one-line seed for tomorrow (before 「今晚已收」).
            Text(language == .en
                 ? MorningSeed.Copy.eveningPromptEn
                 : MorningSeed.Copy.eveningPromptZh)
                .font(NorthStarType.caption(12))
                .foregroundStyle(Color.northStarGold.opacity(0.8))
                .padding(.top, 8)
                .accessibilityIdentifier("eveningWindDown.morningSeedPrompt")

            TextField(
                language == .en
                    ? MorningSeed.Copy.placeholderEn
                    : MorningSeed.Copy.placeholderZh,
                text: $morningSeedDraft,
                axis: .vertical
            )
            .lineLimit(1...2)
            .font(NorthStarType.body(15))
            .foregroundStyle(Color.northStarParchment)
            .padding(12)
            .background(Color.northStarInk.opacity(0.35))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.northStarGold.opacity(0.25), lineWidth: 1)
            )
            .onChange(of: morningSeedDraft) { _, value in
                let maxLen = MorningSeed.maxLength(for: language)
                if value.count > maxLen {
                    morningSeedDraft = String(value.prefix(maxLen))
                }
            }
            .accessibilityIdentifier("eveningWindDown.morningSeedField")

            Button(action: saveMorningSeed) {
                Text(
                    seedSavedFlash
                        ? EveningWindDownL10n.string(EveningWindDownKeys.saved, language: language)
                        : (language == .en ? MorningSeed.Copy.saveEn : MorningSeed.Copy.saveZh)
                )
            }
            .buttonStyle(NorthStarSecondaryButtonStyle())
            .disabled(MorningSeed.normalize(morningSeedDraft, language: language) == nil)
            .accessibilityIdentifier("eveningWindDown.morningSeedSave")

            // NS-111 — finite close without journaling (agency exit).
            Button(action: closeTonight) {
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

    /// NS-140 — park optional seed for tomorrow; does not require closing tonight.
    private func saveMorningSeed() {
        guard let normalized = MorningSeed.normalize(morningSeedDraft, language: language) else {
            return
        }
        onMorningSeedSet(normalized)
        seedSavedFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            seedSavedFlash = false
        }
    }

    /// NS-140 — if a draft seed is present at close, park it before finishing.
    private func closeTonight() {
        if let normalized = MorningSeed.normalize(morningSeedDraft, language: language) {
            onMorningSeedSet(normalized)
        }
        onCloseTonight()
    }
}
