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
            return "This file format is not supported. Please import a TXT, EPUB, or PDF file."
        case .invalidFile:
            return "Unable to read this file. It may be corrupted or password-protected."
        case .extractionFailed(let message):
            return "Failed to extract text from the document: \(message)"
        case .emptyDocument:
            return "This document appears to be empty. Please check the file and try again."
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .unsupportedFormat:
            return "Run&Read Studio supports TXT, EPUB, and PDF files. Try converting your file to one of these formats."
        case .invalidFile:
            return "If the file is password-protected, remove the password and try again."
        case .extractionFailed:
            return "Try opening the file in another application to verify it's readable, or try a different version of the file."
        case .emptyDocument:
            return "Make sure the document contains readable text content."
        }
    }
}
