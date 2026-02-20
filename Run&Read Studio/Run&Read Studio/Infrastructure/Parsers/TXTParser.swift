//
//  TXTParser.swift
//  Run&Read Studio
//
//  Parser for plain text files
//

import Foundation
import OSLog

private let logger = Logger.ingestion

class TXTParser: DocumentParser {
    func canParse(url: URL) -> Bool {
        url.pathExtension.lowercased() == "txt"
    }

    func parse(url: URL) async throws -> ImportedDocument {
        logger.info("Parsing TXT file: \(url.lastPathComponent)")

        guard canParse(url: url) else {
            throw ParsingError.unsupportedFormat
        }

        // Start accessing security-scoped resource (required for sandboxed apps)
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            logger.error("Failed to read file at: \(url.path)")
            throw ParsingError.invalidFile
        }

        guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ParsingError.emptyDocument
        }

        // Extract title from filename
        let title = url.deletingPathExtension().lastPathComponent

        logger.info("Parsed TXT file: \(content.count) characters")

        return ImportedDocument(
            sourceURL: url,
            format: .txt,
            title: title,
            author: nil,
            fullText: content,
            startingCharacterIndex: nil
        )
    }
}
