import Testing
@testable import AeroSnapEU

/// Stage 2 Phase A smoke tests against the real EASA Continuing
/// Airworthiness corpus (`v1-real-continuing-airworthiness-2025-09`).
/// Run with:
///   xcodebuild test -project AeroSnapEU.xcodeproj -scheme AeroSnapEU \
///     -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest'
@Suite("EASARepository smoke")
struct AeroRepositorySmokeTests {

    @Test func findsPart145CertificationOfMaintenance() async {
        // 145.A.50 is the canonical "Certificate of Release to Service"
        // section every Part-145 organisation references daily.
        let hits = await EASARepository.shared.searchRegulationBySection(prefix: "145.A.50")
        #expect(hits.contains(where: { $0.sectionId == "145.A.50" }))
    }

    @Test func findsPartMContinuingAirworthinessTasks() async {
        // M.A.301 lists the continuing airworthiness tasks. Present in
        // every Part-M corpus.
        let hits = await EASARepository.shared.searchRegulationBySection(prefix: "M.A.301")
        #expect(hits.contains(where: { $0.sectionId == "M.A.301" }))
    }

    @Test func ftsFindsReleaseToService() async {
        let hits = await EASARepository.shared.searchRegulationFTS("certificate release service")
        #expect(hits.contains(where: { $0.sectionId == "145.A.50" }))
    }

    @Test func tcdsSeedHasA320() async {
        let all = await EASARepository.shared.allTCDS(category: "Aircraft")
        #expect(all.contains(where: { $0.tcdsNumber == "EASA.A.064" }))
    }

    @Test func detailLoadsBodyForKnownRegulation() async {
        let detail = await EASARepository.shared.regulation(byID: "part-145-145-a-50")
        #expect(detail != nil)
        #expect((detail?.body.count ?? 0) > 1000)
    }

    @Test func partsBrowserListsAllNineParts() async {
        let parts = await EASARepository.shared.allEASAParts()
        let expected: Set<String> = [
            "Part-M", "Part-ML", "Part-T",
            "Part-145", "Part-147", "Part-66",
            "Part-CAMO", "Part-CAO",
            "Part-21",
        ]
        let actual = Set(parts)
        #expect(expected.isSubset(of: actual))
    }

    @Test func findsPart21ClassificationOfChanges() async {
        // 21.A.91 — Classification of changes to a type certificate.
        // Canonical Part-21 Subpart A reference once the Initial
        // Airworthiness publication is bundled.
        let hits = await EASARepository.shared.searchRegulationBySection(prefix: "21.A.91")
        #expect(hits.contains(where: { $0.sectionId.hasPrefix("21.A.91") }))
    }

    @Test func metaTableCarriesDatasetVersion() async {
        let meta = await EASARepository.shared.databaseMeta()
        let version = meta["dataset_version"] ?? ""
        #expect(version.contains("continuing") || version.contains("initial"))
        #expect(meta["count_easa_regulations"] != nil)
    }

    // MARK: - Stage 2.5 seeds (Part-66 + topics)

    @Test func part66CategoriesCoverEveryFamilyLetter() async {
        let cats = await EASARepository.shared.allPart66Categories()
        let codes = Set(cats.map(\.code))
        // The 13 codes the seed ships with — every Part-66 family
        // (A / B1.x / B2 / B2L / B3 / C / L).
        let expected: Set<String> = [
            "A1", "A2", "A3", "A4",
            "B1.1", "B1.2", "B1.3", "B1.4",
            "B2", "B2L", "B3", "C", "L",
        ]
        #expect(expected.isSubset(of: codes))
    }

    @Test func part66ModulesIncludeCanonicalSeventeen() async {
        let mods = await EASARepository.shared.allPart66Modules()
        let numbers = Set(mods.map(\.number))
        // The Annex III base modules 1-17 plus the 7A/7B and 11A/11B/11C
        // and 17A/17B splits that Part-66 actually defines.
        let expected: Set<String> = [
            "1", "2", "3", "4", "5", "6", "7A", "7B",
            "8", "9A", "10", "11A", "11B", "11C",
            "12", "13", "14", "15", "16", "17A", "17B",
        ]
        #expect(expected.isSubset(of: numbers))
    }

    @Test func part66B11RequiresTurbineModules() async {
        let cat = await EASARepository.shared.part66Category(code: "B1.1")
        #expect(cat != nil)
        #expect(cat?.relatedModules?.contains("15") == true)
        #expect(cat?.relatedModules?.contains("17A") == true)
    }

    @Test func topicsSearchFindsReleaseToService() async {
        let hits = await EASARepository.shared.searchTopics("release to service")
        #expect(hits.contains(where: { $0.slug == "release-to-service" }))
    }

    // MARK: - Stage 3 (CS-XX)

    @Test func certificationSpecsCoverTransportAndEngines() async {
        let specs = await EASARepository.shared.allCertificationSpecs()
        let codes = Set(specs.map(\.code))
        let mustHave: Set<String> = ["CS-25", "CS-23", "CS-27", "CS-29", "CS-E", "CS-P"]
        #expect(mustHave.isSubset(of: codes))
    }

    @Test func cs25CarriesAmendmentAndEASAUrl() async {
        let cs25 = await EASARepository.shared.certificationSpec(code: "CS-25")
        #expect(cs25 != nil)
        #expect(cs25?.currentAmendment != nil)
        #expect(cs25?.pdfURL?.host?.contains("easa.europa.eu") == true)
    }
}
