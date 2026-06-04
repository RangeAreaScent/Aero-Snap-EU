import Foundation
import SwiftData

/// Versioned schemas + migration plan for the SwiftData store.
///
/// Convention:
///   - V1 model shapes are defined as NESTED classes inside
///     `AeroSnapEUSchemaV1`. They are FROZEN — the only reason they
///     still ship in the binary is so the migration stage can read
///     V1 rows when copying them forward to V2.
///   - V2 model shapes live at top-level in
///     `Data/SwiftData/SwiftDataModels.swift` and are referenced from
///     `AeroSnapEUSchemaV2`. Those are the types the rest of the app
///     uses day-to-day.
///   - The migration from V1 → V2 is `MigrationStage.custom` because
///     SwiftData's lightweight migration can rename properties via
///     `@Attribute(originalName:)` but does not rename the @Model
///     class. The custom stage explicitly enumerates V1 rows and
///     creates V2 equivalents.
///
/// Future versions append a new `SchemaVN` enum + a new stage. Never
/// edit a frozen version in place.

enum AeroSnapEUSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [FavoriteAD.self, AircraftCollection.self,
         AircraftCollectionItem.self, ADNote.self]
    }

    // MARK: - V1 frozen model shapes
    //
    // The originals from before Phase B.5. Names + property names are
    // preserved verbatim so SwiftData can read existing on-disk V1
    // stores. Phase B.5's migration stage copies these forward into
    // the V2 top-level models.

    @Model
    final class FavoriteAD {
        @Attribute(.unique) var adNumber: String
        var savedAt: Date
        init(adNumber: String, savedAt: Date = .now) {
            self.adNumber = adNumber
            self.savedAt = savedAt
        }
    }

    @Model
    final class AircraftCollection {
        @Attribute(.unique) var name: String
        var kindRaw: String
        var icon: String
        var model: String?
        var manufacturer: String?
        var notes: String?
        var createdAt: Date

        @Relationship(deleteRule: .cascade,
                      inverse: \AircraftCollectionItem.collection)
        var items: [AircraftCollectionItem] = []

        init(name: String, kindRaw: String = "aircraft",
             icon: String = "✈️",
             model: String? = nil, manufacturer: String? = nil,
             notes: String? = nil, createdAt: Date = .now) {
            self.name = name
            self.kindRaw = kindRaw
            self.icon = icon
            self.model = model
            self.manufacturer = manufacturer
            self.notes = notes
            self.createdAt = createdAt
        }
    }

    @Model
    final class AircraftCollectionItem {
        var adNumber: String
        var complied: Bool
        var compliedAt: Date?
        var notes: String?
        var collection: AircraftCollection?

        init(adNumber: String, complied: Bool = false,
             compliedAt: Date? = nil, notes: String? = nil) {
            self.adNumber = adNumber
            self.complied = complied
            self.compliedAt = compliedAt
            self.notes = notes
        }
    }

    @Model
    final class ADNote {
        var adNumber: String
        var body: String
        var updatedAt: Date
        init(adNumber: String, body: String, updatedAt: Date = .now) {
            self.adNumber = adNumber
            self.body = body
            self.updatedAt = updatedAt
        }
    }
}

enum AeroSnapEUSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [FavoriteRegulation.self, RegulationCollection.self,
         RegulationCollectionItem.self, RegulationNote.self]
    }
}

/// Migration plan covering every schema version we've ever shipped.
/// Each future stage describes how to move from version N to N+1 —
/// either `lightweight` (SwiftData figures it out from the diff) or
/// `custom` (closure to transform rows manually).
enum AeroSnapEUMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [AeroSnapEUSchemaV1.self, AeroSnapEUSchemaV2.self]
    }

    static var stages: [MigrationStage] {
        [migrateV1toV2]
    }

    /// V1 → V2: copy `FavoriteAD`/`AircraftCollection`/
    /// `AircraftCollectionItem`/`ADNote` rows into the renamed V2
    /// shapes. The Phase A data layer stored EASA regulation row ids
    /// (e.g. `part-145-145-a-50`) in the V1 `adNumber` column, so
    /// the column rename is pure metadata.
    static let migrateV1toV2 = MigrationStage.custom(
        fromVersion: AeroSnapEUSchemaV1.self,
        toVersion: AeroSnapEUSchemaV2.self,
        willMigrate: { context in
            // Favorites
            let v1Favorites = try context.fetch(
                FetchDescriptor<AeroSnapEUSchemaV1.FavoriteAD>()
            )
            for old in v1Favorites {
                context.insert(FavoriteRegulation(
                    regulationID: old.adNumber,
                    savedAt: old.savedAt
                ))
            }

            // Notes
            let v1Notes = try context.fetch(
                FetchDescriptor<AeroSnapEUSchemaV1.ADNote>()
            )
            for old in v1Notes {
                context.insert(RegulationNote(
                    regulationID: old.adNumber,
                    body: old.body,
                    updatedAt: old.updatedAt
                ))
            }

            // Collections + items. Rebuild the relationship by
            // creating the V2 collection first, then its items.
            let v1Collections = try context.fetch(
                FetchDescriptor<AeroSnapEUSchemaV1.AircraftCollection>()
            )
            for old in v1Collections {
                let new = RegulationCollection(
                    name: old.name,
                    kind: CollectionKind(rawValue: old.kindRaw) ?? .folder,
                    icon: old.icon,
                    model: old.model,
                    manufacturer: old.manufacturer,
                    notes: old.notes,
                    createdAt: old.createdAt
                )
                context.insert(new)
                for oldItem in old.items {
                    let newItem = RegulationCollectionItem(
                        regulationID: oldItem.adNumber,
                        complied: oldItem.complied,
                        compliedAt: oldItem.compliedAt,
                        notes: oldItem.notes
                    )
                    newItem.collection = new
                    context.insert(newItem)
                }
            }

            try context.save()

            // Drop V1 rows so the store doesn't double-count after
            // migration. SwiftData retires the V1 entities once we
            // move past this stage; the explicit delete keeps the
            // on-disk file smaller until the next vacuum.
            for old in v1Favorites { context.delete(old) }
            for old in v1Notes { context.delete(old) }
            for old in v1Collections { context.delete(old) }
            try context.save()
        },
        didMigrate: nil
    )
}
