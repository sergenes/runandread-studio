//
//  EPUBParser.swift
//  Run&Read Studio
//
//  Parser for EPUB files
//  TODO: Integrate open-source EPUB library (e.g., ZIPFoundation + custom parser)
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

        // TODO: Implement EPUB parsing using open-source library
        // Steps:
        // 1. Unzip EPUB (it's a ZIP container)
        // 2. Parse content.opf for metadata and spine
        // 3. Parse toc.ncx or nav.xhtml for table of contents
        // 4. Extract HTML/XHTML files
        // 5. Convert HTML to plain text (strip tags, preserve structure)
        // 6. Build chapter list from TOC

        logger.warning("EPUB parsing not yet implemented")
        throw ParsingError.unsupportedFormat
    }
}
