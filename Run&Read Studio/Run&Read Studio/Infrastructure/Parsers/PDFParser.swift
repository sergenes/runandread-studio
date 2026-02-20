//
//  PDFParser.swift
//  Run&Read Studio
//
//  Parser for PDF files using PDFKit
//

import Foundation
import PDFKit
import OSLog

private let logger = Logger.ingestion

class PDFParser: DocumentParser {
    func canParse(url: URL) -> Bool {
        url.pathExtension.lowercased() == "pdf"
    }

    func parse(url: URL) async throws -> ImportedDocument {
        logger.info("Parsing PDF file: \(url.lastPathComponent)")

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

        guard let pdfDocument = PDFDocument(url: url) else {
            logger.error("Failed to create PDFDocument from URL: \(url.path)")
            throw ParsingError.invalidFile
        }

        let pageCount = pdfDocument.pageCount
        guard pageCount > 0 else {
            throw ParsingError.emptyDocument
        }

        // Extract metadata
        let title = (pdfDocument.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String)
            ?? url.deletingPathExtension().lastPathComponent
        let author = pdfDocument.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String

        // Extract text from all pages
        var fullText = ""
        for pageIndex in 0..<pageCount {
            if let page = pdfDocument.page(at: pageIndex),
               let pageText = page.string {
                fullText += pageText + "\n\n"
            }
        }

        guard !fullText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ParsingError.emptyDocument
        }

        logger.info("Parsed PDF file: \(pageCount) pages, \(fullText.count) characters")

        return ImportedDocument(
            sourceURL: url,
            format: .pdf,
            title: title,
            author: author,
            fullText: fullText,
            startingCharacterIndex: nil
        )
    }
}
