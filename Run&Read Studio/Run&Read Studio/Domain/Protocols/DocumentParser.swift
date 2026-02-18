//
//  DocumentParser.swift
//  Run&Read Studio
//
//  Protocol for document parsers (TXT, EPUB, PDF)
//

import Foundation

protocol DocumentParser {
    func parse(url: URL) async throws -> ImportedDocument
    func canParse(url: URL) -> Bool
}

enum ParsingError: LocalizedError {
    case unsupportedFormat
    case invalidFile
    case extractionFailed(String)
    case emptyDocument

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat:
            return "Unsupported file format"
        case .invalidFile:
            return "Invalid or corrupted file"
        case .extractionFailed(let message):
            return "Text extraction failed: \(message)"
        case .emptyDocument:
            return "Document contains no text"
        }
    }
}
