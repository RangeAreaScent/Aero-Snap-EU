import Testing
import Foundation
@testable import AeroSnapEU

/// Pure-function tests for the Exporter module. No SQLite or
/// SwiftData dependency — fed handcrafted fixture rows so they
/// stay fast and survive any data-pipeline changes.
///
/// Stage 2 Phase A: fixtures + assertions rewritten for EASA
/// regulation shape (EASARegulation now holds section_id / part_code /
/// heading / citation / last_amended).
@Suite("Exporter")
struct ExporterTests {

    // MARK: - CSV quoting (RFC 4180)

    @Test func quoteLeavesPlainStringsUntouched() {
        #expect(Exporter.quote("plain") == "plain")
        #expect(Exporter.quote("145.A.50") == "145.A.50")
    }

    @Test func quoteWrapsFieldsContainingComma() {
        #expect(Exporter.quote("a,b") == "\"a,b\"")
    }

    @Test func quoteWrapsFieldsContainingNewline() {
        let actual = Exporter.quote("a\nb")
        #expect(actual.first == "\"" && actual.last == "\"")
        #expect(actual.contains("a\nb"))
    }

    @Test func quoteWrapsFieldsContainingCarriageReturn() {
        let actual = Exporter.quote("a\rb")
        #expect(actual.first == "\"" && actual.last == "\"")
        #expect(actual.count == 5)  // ", a, \r, b, "
    }

    @Test func quoteDoublesEmbeddedDoubleQuotes() {
        #expect(Exporter.quote("he said \"hi\"") == "\"he said \"\"hi\"\"\"")
    }

    // MARK: - CSV row composition

    @Test func favoritesCSVHasHeaderAndCRLF() {
        let csv = Exporter.csv(favoriteRegulations: [Self.sampleRegulation])
        let lines = csv.components(separatedBy: "\r\n")
        // Header + 1 data row + trailing empty line from final \r\n.
        #expect(lines.count == 3)
        #expect(lines[0] == "Section ID,Part,Subpart,Heading,Citation,Last amended")
        #expect(lines[1].hasPrefix("145.A.50,"))
        #expect(lines[2].isEmpty)
    }

    @Test func favoritesCSVEscapesHeadingsWithCommas() {
        let withComma = EASARegulation(
            id: "part-145-145-a-99",
            sectionId: "145.A.99",
            partCode: "Part-145",
            subpart: "A",
            heading: "Maintenance of components, accessories, and equipment",
            citation: "Part-145 point 145.A.99",
            lastAmended: "2025-09-02"
        )
        let csv = Exporter.csv(favoriteRegulations: [withComma])
        #expect(csv.contains("\"Maintenance of components, accessories, and equipment\""))
    }

    // MARK: - Plain-text pagination feed (PDF source)

    @Test func plainTextFavoritesContainsHeaderAndRows() {
        let text = Exporter.plainText(favoriteRegulations: [Self.sampleRegulation])
        let lines = text.components(separatedBy: "\n")
        #expect(lines[0].contains("Section"))
        #expect(lines[0].contains("Heading"))
        #expect(lines[1].allSatisfy { $0 == "-" })   // separator line
        #expect(lines[2].contains("145.A.50"))
        #expect(lines[2].contains("Part-145"))
    }

    // MARK: - PDF generation

    @Test func pdfRendererReturnsNonEmptyPDFData() {
        let data = Exporter.pdf(
            title: "Test Doc",
            plainText: Exporter.plainText(favoriteRegulations: [Self.sampleRegulation])
        )
        let magic = Array(data.prefix(4))
        #expect(magic == [0x25, 0x50, 0x44, 0x46])  // %PDF
        #expect(data.count > 1000)
    }

    @Test func pdfHandlesLargeInputByPaginating() {
        let many: [EASARegulation] = (0..<300).map { i in
            EASARegulation(
                id: "part-145-145-a-\(i)",
                sectionId: "145.A.\(i)",
                partCode: "Part-145",
                subpart: "A",
                heading: "Fixture regulation \(i)",
                citation: "Part-145 point 145.A.\(i)",
                lastAmended: "2025-09-02"
            )
        }
        let data = Exporter.pdf(
            title: "Large",
            plainText: Exporter.plainText(favoriteRegulations: many)
        )
        #expect(data.count > 3000)
    }

    // MARK: - Fixtures

    private static let sampleRegulation = EASARegulation(
        id: "part-145-145-a-50",
        sectionId: "145.A.50",
        partCode: "Part-145",
        subpart: "A",
        heading: "Certification of maintenance",
        citation: "Part-145 point 145.A.50",
        lastAmended: "2025-09-02"
    )
}
