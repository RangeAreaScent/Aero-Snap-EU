import Foundation
import Observation
import SwiftData

/// Per-AD user notes (e.g. compliance interpretation, shop-specific
/// reminders). Notes are global to the AD — for tail-specific compliance
/// state see `RegulationCollectionItem.notes`.
@Observable
@MainActor
final class RegulationNoteManager {
    static let shared = RegulationNoteManager()
    private var context: ModelContext?

    private init() {}

    func setup(context: ModelContext) {
        self.context = context
    }

    func note(for regulationID: String) -> RegulationNote? {
        guard let context else { return nil }
        var d = FetchDescriptor<RegulationNote>(predicate: #Predicate { $0.regulationID == regulationID })
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }

    func hasNote(for regulationID: String) -> Bool {
        note(for: regulationID)?.body.isEmpty == false
    }

    /// Save (insert or update). Empty/whitespace text deletes the note instead.
    func save(regulationID: String, body: String) {
        guard let context else { return }
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            delete(regulationID: regulationID)
            return
        }
        if let existing = note(for: regulationID) {
            existing.body = trimmed
            existing.updatedAt = .now
        } else {
            context.insert(RegulationNote(regulationID: regulationID, body: trimmed))
        }
        try? context.save()
    }

    func delete(regulationID: String) {
        guard let context, let existing = note(for: regulationID) else { return }
        context.delete(existing)
        try? context.save()
    }
}
