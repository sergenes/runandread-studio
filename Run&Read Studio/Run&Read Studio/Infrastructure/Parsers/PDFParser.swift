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

        // For v1: Create chapters based on page ranges (simple heuristic)
        let chapters = createChaptersFromPages(fullText: fullText, pageCount: pageCount)

        logger.info("Parsed PDF file: \(pageCount) pages, \(chapters.count) chapter(s) detected")

        return ImportedDocument(
            sourceURL: url,
            format: .pdf,
            title: title,
            author: author,
            chapters: chapters,
            startingPageIndex: nil
        )
    }

    private func createChaptersFromPages(fullText: String, pageCount: Int) -> [ImportedChapter] {
        // Simple strategy: Try to detect chapter headings, otherwise split by page count
        let lines = fullText.components(separatedBy: .newlines)

        // Patterns for chapter headings
        let chapterPatterns = [
            #"^Chapter\s+\d+"#,
            #"^CHAPTER\s+\d+"#,
            #"^Chapter\s+[IVXLCDM]+"#,
            #"^CHAPTER\s+[IVXLCDM]+"#
        ]

        var chapters: [ImportedChapter] = []
        var currentChapterTitle = "Chapter 1"
        var currentChapterText = ""
        var chapterNumber = 1

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Check if line matches chapter pattern
            var isChapterHeading = false
            for pattern in chapterPatterns {
                if let regex = try? NSRegularExpression(pattern: pattern),
                   regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) != nil {
                    isChapterHeading = true
                    break
                }
            }

            if isChapterHeading && !currentChapterText.isEmpty {
                // Save previous chapter
                chapters.append(ImportedChapter(
                    title: currentChapterTitle,
                    text: currentChapterText.trimmingCharacters(in: .whitespacesAndNewlines),
                    order: chapterNumber - 1
                ))

                // Start new chapter
                currentChapterTitle = trimmed
                currentChapterText = ""
                chapterNumber += 1
            } else {
                currentChapterText += line + "\n"
            }
        }

        // Add final chapter
        if !currentChapterText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            chapters.append(ImportedChapter(
                title: currentChapterTitle,
                text: currentChapterText.trimmingCharacters(in: .whitespacesAndNewlines),
                order: chapterNumber - 1
            ))
        }

        // If no chapters detected, treat entire text as single chapter
        if chapters.isEmpty {
            chapters.append(ImportedChapter(
                title: "Full Document",
                text: fullText.trimmingCharacters(in: .whitespacesAndNewlines),
                order: 0
            ))
        }

        return chapters
    }
}
