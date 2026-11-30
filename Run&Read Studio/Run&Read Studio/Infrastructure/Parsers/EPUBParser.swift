//
//  EPUBParser.swift
//  Run&Read Studio
//
//  Parser for EPUB files using EPUBKit
//

import Foundation
import OSLog
import EPUBKit
import SwiftSoup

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

        // Parse EPUB using EPUBKit
        guard let document = EPUBDocument(url: url) else {
            logger.error("Failed to parse EPUB with EPUBKit")
            throw ParsingError.invalidFile
        }

        // Extract metadata
        let title = document.metadata.title ?? url.deletingPathExtension().lastPathComponent
        let author = document.metadata.creator?.name

        // Extract content using spine-based approach (matches iOS implementation)
        // Each paragraph becomes a page - return array with special marker
        let paragraphs = extractContent(document: document)

        guard !paragraphs.isEmpty else {
            logger.error("No content extracted from EPUB")
            throw ParsingError.emptyDocument
        }

        // Join with special delimiter that PaginationService will recognize
        // Use a unique marker to indicate pre-paginated content
        let fullText = "###PREPAGINATED###\n" + paragraphs.joined(separator: "\n###PAGE###\n")

        logger.info("Parsed EPUB: \(paragraphs.count) pages extracted")

        return ImportedDocument(
            sourceURL: url,
            format: .epub,
            title: title,
            author: author,
            fullText: fullText
        )
    }

    // MARK: - Front/Back Matter

    private static let frontOrBackMatterNames: Set<String> = [
        "cover", "coverpage", "coverimage",
        "title", "titlepage", "halftitle", "halftitlepage",
        "colophon", "imprint",
        "copyright", "copyrightpage",
        "endnote", "endnotes"
    ]

    /// Matches on the whole file name with digits and separators removed.
    /// A substring match would drop chapters named "Section0001" or "subtitle".
    static func isFrontOrBackMatter(fileName: String) -> Bool {
        let letters = String(fileName.lowercased().filter { $0.isLetter })
        return frontOrBackMatterNames.contains(letters)
    }

    // MARK: - Content Extraction (iOS Approach)

    /// Extract content from EPUB document using spine order and SwiftSoup
    /// This matches the iOS implementation - each paragraph becomes a page
    private func extractContent(document: EPUBDocument) -> [String] {
        guard let bundle = Bundle(path: document.contentDirectory.path()) else {
            logger.error("EPUB bundle unresolved")
            return []
        }

        // Get content files in spine order (correct reading order)
        let contentFiles = document.spine.items.compactMap { item in
            if let manifestItem = document.manifest.items.first(where: { (_, value) in item.idref == value.id }) {
                return bundle.bundleURL.appendingPathComponent(manifestItem.value.path)
            } else {
                return nil
            }
        }

        return contentFiles
            .filter { url in
                !Self.isFrontOrBackMatter(fileName: url.deletingPathExtension().lastPathComponent)
            }
            .flatMap { url in
                do {
                    let htmlContent = try String(contentsOf: url, encoding: .utf8)
                    let doc = try SwiftSoup.parse(htmlContent)

                    // Extract text from paragraphs and headings
                    return try doc.select("p,h1,h2,h3,h4,h5,h6,pre")
                        .compactMap { element in
                            try element.text().trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                        .filter { !$0.isEmpty }
                } catch {
                    logger.error("Failed to parse HTML file: \(url.lastPathComponent) - \(error.localizedDescription)")
                    return []
                }
            }
    }
}
