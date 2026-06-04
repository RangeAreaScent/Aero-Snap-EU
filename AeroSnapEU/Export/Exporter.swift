import Foundation
import UIKit

/// CSV + PDF exporters for the two user-curated lists we want to ship to
/// spreadsheets or audit binders: starred favorites and per-folder
/// regulation collections.
///
/// Output is RFC 4180 — UTF-8, CRLF line endings, fields with commas /
/// quotes / newlines double-quoted.
///
/// Stage 2 Phase A: columns rewritten for EASA regulation shape. The
/// US sibling's "ATA / Emergency / Complied / Effective" columns become
/// "Part / Section / Heading / Citation / Last amended".
enum Exporter {
    static func quote(_ raw: String) -> String {
        if raw.contains(",") || raw.contains("\"") || raw.contains("\n") || raw.contains("\r") {
            return "\"" + raw.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return raw
    }

    // MARK: - Favorites

    static func csv(favoriteRegulations regs: [EASARegulation]) -> String {
        let header = [
            "Section ID", "Part", "Subpart",
            "Heading", "Citation", "Last amended",
        ]
        var rows: [[String]] = [header]
        for s in regs {
            rows.append([
                s.sectionId,
                s.partCode,
                s.subpart ?? "",
                s.heading,
                s.citation,
                s.lastAmended ?? "",
            ])
        }
        return rows
            .map { $0.map(quote).joined(separator: ",") }
            .joined(separator: "\r\n") + "\r\n"
    }

    // MARK: - Folder collection (manual list with per-item compliance)

    static func csv(folder collection: RegulationCollection,
                    items: [(item: RegulationCollectionItem, summary: EASARegulation?)]) -> String {
        let header = [
            "Section ID", "Part", "Heading", "Citation",
            "Last amended", "Complied", "Complied Date", "Notes",
        ]
        var rows: [[String]] = [header]
        let isoOut = ISO8601DateFormatter()
        isoOut.formatOptions = [.withFullDate]
        for (item, summary) in items {
            rows.append([
                summary?.sectionId ?? item.regulationID,
                summary?.partCode ?? "",
                summary?.heading ?? "",
                summary?.citation ?? "",
                summary?.lastAmended ?? "",
                item.complied ? "Yes" : "No",
                item.compliedAt.map(isoOut.string(from:)) ?? "",
                item.notes ?? "",
            ])
        }
        return rows
            .map { $0.map(quote).joined(separator: ",") }
            .joined(separator: "\r\n") + "\r\n"
    }

    // MARK: - Temp file helpers

    static func tempFile(named name: String, content: String) -> URL {
        let safe = name.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(safe)
        try? content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func tempFile(named name: String, data: Data) -> URL {
        let safe = name.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(safe)
        try? data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - PDF rendering

    static func pdf(title: String, plainText: String) -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)   // US Letter @ 72 DPI
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        let titleFont = UIFont.preferredFont(forTextStyle: .title2)
        let bodyFont = UIFont.monospacedSystemFont(ofSize: 9.5, weight: .regular)

        let bodyAttrs: [NSAttributedString.Key: Any] = [
            .font: bodyFont,
            .foregroundColor: UIColor.black,
        ]
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: titleFont,
            .foregroundColor: UIColor.black,
        ]

        let attributed = NSMutableAttributedString(
            string: title + "\n\n",
            attributes: titleAttrs
        )
        attributed.append(NSAttributedString(string: plainText, attributes: bodyAttrs))

        return renderer.pdfData { ctx in
            let framesetter = CTFramesetterCreateWithAttributedString(attributed)
            var currentRange = CFRange(location: 0, length: 0)
            let inset: CGFloat = 36   // 0.5"
            let contentRect = pageRect.insetBy(dx: inset, dy: inset)

            repeat {
                ctx.beginPage()
                let cgPath = CGPath(rect: contentRect, transform: nil)
                let frame = CTFramesetterCreateFrame(framesetter, currentRange, cgPath, nil)

                let cgCtx = ctx.cgContext
                cgCtx.textMatrix = .identity
                cgCtx.translateBy(x: 0, y: pageRect.height)
                cgCtx.scaleBy(x: 1, y: -1)
                CTFrameDraw(frame, cgCtx)
                cgCtx.scaleBy(x: 1, y: -1)
                cgCtx.translateBy(x: 0, y: -pageRect.height)

                let visible = CTFrameGetVisibleStringRange(frame)
                currentRange = CFRange(
                    location: visible.location + visible.length,
                    length: 0
                )
            } while currentRange.location < attributed.length
        }
    }

    private static func pad(_ s: String, _ width: Int) -> String {
        if s.count >= width { return String(s.prefix(width)) }
        return s + String(repeating: " ", count: width - s.count)
    }

    static func plainText(favoriteRegulations regs: [EASARegulation]) -> String {
        var lines: [String] = []
        lines.append(pad("Section", 14) + pad("Part", 10)
                     + pad("Amended", 12) + "Heading")
        lines.append(String(repeating: "-", count: 96))
        for s in regs {
            lines.append(
                pad(s.sectionId, 14)
                + pad(s.partCode, 10)
                + pad(s.lastAmended ?? "—", 12)
                + s.heading
            )
        }
        return lines.joined(separator: "\n")
    }

    static func plainText(folder collection: RegulationCollection,
                          items: [(item: RegulationCollectionItem, summary: EASARegulation?)]) -> String {
        let isoOut = ISO8601DateFormatter()
        isoOut.formatOptions = [.withFullDate]
        var lines: [String] = []
        if let notes = collection.notes, !notes.isEmpty {
            lines.append("NOTES")
            lines.append(notes)
            lines.append("")
        }
        lines.append(pad("Section", 14) + pad("Complied", 10)
                     + pad("Date", 12) + "Heading")
        lines.append(String(repeating: "-", count: 96))
        for (item, summary) in items {
            let date = item.compliedAt.map(isoOut.string(from:)) ?? "—"
            lines.append(
                pad(summary?.sectionId ?? item.regulationID, 14)
                + pad(item.complied ? "Yes" : "—", 10)
                + pad(date, 12)
                + (summary?.heading ?? "")
            )
            if let note = item.notes, !note.isEmpty {
                lines.append("    note: \(note)")
            }
        }
        return lines.joined(separator: "\n")
    }
}
