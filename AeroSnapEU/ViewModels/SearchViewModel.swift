import Foundation
import Observation

/// EU search modes (SPEC §4). Aero Snap (US/FAA) had AD#/Make-Model/ATA/
/// 14 CFR/TCDS/AC — none of those map to EASA. Phase A replaces with:
///   - all          — wide net across regulations + TCDS + topics
///   - regulationID — direct lookup ("145.A.50", "M.A.301", "66.A.20")
///   - topic        — workflow shortcut ("Release to Service")
///   - tcds         — type-certificate catalog
///   - fts          — full-text across regulation body + AMC + GM
///
/// Part browse is a separate tab (PartsView), not a search mode.
enum SearchMode: String, CaseIterable, Identifiable {
    case all            = "All"
    case regulationID   = "Reg ID"
    case topic          = "Topic"
    case tcds           = "TCDS"
    case fts            = "Full-text"

    var id: String { rawValue }

    var placeholder: String {
        switch self {
        case .all:           return "Search EASA rules, TCDS, topics — anything"
        case .regulationID:  return "e.g. 145.A.50, M.A.301, 66.A.20"
        case .topic:         return "e.g. release to service, type rating"
        case .tcds:          return "TCDS #, manufacturer, model"
        case .fts:           return "Search rule body, AMC, and GM text"
        }
    }

    var emptyStateHint: String {
        switch self {
        case .all:           return "Type a section ID, topic, manufacturer, or any keyword."
        case .regulationID:  return "Type an EASA section — 145.A.50, M.A.301, 66.A.20, CAMO.A.110."
        case .topic:         return "Type a workflow topic — Release to Service, Type Rating, Component Maintenance."
        case .tcds:          return "Browse the type-certificate catalog below, or type to filter."
        case .fts:           return "Type any phrase — the search runs against rule bodies, AMC, and GM inline."
        }
    }
}

/// Heterogeneous search result so the list can render any entity type.
enum SearchHit: Identifiable, Hashable, Sendable {
    case regulation(EASARegulation)
    case tcds(TCDSummary)
    case topic(AviationTopic)

    var id: String {
        switch self {
        case .regulation(let s): return "reg:" + s.id
        case .tcds(let t):       return "tcds:" + t.tcdsNumber
        case .topic(let t):      return "topic:" + t.slug
        }
    }
}

/// TCDS sub-filter shown only when SearchMode == .tcds.
enum TCDSCategory: String, CaseIterable, Identifiable {
    case all       = "All"
    case aircraft  = "Aircraft"
    case engine    = "Engine"
    case propeller = "Propeller"
    var id: String { rawValue }

    /// Database column value; nil means "no filter".
    var dbValue: String? {
        self == .all ? nil : rawValue
    }
}

@Observable
@MainActor
final class SearchViewModel {
    var query: String = ""
    var mode: SearchMode = .all
    var hits: [SearchHit] = []
    var isLoading: Bool = false

    /// TCDS-mode browse state — populated when mode is .tcds and query is
    /// empty so the user sees the full catalog instead of a blank screen.
    var tcdsBrowse: [TCDSummary] = []

    /// TCDS sub-filter.
    var tcdsCategory: TCDSCategory = .all

    private var pendingTask: Task<Void, Never>?

    func onModeChange() {
        if mode == .tcds {
            Task { await loadTCDSBrowse() }
        }
        runSearch()
    }

    /// Apply the current TCDS category filter to a TCDS list.
    func applyTCDSCategory(_ list: [TCDSummary]) -> [TCDSummary] {
        guard let want = tcdsCategory.dbValue else { return list }
        return list.filter { $0.category == want }
    }

    func runSearch() {
        pendingTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            hits = []
            return
        }
        isLoading = true
        let mode = self.mode
        let q = trimmed
        pendingTask = Task { [weak self] in
            let results = await Self.fetch(mode: mode, query: q)
            if Task.isCancelled { return }
            self?.hits = results
            self?.isLoading = false
        }
    }

    func loadTCDSBrowse() async {
        if tcdsBrowse.isEmpty {
            tcdsBrowse = await EASARepository.shared.allTCDS()
        }
    }

    /// Apply a history-chip selection — re-run search with the chosen query.
    func adoptHistory(_ q: String) {
        query = q
        runSearch()
    }

    /// Record the current query in history. Called when the user actually
    /// taps a result so the history isn't polluted by partial keystrokes.
    func commitToHistory() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        SearchHistoryManager.shared.record(q)
    }

    private static func fetch(mode: SearchMode, query: String) async -> [SearchHit] {
        let repo = EASARepository.shared
        switch mode {
        case .all:
            // Wide net — every scope concurrently, then merged. Dedup
            // regulation hits across `byID` + `FTS` scopes.
            async let regsByID  = repo.searchRegulationBySection(prefix: query, limit: 50)
            async let regsFTS   = repo.searchRegulationFTS(query, limit: 50)
            async let tcdsHits  = repo.searchTCDS(query, limit: 20)
            async let topicHits = repo.searchTopics(query, limit: 10)

            var seenReg = Set<String>()
            var regs: [EASARegulation] = []
            for source in [await regsByID, await regsFTS] {
                for s in source where seenReg.insert(s.id).inserted {
                    regs.append(s)
                }
            }
            return regs.map(SearchHit.regulation)
                 + (await tcdsHits).map(SearchHit.tcds)
                 + (await topicHits).map(SearchHit.topic)

        case .regulationID:
            return await repo.searchRegulationBySection(prefix: query).map(SearchHit.regulation)
        case .topic:
            return await repo.searchTopics(query).map(SearchHit.topic)
        case .tcds:
            return await repo.searchTCDS(query).map(SearchHit.tcds)
        case .fts:
            return await repo.searchRegulationFTS(query).map(SearchHit.regulation)
        }
    }
}
