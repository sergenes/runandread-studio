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
        try fileManager.createDirectory(at: dir.appendingPathComponent("pages", isDirectory: true), withIntermediateDirectories: true)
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
    
    func pagePath(for bookId: BookId, pageId: PageId) -> URL {
        bookDirectory(for: bookId)
            .appendingPathComponent("pages", isDirectory: true)
            .appendingPathComponent("page-\(pageId.value.uuidString).txt")
    }
    
    func audioSegmentPath(for bookId: BookId, segmentId: UUID) -> URL {
        bookDirectory(for: bookId)
            .appendingPathComponent("audio", isDirectory: true)
            .appendingPathComponent("segment-\(segmentId.uuidString).mp3")
    }

    /// Segment audio for a job lives inside the book directory so it survives
    /// temp purges and is covered by storage accounting and audio deletion.
    func jobAudioDirectory(bookId: BookId, jobId: UUID) -> URL {
        bookDirectory(for: bookId)
            .appendingPathComponent("audio", isDirectory: true)
            .appendingPathComponent(jobId.uuidString, isDirectory: true)
    }

    /// Location used by builds that stored segment audio in the temp directory.
    private func legacyJobDirectory(for jobId: UUID) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("Run&Read Studio", isDirectory: true)
            .appendingPathComponent("jobs", isDirectory: true)
            .appendingPathComponent(jobId.uuidString, isDirectory: true)
    }

    func audioSegmentPath(bookId: BookId, jobId: UUID, segmentId: UUID, fileExtension: String) -> URL {
        jobAudioDirectory(bookId: bookId, jobId: jobId)
            .appendingPathComponent("segment-\(segmentId.uuidString).\(fileExtension)")
    }

    /// Finds the audio file of a segment, or nil when it no longer exists on disk.
    func existingSegmentAudioURL(bookId: BookId, jobId: UUID, filename: String) -> URL? {
        let candidates = [
            jobAudioDirectory(bookId: bookId, jobId: jobId).appendingPathComponent(filename),
            legacyJobDirectory(for: jobId).appendingPathComponent(filename),
            audioSegmentPath(bookId: bookId, filename: filename)
        ]
        return candidates.first { fileManager.fileExists(atPath: $0.path) }
    }

    func deleteJobAudio(bookId: BookId, jobId: UUID) {
        try? fileManager.removeItem(at: jobAudioDirectory(bookId: bookId, jobId: jobId))
        try? fileManager.removeItem(at: legacyJobDirectory(for: jobId))
    }

    /// True when a stitched audiobook file exists for the book.
    func hasMergedAudio(bookId: BookId) -> Bool {
        let mergedDir = bookDirectory(for: bookId).appendingPathComponent("merged", isDirectory: true)
        let files = (try? fileManager.contentsOfDirectory(atPath: mergedDir.path)) ?? []
        return files.contains { $0.hasSuffix(".mp3") || $0.hasSuffix(".m4a") }
    }

    /// Returns the path for a segment audio file given bookId and filename
    func audioSegmentPath(bookId: BookId, filename: String) -> URL {
        bookDirectory(for: bookId)
            .appendingPathComponent("audio", isDirectory: true)
            .appendingPathComponent(filename)
    }

    func mergedAudioPath(for bookId: BookId) -> URL {
        let mergedDir = bookDirectory(for: bookId).appendingPathComponent("merged", isDirectory: true)
        return mergedDir.appendingPathComponent("audiobook.mp3")
    }

    /// Returns path for merged audio with format and optional part number
    func mergedAudioPath(bookId: BookId, format: String, partNumber: Int? = nil) -> URL {
        let mergedDir = bookDirectory(for: bookId).appendingPathComponent("merged", isDirectory: true)
        try? fileManager.createDirectory(at: mergedDir, withIntermediateDirectories: true)

        if let partNumber = partNumber {
            return mergedDir.appendingPathComponent("audiobook_part\(partNumber).\(format)")
        } else {
            return mergedDir.appendingPathComponent("audiobook.\(format)")
        }
    }

    /// Returns path for one part of a split export. The stem carries the job id
    /// and the part count, so a cached part is never reused for another split.
    func mergedPartPath(bookId: BookId, stem: String, fileExtension: String) -> URL {
        let mergedDir = bookDirectory(for: bookId).appendingPathComponent("merged", isDirectory: true)
        try? fileManager.createDirectory(at: mergedDir, withIntermediateDirectories: true)
        return mergedDir.appendingPathComponent("\(stem).\(fileExtension)")
    }

    func audioManifestPath(bookId: BookId) -> URL {
        bookDirectory(for: bookId)
            .appendingPathComponent("merged", isDirectory: true)
            .appendingPathComponent("manifest.json")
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
    
    // MARK: - Storage Management
    
    /// Calculate total storage used by a book (in bytes)
    func calculateStorageUsage(for bookId: BookId) -> UInt64 {
        let bookDir = bookDirectory(for: bookId)
        
        guard fileManager.fileExists(atPath: bookDir.path) else {
            return 0
        }
        
        return calculateDirectorySize(at: bookDir)
    }
    
    /// Calculate total storage used by all audio files for a book (in bytes)
    func calculateAudioStorageUsage(for bookId: BookId) -> UInt64 {
        let audioDir = bookDirectory(for: bookId).appendingPathComponent("audio", isDirectory: true)
        let mergedDir = bookDirectory(for: bookId).appendingPathComponent("merged", isDirectory: true)
        
        var totalSize: UInt64 = 0
        
        if fileManager.fileExists(atPath: audioDir.path) {
            totalSize += calculateDirectorySize(at: audioDir)
        }
        
        if fileManager.fileExists(atPath: mergedDir.path) {
            totalSize += calculateDirectorySize(at: mergedDir)
        }
        
        return totalSize
    }
    
    /// Recursively calculate the size of a directory
    private func calculateDirectorySize(at url: URL) -> UInt64 {
        var totalSize: UInt64 = 0
        
        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]
        ) else {
            return 0
        }
        
        for case let fileURL as URL in enumerator {
            guard let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  resourceValues.isRegularFile == true,
                  let fileSize = resourceValues.fileSize else {
                continue
            }
            
            totalSize += UInt64(fileSize)
        }
        
        return totalSize
    }
    
    /// Delete all audio files for a book (segments and merged)
    func deleteAudioFiles(for bookId: BookId) throws {
        let audioDir = bookDirectory(for: bookId).appendingPathComponent("audio", isDirectory: true)
        let mergedDir = bookDirectory(for: bookId).appendingPathComponent("merged", isDirectory: true)
        
        // Delete audio segments
        if fileManager.fileExists(atPath: audioDir.path) {
            try fileManager.removeItem(at: audioDir)
            try fileManager.createDirectory(at: audioDir, withIntermediateDirectories: true)
            logger.info("Deleted audio segments for book \(bookId.value)")
        }
        
        // Delete merged audio
        if fileManager.fileExists(atPath: mergedDir.path) {
            try fileManager.removeItem(at: mergedDir)
            try fileManager.createDirectory(at: mergedDir, withIntermediateDirectories: true)
            logger.info("Deleted merged audio for book \(bookId.value)")
        }
    }
}
