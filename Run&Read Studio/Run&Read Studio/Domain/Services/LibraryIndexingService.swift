//
//  LibraryIndexingService.swift
//  Run&Read Studio
//
//  Service for scanning and indexing books from the file system
//

import Foundation
import OSLog

private let logger = Logger.persistence

class LibraryIndexingService {
    private let fileSystemManager: FileSystemManager
    private let bookRepository: BookRepository

    init(fileSystemManager: FileSystemManager, bookRepository: BookRepository) {
        self.fileSystemManager = fileSystemManager
        self.bookRepository = bookRepository
    }

    /// Scans the library directory and returns all books
    func scanLibrary() async throws -> [Book] {
        logger.info("Starting library scan")

        let bookIds = fileSystemManager.scanLibrary()
        logger.info("Found \(bookIds.count) book directories")

        var books: [Book] = []

        for bookId in bookIds {
            do {
                let book = try bookRepository.load(bookId: bookId)
                books.append(book)
                logger.debug("Loaded book: \(book.title)")
            } catch {
                logger.error("Failed to load book \(bookId.value.uuidString): \(error.localizedDescription)")
            }
        }

        logger.info("Library scan complete. Loaded \(books.count) books")
        return books.sorted { $0.importedAt > $1.importedAt }
    }

    /// Rescans a specific book and returns updated data
    func rescanBook(id: BookId) async throws -> Book? {
        logger.info("Rescanning book: \(id.value.uuidString)")
        return try bookRepository.load(bookId: id)
    }
}
