//
//  FileSystemManager.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import OSLog

/// Manages file system operations for book storage
class FileSystemManager {
    static let shared = FileSystemManager()
    
    private let fileManager = FileManager.default
    private let logger = Logger.persistence
    
    // MARK: - Directory Structure
    
    private(set) lazy var booksDirectory: URL = {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDir = appSupport.appendingPathComponent("Run&Read Studio", isDirectory: true)
        let booksDir = appDir.appendingPathComponent("Books", isDirectory: true)
        
        try? fileManager.createDirectory(at: booksDir, withIntermediateDirectories: true)
        logger.info("Books directory: \(booksDir.path)")
        
        return booksDir
    }()
    
    private init() {}
    
    // MARK: - Book Directory Management
    
    func bookDirectory(for bookId: BookId) -> URL {
        booksDirectory.appendingPathComponent(bookId.value.uuidString, isDirectory: true)
    }
    
    func createBookDirectory(for bookId: BookId) throws -> URL {
        let dir = bookDirectory(for: bookId)
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        
        // Create subdirectories
        try fileManager.createDirectory(at: dir.appendingPathComponent("chapters", isDirectory: true), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: dir.appendingPathComponent("audio", isDirectory: true), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: dir.appendingPathComponent("merged", isDirectory: true), withIntermediateDirectories: true)
        
        logger.info("Created book directory: \(dir.path)")
        return dir
    }
    
    func deleteBookDirectory(for bookId: BookId) throws {
        let dir = bookDirectory(for: bookId)
        try fileManager.removeItem(at: dir)
        logger.info("Deleted book directory: \(dir.path)")
    }
    
    // MARK: - File Paths
    
    func metadataPath(for bookId: BookId) -> URL {
        bookDirectory(for: bookId).appendingPathComponent("metadata.json")
    }
    
    func statusPath(for bookId: BookId) -> URL {
        bookDirectory(for: bookId).appendingPathComponent("status.json")
    }
    
    func ttsConfigPath(for bookId: BookId) -> URL {
        bookDirectory(for: bookId).appendingPathComponent("tts-config.json")
    }
    
    func chapterPath(for bookId: BookId, chapterId: ChapterId) -> URL {
        bookDirectory(for: bookId)
            .appendingPathComponent("chapters", isDirectory: true)
            .appendingPathComponent("chapter-\(chapterId.value.uuidString).txt")
    }
    
    func audioSegmentPath(for bookId: BookId, segmentId: UUID) -> URL {
        bookDirectory(for: bookId)
            .appendingPathComponent("audio", isDirectory: true)
            .appendingPathComponent("segment-\(segmentId.uuidString).mp3")
    }

    func audioSegmentPath(for jobId: UUID, segmentId: UUID) -> URL {
        // For M3, we'll store segments in a temp directory with jobId
        // In M4, we'll move them to the book directory after job completion
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("Run&Read Studio", isDirectory: true)
            .appendingPathComponent("jobs", isDirectory: true)
            .appendingPathComponent(jobId.uuidString, isDirectory: true)

        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        return tempDir.appendingPathComponent("segment-\(segmentId.uuidString).m4a")
    }
    
    func mergedAudioPath(for bookId: BookId, chapterId: ChapterId? = nil) -> URL {
        let mergedDir = bookDirectory(for: bookId).appendingPathComponent("merged", isDirectory: true)
        if let chapterId = chapterId {
            return mergedDir.appendingPathComponent("chapter-\(chapterId.value.uuidString).mp3")
        } else {
            return mergedDir.appendingPathComponent("audiobook.mp3")
        }
    }
    
    func timestampsPath(for bookId: BookId) -> URL {
        bookDirectory(for: bookId)
            .appendingPathComponent("merged", isDirectory: true)
            .appendingPathComponent("timestamps.json")
    }
    
    // MARK: - Library Scanning
    
    func scanLibrary() -> [BookId] {
        guard let contents = try? fileManager.contentsOfDirectory(at: booksDirectory, includingPropertiesForKeys: [.isDirectoryKey]) else {
            logger.warning("Failed to scan library directory")
            return []
        }

        let bookIds = contents.compactMap { url -> BookId? in
            guard let isDirectory = try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory,
                  isDirectory == true,
                  let uuid = UUID(uuidString: url.lastPathComponent) else {
                return nil
            }
            return BookId(value: uuid)
        }

        logger.info("Found \(bookIds.count) books in library")
        return bookIds
    }

    // MARK: - Temporary Directory

    func createTempDirectory() -> URL {
        let tempDir = fileManager.temporaryDirectory
            .appendingPathComponent("Run&Read Studio", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)

        try? fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true)
        logger.debug("Created temp directory: \(tempDir.path)")

        return tempDir
    }
}
