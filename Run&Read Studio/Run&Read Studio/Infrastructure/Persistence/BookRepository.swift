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
    
    // MARK: - Chapter Text Storage
    
    func saveChapterText(_ chapter: Chapter, bookId: BookId) throws {
        let chapterPath = fileManager.chapterPath(for: bookId, chapterId: chapter.id)
        try chapter.rawText.write(to: chapterPath, atomically: true, encoding: .utf8)
        logger.debug("Saved chapter text: \(chapter.title)")
    }
    
    func loadChapterText(bookId: BookId, chapterId: ChapterId) throws -> String {
        let chapterPath = fileManager.chapterPath(for: bookId, chapterId: chapterId)
        return try String(contentsOf: chapterPath, encoding: .utf8)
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
