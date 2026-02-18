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
    var chapters: [ImportedChapter]
    var startingPageIndex: Int? // Index of first page/chapter to include

    enum DocumentFormat {
        case txt
        case epub
        case pdf
    }
}

struct ImportedChapter {
    var title: String
    var text: String
    var order: Int
}

extension ImportedDocument {
    /// Converts the imported document to a Book entity
    func toBook() -> Book {
        let bookId = BookId()
        let startIndex = startingPageIndex ?? 0

        let validChapters = chapters
            .filter { $0.order >= startIndex }
            .enumerated()
            .map { index, imported in
                Chapter(
                    id: ChapterId(),
                    bookId: bookId,
                    title: imported.title,
                    order: index,
                    rawText: imported.text,
                    normalizedText: nil
                )
            }

        return Book(
            id: bookId,
            title: title,
            author: author,
            importedAt: Date(),
            sourceFilePath: sourceURL.path,
            chapters: validChapters,
            generationProfile: nil
        )
    }
}
