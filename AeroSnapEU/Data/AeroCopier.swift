import Foundation
import UIKit

/// Renders any Aero entity into the user's chosen copy format and puts the
/// resulting string on the pasteboard. Centralized so the row swipe action,
/// the row context menu, and the detail-screen menu all stay byte-identical.
///
/// Stage 2 Phase A: rewritten for EASA citations. The bluebook flag
/// switches between EASA's own form ("Part-145 point 145.A.50") and a
/// shorter spoken form ("145.A.50"). The legal-citation US sibling form
/// ("14 C.F.R. § 43.13") doesn't apply here.
@MainActor
enum AeroCopier {

    // MARK: - EASA Regulations (was EASARegulation in US sibling)

    @discardableResult
    static func copy(_ summary: EASARegulation, format: CopyFormat) -> String {
        let text: String
        switch format {
        case .short:
            text = summary.citation                       // "Part-145 point 145.A.50"
        case .withTitle, .fullDetail:
            text = "\(summary.citation) — \(summary.heading)"
        }
        return Pasteboard.copy(text)
    }

    @discardableResult
    static func copyFullDetail(_ detail: EASARegulationDetail) -> String {
        var lines: [String] = []
        lines.append("\(detail.summary.citation) — \(detail.summary.heading)")
        lines.append("Source: \(detail.regulationRoot)")
        if let date = detail.summary.lastAmended {
            lines.append("Last amended: \(date)")
        }
        if !detail.body.isEmpty {
            lines.append("")
            lines.append(detail.body)
        }
        if let amc = detail.amcText, !amc.isEmpty {
            lines.append("")
            lines.append("--- AMC ---")
            lines.append(amc)
        }
        if let gm = detail.gmText, !gm.isEmpty {
            lines.append("")
            lines.append("--- GM ---")
            lines.append(gm)
        }
        return Pasteboard.copy(lines.joined(separator: "\n"))
    }

    // MARK: - Parts browser node (EASARegulation placeholder)

    @discardableResult
    static func copy(_ section: EASARegulation, format: CopyFormat,
                     bluebook: Bool = false) -> String {
        let citation = bluebook ? bluebookCitation(section) : section.citation
        let text: String
        switch format {
        case .short:
            text = citation
        case .withTitle, .fullDetail:
            text = "\(citation) — \(section.heading)"
        }
        return Pasteboard.copy(text)
    }

    @discardableResult
    static func copyFullDetail(_ section: EASARegulation, bluebook: Bool) -> String {
        let citation = bluebook ? bluebookCitation(section) : section.citation
        let lines = ["\(citation) — \(section.heading)"]
        return Pasteboard.copy(lines.joined(separator: "\n"))
    }

    /// "Bluebook" toggle in EU context = short form ("145.A.50") instead
    /// of the EASA-canonical "Part-145 point 145.A.50". The Settings
    /// toggle keeps the name from the US sibling; Phase B may rename to
    /// `shortCitation`.
    static func bluebookCitation(_ s: EASARegulation) -> String {
        s.sectionId
    }

    // MARK: - Type Certificate Data Sheets

    @discardableResult
    static func copy(_ tcds: TCDSummary, format: CopyFormat) -> String {
        let text: String
        switch format {
        case .short:
            text = "TCDS \(tcds.tcdsNumber)"
        case .withTitle, .fullDetail:
            text = "TCDS \(tcds.tcdsNumber) — \(tcds.manufacturer)"
        }
        return Pasteboard.copy(text)
    }

    @discardableResult
    static func copyFullDetail(_ tcds: TCDSummary) -> String {
        var lines: [String] = []
        lines.append("TCDS \(tcds.tcdsNumber) (\(tcds.category))")
        lines.append("Manufacturer: \(tcds.manufacturer)")
        lines.append("Models: \(tcds.models)")
        if let d = tcds.issueDate {
            lines.append("Issued: \(d)")
        }
        return Pasteboard.copy(lines.joined(separator: "\n"))
    }
}
