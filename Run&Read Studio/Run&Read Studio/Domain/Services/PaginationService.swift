//
//  PaginationService.swift
//  Run&Read Studio
//
//  Created by Claude on 2/19/26.
//

import Foundation

/// Service for converting book text into pages
protocol PaginationService {
    /// Split text into pages of approximately equal size
    /// - Parameters:
    ///   - text: The full text to paginate
    ///   - bookId: The book ID for the pages
    ///   - charsPerPage: Target characters per page (default 2000)
    /// - Returns: Array of Page objects
    func paginate(text: String, bookId: BookId, charsPerPage: Int) -> [Page]
}

class DefaultPaginationService: PaginationService {
    func paginate(text: String, bookId: BookId, charsPerPage: Int = 2000) -> [Page] {
        var pages: [Page] = []
        var currentPosition = text.startIndex
        var pageNumber = 1

        while currentPosition < text.endIndex {
            // Calculate end position for this page
            let remainingDistance = text.distance(from: currentPosition, to: text.endIndex)
            let targetLength = min(charsPerPage, remainingDistance)

            // Find the target end position
            var endPosition = text.index(currentPosition, offsetBy: targetLength, limitedBy: text.endIndex) ?? text.endIndex

            // If not at the end, try to break at a paragraph or sentence boundary
            if endPosition < text.endIndex {
                // Look back up to 200 chars for a good break point
                let lookbackDistance = min(200, targetLength)
                let lookbackStart = text.index(endPosition, offsetBy: -lookbackDistance, limitedBy: currentPosition) ?? currentPosition

                // Try to find paragraph break first
                if let paragraphBreak = text[lookbackStart..<endPosition].lastIndex(where: { $0 == "\n" }) {
                    endPosition = text.index(after: paragraphBreak)
                }
                // Otherwise try sentence break
                else if let sentenceBreak = text[lookbackStart..<endPosition].lastIndex(where: { $0 == "." || $0 == "!" || $0 == "?" }) {
                    endPosition = text.index(after: sentenceBreak)
                }
            }

            // Extract page text
            let pageText = String(text[currentPosition..<endPosition])

            // Create page
            let page = Page(
                id: PageId(),
                bookId: bookId,
                pageNumber: pageNumber,
                text: pageText,
                normalizedText: nil
            )

            pages.append(page)

            // Move to next page
            currentPosition = endPosition
            pageNumber += 1
        }

        return pages
    }
}
