import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class RegulationCollectionManager {
    static let shared = RegulationCollectionManager()
    private var context: ModelContext?

    private init() {}

    func setup(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    func create(name: String, kind: CollectionKind = .aircraft,
                icon: String? = nil,
                model: String? = nil, notes: String? = nil) -> RegulationCollection? {
        guard let context, !name.isEmpty else { return nil }
        let collection = RegulationCollection(name: name, kind: kind,
                                            icon: icon,
                                            model: model, notes: notes)
        context.insert(collection)
        try? context.save()
        return collection
    }

    func addItem(_ regulationID: String, to collection: RegulationCollection) {
        guard let context else { return }
        // Avoid duplicates within a folder.
        if collection.items.contains(where: { $0.regulationID == regulationID }) { return }
        let item = RegulationCollectionItem(regulationID: regulationID)
        item.collection = collection
        context.insert(item)
        try? context.save()
    }

    func removeItem(_ item: RegulationCollectionItem) {
        context?.delete(item)
        try? context?.save()
    }

    func setModel(_ collection: RegulationCollection, model: String) {
        collection.model = model
        try? context?.save()
    }

    func delete(_ collection: RegulationCollection) {
        context?.delete(collection)
        try? context?.save()
    }
}
