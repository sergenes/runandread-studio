//
//  EPUBParser.swift
//  Run&Read Studio
//
//  Parser for EPUB files using native Foundation APIs
//

import Foundation
import OSLog

private let logger = Logger.ingestion

class EPUBParser: DocumentParser {
    func canParse(url: URL) -> Bool {
        url.pathExtension.lowercased() == "epub"
    }

    func parse(url: URL) async throws -> ImportedDocument {
        logger.info("Parsing EPUB file: \(url.lastPathComponent)")

        guard canParse(url: url) else {
            throw ParsingError.unsupportedFormat
        }

        // Start accessing security-scoped resource
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        // Create temporary directory for extraction
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        defer {
            try? FileManager.default.removeItem(at: tempDir)
        }

        // Unzip EPUB (EPUB is a ZIP file)
        try unzip(epubURL: url, to: tempDir)

        // Parse container.xml to find content.opf location
        let containerPath = tempDir.appendingPathComponent("META-INF/container.xml")
        guard let containerData = try? Data(contentsOf: containerPath),
              let containerXML = try? XMLDocument(data: containerData),
              let rootfilePath = try? containerXML.nodes(forXPath: "//rootfile/@full-path").first?.stringValue else {
            logger.error("Failed to parse container.xml")
            throw ParsingError.extractionFailed("Invalid EPUB structure")
        }

        // Parse content.opf for metadata and spine
        let opfPath = tempDir.appendingPathComponent(rootfilePath)
        let opfDir = opfPath.deletingLastPathComponent()

        guard let opfData = try? Data(contentsOf: opfPath),
              let opfXML = try? XMLDocument(data: opfData) else {
            logger.error("Failed to parse content.opf")
            throw ParsingError.extractionFailed("Failed to parse EPUB metadata")
        }

        // Extract metadata
        let title = try? opfXML.nodes(forXPath: "//dc:title").first?.stringValue ?? url.deletingPathExtension().lastPathComponent
        let author = try? opfXML.nodes(forXPath: "//dc:creator").first?.stringValue

        // Get spine items (reading order)
        guard let spineItems = try? opfXML.nodes(forXPath: "//spine/itemref/@idref") else {
            throw ParsingError.extractionFailed("Failed to parse EPUB spine")
        }

        // Build chapters from spine
        var chapters: [ImportedChapter] = []
        for (index, spineItem) in spineItems.enumerated() {
            guard let idref = spineItem.stringValue,
                  let manifestItem = try? opfXML.nodes(forXPath: "//manifest/item[@id='\(idref)']/@href").first?.stringValue else {
                continue
            }

            let contentPath = opfDir.appendingPathComponent(manifestItem)
            guard let htmlData = try? Data(contentsOf: contentPath),
                  let htmlString = String(data: htmlData, encoding: .utf8) else {
                continue
            }

            let plainText = stripHTML(htmlString)
            guard !plainText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                continue
            }

            // Try to extract chapter title from HTML
            let chapterTitle = extractChapterTitle(from: htmlString) ?? "Chapter \(index + 1)"

            chapters.append(ImportedChapter(
                title: chapterTitle,
                text: plainText,
                order: index
            ))
        }

        guard !chapters.isEmpty else {
            throw ParsingError.emptyDocument
        }

        logger.info("Parsed EPUB file: \(chapters.count) chapter(s) extracted")

        return ImportedDocument(
            sourceURL: url,
            format: .epub,
            title: title ?? url.deletingPathExtension().lastPathComponent,
            author: author,
            chapters: chapters,
            startingPageIndex: nil
        )
    }

    // MARK: - Helper Methods

    private func unzip(epubURL: URL, to destination: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-q", epubURL.path, "-d", destination.path]

        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw ParsingError.extractionFailed("Failed to unzip EPUB")
        }
    }

    private func stripHTML(_ html: String) -> String {
        var result = html

        // Remove script and style tags with their content
        result = result.replacingOccurrences(of: "<script[^>]*>[\\s\\S]*?</script>", with: "", options: .regularExpression)
        result = result.replacingOccurrences(of: "<style[^>]*>[\\s\\S]*?</style>", with: "", options: .regularExpression)

        // Remove all HTML tags
        result = result.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)

        // Decode HTML entities
        result = result.replacingOccurrences(of: "&nbsp;", with: " ")
        result = result.replacingOccurrences(of: "&amp;", with: "&")
        result = result.replacingOccurrences(of: "&lt;", with: "<")
        result = result.replacingOccurrences(of: "&gt;", with: ">")
        result = result.replacingOccurrences(of: "&quot;", with: "\"")
        result = result.replacingOccurrences(of: "&#39;", with: "'")

        // Normalize whitespace
        result = result.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        result = result.replacingOccurrences(of: "\\n\\s*\\n", with: "\n\n", options: .regularExpression)

        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func extractChapterTitle(from html: String) -> String? {
        // Try to find title in h1, h2, or title tags
        let patterns = [
            "<h1[^>]*>([^<]+)</h1>",
            "<h2[^>]*>([^<]+)</h2>",
            "<title[^>]*>([^<]+)</title>"
        ]

        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
               let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
               match.numberOfRanges > 1,
               let range = Range(match.range(at: 1), in: html) {
                let title = String(html[range]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty {
                    return title
                }
            }
        }

        return nil
    }
}
