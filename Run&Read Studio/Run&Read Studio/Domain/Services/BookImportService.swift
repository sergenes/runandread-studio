//
//  BookImportService.swift
//  Run&Read Studio
//
//  Service for importing books from various file formats
//

import Foundation
import OSLog

private let logger = Logger.ingestion

class BookImportService {
    private let parsers: [DocumentParser]
    private let bookRepository: BookRepository

    init(bookRepository: BookRepository) {
        self.bookRepository = bookRepository
        self.parsers = [
            TXTParser(),
            EPUBParser(),
            PDFParser()
        ]
    }

    /// Import a document from URL
    func importDocument(from url: URL) async throws -> ImportedDocument {
        logger.info("Importing document: \(url.lastPathComponent)")

        guard let parser = parsers.first(where: { $0.canParse(url: url) }) else {
            throw ParsingError.unsupportedFormat
        }

        let document = try await parser.parse(url: url)
        logger.info("Document imported successfully: \(document.title)")

        return document
    }

    /// Save an imported document as a Book
    func saveBook(_ document: ImportedDocument) async throws -> Book {
        logger.info("Saving book: \(document.title)")

        let book = document.toBook()
        try bookRepository.save(book)

        // Save chapter text files
        for chapter in book.chapters {
            try bookRepository.saveChapterText(chapter, bookId: book.id)
        }

        logger.info("Book saved successfully: \(book.id.value.uuidString)")
        return book
    }

    /// Convenience method to import and save in one step
    func importAndSaveBook(from url: URL) async throws -> Book {
        let document = try await importDocument(from: url)
        return try await saveBook(document)
    }
}
