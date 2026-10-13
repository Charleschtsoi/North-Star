import Foundation
import SwiftData

/// Private evening journal note persisted on-device (NS-66).
///
/// Never shared socially by default — local SwiftData only.
@Model
final class EveningJournalEntry {
    @Attribute(.unique) var id: UUID
    /// Local civil day key (`yyyy-MM-dd`).
    var dayKey: String
    /// Optional profile ownership (multi-chart).
    var profileId: UUID?
    /// User-authored private note.
    var noteText: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        dayKey: String,
        profileId: UUID? = nil,
        noteText: String = "",
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.dayKey = dayKey
        self.profileId = profileId
        self.noteText = noteText
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// Helpers for upserting a day-bound private evening note (NS-66).
enum EveningJournalStore {
    /// Maximum characters kept for a private note (finite, calm).
    static let maxNoteCharacters = 280

    /// Find today's note for a profile (or the unbound day note).
    static func existing(
        dayKey: String,
        profileId: UUID?,
        in entries: [EveningJournalEntry]
    ) -> EveningJournalEntry? {
        entries.first { entry in
            entry.dayKey == dayKey && entry.profileId == profileId
        }
    }

    /// Upsert a private note. Empty trimmed text deletes the entry when present.
    @discardableResult
    static func save(
        dayKey: String,
        profileId: UUID?,
        noteText: String,
        in context: ModelContext,
        existing entries: [EveningJournalEntry]
    ) throws -> EveningJournalEntry? {
        let trimmed = String(noteText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNoteCharacters))
        if let found = existing(dayKey: dayKey, profileId: profileId, in: entries) {
            if trimmed.isEmpty {
                context.delete(found)
                try context.save()
                return nil
            }
            found.noteText = trimmed
            found.updatedAt = .now
            try context.save()
            return found
        }
        guard !trimmed.isEmpty else { return nil }
        let entry = EveningJournalEntry(
            dayKey: dayKey,
            profileId: profileId,
            noteText: trimmed
        )
        context.insert(entry)
        try context.save()
        return entry
    }
}
