import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class FavoriteManager {
    static let shared = FavoriteManager()
    private var context: ModelContext?

    private init() {}

    func setup(context: ModelContext) {
        self.context = context
    }

    func isFavorite(regulationID: String) -> Bool {
        guard let context else { return false }
        var d = FetchDescriptor<FavoriteRegulation>(predicate: #Predicate { $0.regulationID == regulationID })
        d.fetchLimit = 1
        return ((try? context.fetch(d).first) != nil)
    }

    func toggle(regulationID: String) {
        guard let context else { return }
        var d = FetchDescriptor<FavoriteRegulation>(predicate: #Predicate { $0.regulationID == regulationID })
        d.fetchLimit = 1
        if let existing = try? context.fetch(d).first {
            context.delete(existing)
        } else {
            context.insert(FavoriteRegulation(regulationID: regulationID))
        }
        try? context.save()
    }

    func allFavoriteRegulationIDs() -> [String] {
        guard let context else { return [] }
        let d = FetchDescriptor<FavoriteRegulation>(sortBy: [SortDescriptor(\.savedAt, order: .reverse)])
        return (try? context.fetch(d).map(\.regulationID)) ?? []
    }
}
