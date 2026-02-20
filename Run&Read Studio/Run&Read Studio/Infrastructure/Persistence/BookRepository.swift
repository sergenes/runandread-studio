//
//  BookRepository.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import OSLog

/// Repository for managing book persistence using file-based storage
class BookRepository {
    private let fileManager = FileSystemManager.shared
    private let logger = Logger.persistence
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    init() {
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        decoder.dateDecodingStrategy = .iso8601
    }
    
    // MARK: - Book Operations
    
    func save(_ book: Book) throws {
        let metadataPath = fileManager.metadataPath(for: book.id)
        
        // Ensure directory exists
        if !FileManager.default.fileExists(atPath: fileManager.bookDirectory(for: book.id).path) {
            try fileManager.createBookDirectory(for: book.id)
        }
        
        // Save metadata
        let data = try encoder.encode(book)
        try data.write(to: metadataPath, options: .atomic)
        
        logger.info("Saved book: \(book.title) [\(book.id.value.uuidString)]")
    }
    
    func load(bookId: BookId) throws -> Book {
        let metadataPath = fileManager.metadataPath(for: bookId)
        let data = try Data(contentsOf: metadataPath)
        let book = try decoder.decode(Book.self, from: data)
        
        logger.debug("Loaded book: \(book.title)")
        return book
    }
    
    func delete(bookId: BookId) throws {
        try fileManager.deleteBookDirectory(for: bookId)
        logger.info("Deleted book: \(bookId.value.uuidString)")
    }
    
    /// Delete all resources for a book including directory, pages, audio, metadata, and synthesis jobs
    func deleteAllResources(bookId: BookId) throws {
        logger.info("Starting deletion of all resources for book: \(bookId.value.uuidString)")
        
        // Delete all synthesis jobs first
        do {
            try SynthesisJobRepository.shared.deleteAllJobs(for: bookId)
            logger.debug("Deleted all synthesis jobs for book")
        } catch {
            logger.error("Failed to delete synthesis jobs: \(error.localizedDescription)")
            // Continue with deletion even if job cleanup fails
        }
        
        // Delete entire book directory (includes pages, audio, metadata, etc.)
        do {
            try fileManager.deleteBookDirectory(for: bookId)
            logger.info("Successfully deleted all resources for book: \(bookId.value.uuidString)")
        } catch {
            logger.error("Failed to delete book directory: \(error.localizedDescription)")
            throw error
        }
    }
    
    func loadAll() throws -> [Book] {
        let bookIds = fileManager.scanLibrary()
        return bookIds.compactMap { bookId in
            do {
                return try load(bookId: bookId)
            } catch {
                logger.error("Failed to load book \(bookId.value.uuidString): \(error.localizedDescription)")
                return nil
            }
        }
    }
    
    // MARK: - Page Text Storage

    func savePageText(_ page: Page, bookId: BookId) throws {
        let pagePath = fileManager.pagePath(for: bookId, pageId: page.id)
        try page.text.write(to: pagePath, atomically: true, encoding: .utf8)
        logger.debug("Saved page text: Page \(page.pageNumber)")
    }

    func loadPageText(bookId: BookId, pageId: PageId) throws -> String {
        let pagePath = fileManager.pagePath(for: bookId, pageId: pageId)
        return try String(contentsOf: pagePath, encoding: .utf8)
    }
    
    // MARK: - TTS Configuration
    
    func saveTTSConfig(_ profile: GenerationProfile, for bookId: BookId) throws {
        let configPath = fileManager.ttsConfigPath(for: bookId)
        let data = try encoder.encode(profile)
        try data.write(to: configPath, options: .atomic)
        logger.info("Saved TTS config for book: \(bookId.value.uuidString)")
    }
    
    func loadTTSConfig(for bookId: BookId) throws -> GenerationProfile? {
        let configPath = fileManager.ttsConfigPath(for: bookId)
        guard FileManager.default.fileExists(atPath: configPath.path) else {
            return nil
        }
        let data = try Data(contentsOf: configPath)
        return try decoder.decode(GenerationProfile.self, from: data)
    }
}
