import Foundation

// MARK: - EASA Easy Access Rules row
//
// Stage 2 Phase B (2026-06-03): consolidated Phase A's two placeholder
// structs (ADSummary + FARSection) into a single EASARegulation. The
// Parts browser and Search results both render the same shape — the
// distinction was only cosmetic.
//
// SwiftData layer (`FavoriteRegulation`, `RegulationCollectionItem`,
// `RegulationNote`) was renamed in Phase B.5 to use `regulationID`
// as the column name. The computed accessor here is kept as a
// historical convenience; the underlying property is `id`.

struct EASARegulation: Identifiable, Hashable, Codable, Sendable {
    let id: String              // "part-145-145-a-50"
    let sectionId: String       // "145.A.50"
    let partCode: String        // "Part-145"
    let subpart: String?        // "A"
    let heading: String         // "Certification of maintenance"
    let citation: String        // "Part-145 point 145.A.50"
    let lastAmended: String?    // ISO 8601 "2025-09-02"

    /// SwiftData stores key on `regulationID`; this accessor mirrors
    /// `id` so call sites can pass either to the manager APIs.
    var regulationID: String { id }
}

struct EASARegulationDetail: Hashable, Sendable {
    let summary: EASARegulation
    let regulationRoot: String  // "EU 1321/2014"
    let body: String            // IR text
    let amcText: String?        // joined AMC topics
    let gmText: String?         // joined GM topics
}

// MARK: - Type Certificate Data Sheet (EASA TCDS)

struct TCDSummary: Identifiable, Hashable, Sendable {
    var id: String { tcdsNumber }
    let tcdsNumber: String        // "EASA.A.064"
    let category: String          // "Aircraft" / "Engine" / "Propeller"
    let manufacturer: String
    let models: String            // CSV
    let issueDate: String?
    let lastRevision: String?
    let specifications: String    // JSON blob
    let pdfURL: URL?
}

// MARK: - Topic index (workflow shortcut)

struct AviationTopic: Identifiable, Hashable, Sendable {
    var id: String { slug }
    let slug: String              // "release-to-service"
    let name: String              // "Certificate of Release to Service"
    let description: String?
    let relatedParts: String?     // "Part-145 145.A.50, Part-M M.A.801"
}

// MARK: - Part-66 licence reference

struct Part66Category: Identifiable, Hashable, Sendable {
    var id: String { code }
    let code: String              // "B1.1"
    let name: String              // "B1.1 — Aeroplanes Turbine"
    let privileges: String?
    let basicExperience: String?
    let relatedModules: String?   // CSV: "1,2,3,4,5,6,7A,8,9A,10,11A,11B,11C,15,17A"
}

struct Part66Module: Identifiable, Hashable, Sendable {
    var id: String { number }
    let number: String            // "1", "7A", "7B"
    let name: String              // "Mathematics"
    let description: String?
    let requiredFor: String?      // "A,B1,B2,B3,L"
}

// MARK: - Certification Specifications (CS-XX)

struct CertificationSpec: Identifiable, Hashable, Sendable {
    var id: String { code }
    let code: String              // "CS-25"
    let name: String              // "Large Aeroplanes"
    let description: String?
    let currentAmendment: String? // "Amendment 28"
    let issueDate: String?        // "2024-12-10"
    let pdfURL: URL?              // EASA Document Library landing page
}
