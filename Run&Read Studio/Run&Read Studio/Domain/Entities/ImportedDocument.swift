//
//  ImportedDocument.swift
//  Run&Read Studio
//
//  Represents a document during the import process
//

import Foundation

struct ImportedDocument: Identifiable {
    let id = UUID()
    let sourceURL: URL
    let format: DocumentFormat
    var title: String
    var author: String?
    var fullText: String // The complete text to be paginated
    var startingCharacterIndex: Int? // Character index to start from

    enum DocumentFormat {
        case txt
        case epub
        case pdf
    }
}

extension ImportedDocument {
    /// Converts the imported document to a Book entity with pagination
    func toBook() -> Book {
        let bookId = BookId()

        // Get the text starting from the specified index
        let startIndex = startingCharacterIndex ?? 0
        let textToProcess = String(fullText.dropFirst(startIndex))

        // Use pagination service to split into pages
        let paginationService = DefaultPaginationService()
        let pages = paginationService.paginate(
            text: textToProcess,
            bookId: bookId,
            charsPerPage: 2000
        )

        return Book(
            id: bookId,
            title: title,
            author: author,
            importedAt: Date(),
            sourceFilePath: sourceURL.path,
            pages: pages,
            generationProfile: nil
        )
    }
}
