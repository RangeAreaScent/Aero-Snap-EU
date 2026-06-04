import Foundation
import SwiftData

// V2 models (current). The V1 placeholder shapes
// (`FavoriteAD` / `AircraftCollection` / `AircraftCollectionItem` /
// `ADNote` with the `adNumber` column) live as nested types inside
// `AeroSnapEUSchemaV1` in SchemaMigration.swift, frozen, so the
// migration plan can read them when copying rows forward.
//
// Phase B.5 (2026-06-03) introduced this V2:
//   - Class renames: FavoriteAD→FavoriteRegulation, AircraftCollection→
//     RegulationCollection, AircraftCollectionItem→
//     RegulationCollectionItem, ADNote→RegulationNote.
//   - Column rename: `adNumber` → `regulationID` (the value was always
//     an EASA regulation row id in Phase A, the column name just
//     hadn't caught up).
//
// Both renames are surfaced to SwiftData via a custom `MigrationStage`
// (`AeroSnapEUMigrationPlan.stages[0]`) which copies V1 rows → V2.

@Model
final class FavoriteRegulation {
    @Attribute(.unique) var regulationID: String
    var savedAt: Date

    init(regulationID: String, savedAt: Date = .now) {
        self.regulationID = regulationID
        self.savedAt = savedAt
    }
}

enum CollectionKind: String, Codable, CaseIterable {
    case aircraft      // tail-number grouping (manual add — auto-match removed in Phase A)
    case folder        // generic grouping

    var displayName: String {
        switch self {
        case .aircraft: return "Aircraft"
        case .folder:   return "Folder"
        }
    }

    var iconName: String {
        switch self {
        case .aircraft: return "airplane"
        case .folder:   return "folder.fill"
        }
    }

    /// Default user-facing icon (emoji) when the user doesn't pick one.
    var defaultIcon: String {
        switch self {
        case .aircraft: return "✈️"
        case .folder:   return "📋"
        }
    }
}

@Model
final class RegulationCollection {
    @Attribute(.unique) var name: String
    var kindRaw: String                      // backing for CollectionKind
    var icon: String                         // emoji ("✈️") OR SF Symbol name
    var model: String?                       // aircraft kind: model
    var manufacturer: String?                // aircraft kind: manufacturer
    var notes: String?
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \RegulationCollectionItem.collection)
    var items: [RegulationCollectionItem] = []

    var kind: CollectionKind {
        get { CollectionKind(rawValue: kindRaw) ?? .aircraft }
        set { kindRaw = newValue.rawValue }
    }

    init(name: String, kind: CollectionKind = .aircraft,
         icon: String? = nil,
         model: String? = nil, manufacturer: String? = nil,
         notes: String? = nil, createdAt: Date = .now) {
        self.name = name
        self.kindRaw = kind.rawValue
        self.icon = icon ?? kind.defaultIcon
        self.model = model
        self.manufacturer = manufacturer
        self.notes = notes
        self.createdAt = createdAt
    }
}

@Model
final class RegulationCollectionItem {
    var regulationID: String
    var complied: Bool
    var compliedAt: Date?
    var notes: String?
    var collection: RegulationCollection?

    init(regulationID: String, complied: Bool = false, compliedAt: Date? = nil,
         notes: String? = nil) {
        self.regulationID = regulationID
        self.complied = complied
        self.compliedAt = compliedAt
        self.notes = notes
    }
}

@Model
final class RegulationNote {
    var regulationID: String
    var body: String
    var updatedAt: Date

    init(regulationID: String, body: String, updatedAt: Date = .now) {
        self.regulationID = regulationID
        self.body = body
        self.updatedAt = updatedAt
    }
}
