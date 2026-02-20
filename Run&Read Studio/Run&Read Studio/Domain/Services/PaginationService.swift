//
//  PaginationService.swift
//  Run&Read Studio
//
//  Created by Claude on 2/19/26.
//

import Foundation
import OSLog

private let logger = Logger.ingestion

/// Service for converting book text into pages
protocol PaginationService {
    /// Split text into pages based on natural paragraph boundaries
    /// - Parameters:
    ///   - text: The full text to paginate
    ///   - bookId: The book ID for the pages
    ///   - charsPerPage: Target characters per page (default 2000, used as guideline)
    /// - Returns: Array of Page objects
    func paginate(text: String, bookId: BookId, charsPerPage: Int) -> [Page]
}

class DefaultPaginationService: PaginationService {
    func paginate(text: String, bookId: BookId, charsPerPage: Int = 2000) -> [Page] {
        // Check if content is pre-paginated (from EPUBKit parser)
        if text.hasPrefix("###PREPAGINATED###\n") {
            return createPrepaginatedPages(text: text, bookId: bookId)
        }

        // Split text into paragraphs (by double newlines or single newlines)
        let paragraphs = extractParagraphs(from: text)

        // Filter out empty paragraphs and trim whitespace
        let cleanParagraphs = paragraphs
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        logger.info("[PaginationService] Total paragraphs extracted: \(cleanParagraphs.count)")

        // Group paragraphs into pages based on target size
        var pages: [Page] = []
        var currentPageParagraphs: [String] = []
        var currentPageLength = 0
        var pageNumber = 1

        for paragraph in cleanParagraphs {
            let paragraphLength = paragraph.count

            // If this paragraph alone exceeds target, make it its own page
            if paragraphLength > charsPerPage && currentPageParagraphs.isEmpty {
                let page = Page(
                    id: PageId(),
                    bookId: bookId,
                    pageNumber: pageNumber,
                    text: paragraph,
                    normalizedText: nil
                )
                pages.append(page)
                pageNumber += 1
                continue
            }

            // If adding this paragraph would exceed target, create a page with current paragraphs
            if currentPageLength + paragraphLength > charsPerPage && !currentPageParagraphs.isEmpty {
                let pageText = currentPageParagraphs.joined(separator: "\n\n")
                let page = Page(
                    id: PageId(),
                    bookId: bookId,
                    pageNumber: pageNumber,
                    text: pageText,
                    normalizedText: nil
                )
                pages.append(page)
                pageNumber += 1

                // Start new page with current paragraph
                currentPageParagraphs = [paragraph]
                currentPageLength = paragraphLength
            } else {
                // Add paragraph to current page
                currentPageParagraphs.append(paragraph)
                currentPageLength += paragraphLength + 2 // +2 for \n\n separator
            }
        }

        // Add remaining paragraphs as final page
        if !currentPageParagraphs.isEmpty {
            let pageText = currentPageParagraphs.joined(separator: "\n\n")
            let page = Page(
                id: PageId(),
                bookId: bookId,
                pageNumber: pageNumber,
                text: pageText,
                normalizedText: nil
            )
            pages.append(page)
        }

        logger.info("[PaginationService] Created \(pages.count) pages from \(cleanParagraphs.count) paragraphs")

        return pages
    }

    /// Create pages from pre-paginated content (EPUB with EPUBKit)
    /// Each paragraph is already a page - no grouping needed
    private func createPrepaginatedPages(text: String, bookId: BookId) -> [Page] {
        // Remove the marker prefix
        let cleanText = text.replacingOccurrences(of: "###PREPAGINATED###\n", with: "")

        // Split by page delimiter
        let pageTexts = cleanText.components(separatedBy: "\n###PAGE###\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        logger.info("[PaginationService] Using pre-paginated content: \(pageTexts.count) pages")

        // Create pages directly - each element is one page
        let pages = pageTexts.enumerated().map { index, pageText in
            Page(
                id: PageId(),
                bookId: bookId,
                pageNumber: index + 1,
                text: pageText,
                normalizedText: nil
            )
        }

        return pages
    }

    /// Extract paragraphs from text
    /// Handles both double-newline separated paragraphs and single-newline
    private func extractParagraphs(from text: String) -> [String] {
        // First try splitting by double newlines (common in well-formatted books)
        let doubleSplit = text.components(separatedBy: "\n\n")

        // If we get reasonable paragraph counts, use double-newline split
        if doubleSplit.count > 10 {
            return doubleSplit
        }

        // Otherwise try single newline split (for books with single-line breaks)
        let singleSplit = text.components(separatedBy: "\n")

        // If single split gives too many tiny pieces, group them
        if singleSplit.count > 100 {
            // Group consecutive lines into paragraphs (max 5 lines per paragraph)
            var paragraphs: [String] = []
            var currentParagraph: [String] = []

            for line in singleSplit {
                let trimmed = line.trimmingCharacters(in: .whitespaces)

                // Empty line marks paragraph boundary
                if trimmed.isEmpty {
                    if !currentParagraph.isEmpty {
                        paragraphs.append(currentParagraph.joined(separator: " "))
                        currentParagraph = []
                    }
                } else {
                    currentParagraph.append(trimmed)

                    // Force paragraph break after 5 lines
                    if currentParagraph.count >= 5 {
                        paragraphs.append(currentParagraph.joined(separator: " "))
                        currentParagraph = []
                    }
                }
            }

            // Add remaining lines
            if !currentParagraph.isEmpty {
                paragraphs.append(currentParagraph.joined(separator: " "))
            }

            return paragraphs
        }

        // Default: use single newline split
        return singleSplit
    }
}
