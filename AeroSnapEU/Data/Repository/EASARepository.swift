import Foundation
import SQLite3

/// Read-only access to `aero_snap_eu_v1.sqlite` (bundled).
///
/// Uses the SQLite3 C API via the Swift stdlib bridge. No third-party deps —
/// keeps the build matrix simple. (ICD Snap uses GRDB; Aero deliberately
/// stays dependency-light to keep iOS+desktop ports symmetric.)
///
/// All public entrypoints are `async`. The actor serializes statement
/// preparation; SQLite itself is opened in read-only mode so concurrent
/// reads are safe.
///
/// Stage 2 Phase A: rewritten for EU schema. Methods that have no
/// equivalent in the EASA corpus (AD#, Make/Model, ATA chapter, Advisory
/// Circular search) are gone. The Stage 1 placeholder name
/// `EASARepository` is kept; Phase B renames to `EASARepository`.
actor EASARepository {
    static let shared = EASARepository()

    private let db: OpaquePointer?

    private init() {
        self.db = Self.openBundledDatabase()
    }

    private static func openBundledDatabase() -> OpaquePointer? {
        guard let path = Bundle.main.path(forResource: "aero_snap_eu_v1",
                                          ofType: "sqlite") else {
            assertionFailure("aero_snap_eu_v1.sqlite is missing from the app bundle.")
            return nil
        }
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        let rc = sqlite3_open_v2(path, &handle, flags, nil)
        guard rc == SQLITE_OK else {
            assertionFailure("Failed to open aero_snap_eu_v1.sqlite: \(rc)")
            return nil
        }
        return handle
    }

    // MARK: - Search modes (SPEC §4)
    //
    // EU search modes:
    //   - Regulation ID    → `searchRegulationBySection`
    //   - Part browse      → `regulationsByPart` (via PartsView)
    //   - Topic            → `searchTopics`
    //   - TCDS             → `searchTCDS`
    //   - AMC/GM FTS       → `searchRegulationFTS`

    /// Direct section-id lookup ("145.A.50", "M.A.301", "66.A.20").
    /// Matches by section_id prefix so partial entries like "145.A"
    /// return the whole subpart.
    func searchRegulationBySection(prefix raw: String, limit: Int = 50) async -> [EASARegulation] {
        guard let db else { return [] }
        let needle = raw.trimmingCharacters(in: .whitespaces).uppercased()
        guard !needle.isEmpty else { return [] }
        let sql = """
            SELECT id, section_id, part_code, subpart, heading, citation, last_amended
            FROM easa_regulations
            WHERE UPPER(section_id) LIKE ?
            ORDER BY part_code, section_id
            LIMIT ?
            """
        return query(db: db, sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, needle + "%", -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 2, Int32(limit))
        }, map: Self.readRegulationSummary)
    }

    /// FTS5 search across body + AMC + GM + heading + citation.
    func searchRegulationFTS(_ raw: String, limit: Int = 50) async -> [EASARegulation] {
        guard let db else { return [] }
        let q = Self.makeFTSQuery(from: raw)
        guard !q.isEmpty else { return [] }
        let sql = """
            SELECT r.id, r.section_id, r.part_code, r.subpart, r.heading, r.citation, r.last_amended
            FROM regulation_fts f
            JOIN easa_regulations r ON f.rowid = r.rowid
            WHERE regulation_fts MATCH ?
            ORDER BY rank
            LIMIT ?
            """
        return query(db: db, sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, q, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 2, Int32(limit))
        }, map: Self.readRegulationSummary)
    }

    /// Topic-index search. Stage 2 returns [] until topics_seed.jsonl
    /// lands (Stage 2.5).
    func searchTopics(_ raw: String, limit: Int = 50) async -> [AviationTopic] {
        guard let db else { return [] }
        let tokens = raw.searchTokens()
        guard !tokens.isEmpty else { return [] }
        let clauses = Array(repeating: "(topic_name LIKE ? OR description LIKE ? OR related_parts LIKE ?)",
                            count: tokens.count).joined(separator: " AND ")
        let sql = """
            SELECT topic_slug, topic_name, description, related_parts
            FROM aviation_topics
            WHERE \(clauses)
            ORDER BY topic_name
            LIMIT ?
            """
        return query(db: db, sql: sql, bind: { stmt in
            var idx: Int32 = 1
            for token in tokens {
                let needle = "%" + token + "%"
                sqlite3_bind_text(stmt, idx, needle, -1, SQLITE_TRANSIENT); idx += 1
                sqlite3_bind_text(stmt, idx, needle, -1, SQLITE_TRANSIENT); idx += 1
                sqlite3_bind_text(stmt, idx, needle, -1, SQLITE_TRANSIENT); idx += 1
            }
            sqlite3_bind_int(stmt, idx, Int32(limit))
        }, map: { stmt in
            AviationTopic(
                slug: Self.column(stmt, 0) ?? "",
                name: Self.column(stmt, 1) ?? "",
                description: Self.column(stmt, 2),
                relatedParts: Self.column(stmt, 3)
            )
        })
    }

    // MARK: - Detail loader

    /// Load the full regulation (body + AMC + GM) by its row id
    /// (e.g. `part-145-145-a-50`).
    func regulation(byID id: String) async -> EASARegulationDetail? {
        guard let db else { return nil }
        let sql = """
            SELECT id, section_id, part_code, subpart, heading, citation, last_amended,
                   body, amc_text, gm_text, regulation_root
            FROM easa_regulations
            WHERE id = ?
            LIMIT 1
            """
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_text(stmt, 1, id, -1, SQLITE_TRANSIENT)
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }

        let summary = EASARegulation(
            id: Self.column(stmt, 0) ?? "",
            sectionId: Self.column(stmt, 1) ?? "",
            partCode: Self.column(stmt, 2) ?? "",
            subpart: Self.column(stmt, 3),
            heading: Self.column(stmt, 4) ?? "",
            citation: Self.column(stmt, 5) ?? "",
            lastAmended: Self.column(stmt, 6)
        )
        return EASARegulationDetail(
            summary: summary,
            regulationRoot: Self.column(stmt, 10) ?? "",
            body: Self.column(stmt, 7) ?? "",
            amcText: Self.column(stmt, 8),
            gmText: Self.column(stmt, 9)
        )
    }

    // MARK: - TCDS (unchanged shape from US sibling, repointed to EU table)

    func searchTCDS(_ raw: String, limit: Int = 50) async -> [TCDSummary] {
        guard let db else { return [] }
        let tokens = raw.searchTokens()
        guard !tokens.isEmpty else { return [] }
        let clauses = Array(repeating:
            "(tcds_number LIKE ? OR manufacturer LIKE ? OR models LIKE ?)",
            count: tokens.count
        ).joined(separator: " AND ")
        let sql = """
            SELECT tcds_number, category, manufacturer, models, issue_date,
                   last_revision, specifications, pdf_url
            FROM type_certificates
            WHERE \(clauses)
            ORDER BY manufacturer, tcds_number
            LIMIT ?
            """
        return query(db: db, sql: sql, bind: { stmt in
            var idx: Int32 = 1
            for token in tokens {
                let needle = "%" + token + "%"
                sqlite3_bind_text(stmt, idx, needle, -1, SQLITE_TRANSIENT); idx += 1
                sqlite3_bind_text(stmt, idx, needle, -1, SQLITE_TRANSIENT); idx += 1
                sqlite3_bind_text(stmt, idx, needle, -1, SQLITE_TRANSIENT); idx += 1
            }
            sqlite3_bind_int(stmt, idx, Int32(limit))
        }, map: Self.readTCDS)
    }

    func allTCDS(category: String? = nil, limit: Int = 5000) async -> [TCDSummary] {
        guard let db else { return [] }
        let (sql, hasFilter) = category.map { _ in
            ("""
            SELECT tcds_number, category, manufacturer, models, issue_date,
                   last_revision, specifications, pdf_url
            FROM type_certificates
            WHERE category = ?
            ORDER BY manufacturer, tcds_number
            LIMIT ?
            """, true)
        } ?? ("""
            SELECT tcds_number, category, manufacturer, models, issue_date,
                   last_revision, specifications, pdf_url
            FROM type_certificates
            ORDER BY manufacturer, tcds_number
            LIMIT ?
            """, false)

        return query(db: db, sql: sql, bind: { stmt in
            if hasFilter, let cat = category {
                sqlite3_bind_text(stmt, 1, cat, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int(stmt, 2, Int32(limit))
            } else {
                sqlite3_bind_int(stmt, 1, Int32(limit))
            }
        }, map: Self.readTCDS)
    }

    // MARK: - Part-66 licence reference

    /// All Part-66 categories (A1/A2/A3/A4 / B1.1-1.4 / B2 / B2L / B3 /
    /// C / L), ordered for display (A's first, then B's, then C and L).
    func allPart66Categories() async -> [Part66Category] {
        guard let db else { return [] }
        let sql = """
            SELECT category_code, category_name, privileges,
                   basic_experience, related_modules
            FROM part66_categories
            ORDER BY category_code
            """
        return query(db: db, sql: sql, bind: { _ in }, map: Self.readPart66Category)
    }

    func part66Category(code: String) async -> Part66Category? {
        guard let db else { return nil }
        let sql = """
            SELECT category_code, category_name, privileges,
                   basic_experience, related_modules
            FROM part66_categories WHERE category_code = ? LIMIT 1
            """
        let rows: [Part66Category] = query(db: db, sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, code, -1, SQLITE_TRANSIENT)
        }, map: Self.readPart66Category)
        return rows.first
    }

    /// All Part-66 modules (1, 2, 3, 4, 5, 6, 7A, 7B, 8, 9A, 9B, 10,
    /// 11A, 11B, 11C, 12, 13, 14, 15, 16, 17A, 17B), ordered numerically.
    func allPart66Modules() async -> [Part66Module] {
        guard let db else { return [] }
        let sql = """
            SELECT module_number, module_name, description, required_for
            FROM part66_modules
            """
        let rows: [Part66Module] = query(db: db, sql: sql, bind: { _ in }, map: Self.readPart66Module)
        return rows.sorted(by: Self.moduleOrder)
    }

    // MARK: - Certification Specifications (CS-XX)

    /// All CS-XX metadata rows (CS-22 / CS-23 / CS-25 / CS-27 / CS-29 /
    /// CS-E / CS-P / CS-VLA / CS-LSA / CS-31HB/GB / CS-APU / CS-ETSO /
    /// CS-AWO / CS-ACNS / CS-MMEL / CS-FCD / CS-CCD / CS-FSTD(A) /
    /// CS-FSTD(H) / CS-VTOL / CS-DEF). Bodies are not bundled —
    /// `pdfURL` points at the authoritative EASA Document Library
    /// landing page per spec §1.1.
    func allCertificationSpecs() async -> [CertificationSpec] {
        guard let db else { return [] }
        let sql = """
            SELECT cs_code, cs_name, description, current_amendment,
                   issue_date, pdf_url
            FROM certification_specs
            ORDER BY cs_code
            """
        return query(db: db, sql: sql, bind: { _ in }, map: Self.readCertificationSpec)
    }

    func certificationSpec(code: String) async -> CertificationSpec? {
        guard let db else { return nil }
        let sql = """
            SELECT cs_code, cs_name, description, current_amendment,
                   issue_date, pdf_url
            FROM certification_specs WHERE cs_code = ? LIMIT 1
            """
        let rows: [CertificationSpec] = query(db: db, sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, code, -1, SQLITE_TRANSIENT)
        }, map: Self.readCertificationSpec)
        return rows.first
    }

    // MARK: - Parts browser (mirrors US `allFARParts` / `farSections(part:)`)

    /// Distinct Part codes present in the bundled regulations table,
    /// ordered with Part-M / Part-ML / Part-T first (Continuing
    /// Airworthiness alphabet-by-letter), then numeric Parts.
    func allEASAParts() async -> [String] {
        guard let db else { return [] }
        let sql = "SELECT DISTINCT part_code FROM easa_regulations"
        var parts: [String] = []
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let p = Self.column(stmt, 0) { parts.append(p) }
        }
        return parts.sorted(by: Self.partOrder)
    }

    func regulationsByPart(_ part: String) async -> [EASARegulation] {
        guard let db else { return [] }
        let sql = """
            SELECT id, section_id, part_code, subpart, heading, citation, last_amended
            FROM easa_regulations
            WHERE part_code = ?
            ORDER BY subpart, section_id
            """
        return query(db: db, sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, part, -1, SQLITE_TRANSIENT)
        }, map: Self.readRegulationSection)
    }

    /// Pull the bundled SQLite's metadata table as a dictionary. Used by
    /// SettingsView to display the dataset build date + row counts.
    func databaseMeta() async -> [String: String] {
        guard let db else { return [:] }
        var out: [String: String] = [:]
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        let sql = "SELECT key, value FROM meta"
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [:] }
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let k = Self.column(stmt, 0), let v = Self.column(stmt, 1) {
                out[k] = v
            }
        }
        return out
    }

    // MARK: - Helpers

    private func query<T>(db: OpaquePointer, sql: String,
                          bind: (OpaquePointer?) -> Void,
                          map: (OpaquePointer?) -> T?) -> [T] {
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return []
        }
        bind(stmt)
        var out: [T] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let item = map(stmt) { out.append(item) }
        }
        return out
    }

    private static func readRegulationSummary(_ stmt: OpaquePointer?) -> EASARegulation {
        EASARegulation(
            id: column(stmt, 0) ?? "",
            sectionId: column(stmt, 1) ?? "",
            partCode: column(stmt, 2) ?? "",
            subpart: column(stmt, 3),
            heading: column(stmt, 4) ?? "",
            citation: column(stmt, 5) ?? "",
            lastAmended: column(stmt, 6)
        )
    }

    private static func readRegulationSection(_ stmt: OpaquePointer?) -> EASARegulation {
        EASARegulation(
            id: column(stmt, 0) ?? "",
            sectionId: column(stmt, 1) ?? "",
            partCode: column(stmt, 2) ?? "",
            subpart: column(stmt, 3),
            heading: column(stmt, 4) ?? "",
            citation: column(stmt, 5) ?? "",
            lastAmended: column(stmt, 6)
        )
    }

    private static func readCertificationSpec(_ stmt: OpaquePointer?) -> CertificationSpec {
        CertificationSpec(
            code: column(stmt, 0) ?? "",
            name: column(stmt, 1) ?? "",
            description: column(stmt, 2),
            currentAmendment: column(stmt, 3),
            issueDate: column(stmt, 4),
            pdfURL: column(stmt, 5).flatMap(URL.init(string:))
        )
    }

    private static func readPart66Category(_ stmt: OpaquePointer?) -> Part66Category {
        Part66Category(
            code: column(stmt, 0) ?? "",
            name: column(stmt, 1) ?? "",
            privileges: column(stmt, 2),
            basicExperience: column(stmt, 3),
            relatedModules: column(stmt, 4)
        )
    }

    private static func readPart66Module(_ stmt: OpaquePointer?) -> Part66Module {
        Part66Module(
            number: column(stmt, 0) ?? "",
            name: column(stmt, 1) ?? "",
            description: column(stmt, 2),
            requiredFor: column(stmt, 3)
        )
    }

    /// Sort Part-66 modules numerically with letter suffixes after the
    /// base number — 7 → 7A → 7B → 8, not lexicographic which would
    /// sort 10 before 2.
    private static func moduleOrder(_ a: Part66Module, _ b: Part66Module) -> Bool {
        func key(_ m: Part66Module) -> (Int, String) {
            let prefix = m.number.prefix { $0.isNumber }
            let n = Int(prefix) ?? Int.max
            let suffix = m.number.dropFirst(prefix.count)
            return (n, String(suffix))
        }
        return key(a) < key(b)
    }

    private static func readTCDS(_ stmt: OpaquePointer?) -> TCDSummary {
        TCDSummary(
            tcdsNumber: column(stmt, 0) ?? "",
            category: column(stmt, 1) ?? "",
            manufacturer: column(stmt, 2) ?? "",
            models: column(stmt, 3) ?? "",
            issueDate: column(stmt, 4),
            lastRevision: column(stmt, 5),
            specifications: column(stmt, 6) ?? "{}",
            pdfURL: column(stmt, 7).flatMap(URL.init(string:))
        )
    }

    private static func column(_ stmt: OpaquePointer?, _ idx: Int32) -> String? {
        guard let cstr = sqlite3_column_text(stmt, idx) else { return nil }
        return String(cString: cstr)
    }

    /// FTS5 query: tokens AND'd together so multi-word inputs return
    /// conjunctive hits. Same tokenizer as LIKE searches so "amc145"
    /// works in FTS too.
    ///
    /// The **last** token always gets a prefix wildcard so incremental
    /// typing matches partial words — e.g. typing "certificate rel"
    /// matches "certificate release", "certificate relevant", etc.
    /// FTS5 phrase-prefix syntax: `"abc" *` (quoted phrase + asterisk).
    /// Earlier tokens stay as exact phrases for precision.
    private static func makeFTSQuery(from raw: String) -> String {
        let cleaned = raw
            .replacingOccurrences(of: "\"", with: " ")
            .replacingOccurrences(of: "'", with: " ")
        let tokens = cleaned.searchTokens()
        guard !tokens.isEmpty else { return "" }
        let lastIdx = tokens.count - 1
        let parts = tokens.enumerated().map { (i, tok) -> String in
            let quoted = "\"\(tok)\""
            return i == lastIdx ? quoted + " *" : quoted
        }
        return parts.joined(separator: " AND ")
    }

    /// Sort order for the Parts browser: alphabetic Parts (M, ML, T)
    /// first, then numeric ascending (21, 66, 145, 147), with CAMO/CAO
    /// grouped after numerics. Mirrors how EASA's own publications
    /// table-of-contents orders them.
    private static func partOrder(_ a: String, _ b: String) -> Bool {
        let rank = { (p: String) -> (Int, String) in
            let token = p.replacingOccurrences(of: "Part-", with: "")
            if let n = Int(token) {
                return (1, String(format: "%04d", n)) // numerics ranked second
            }
            return (0, token) // alpha-only first
        }
        return rank(a) < rank(b)
    }
}

private let SQLITE_TRANSIENT = unsafeBitCast(
    OpaquePointer(bitPattern: -1), to: sqlite3_destructor_type.self
)
