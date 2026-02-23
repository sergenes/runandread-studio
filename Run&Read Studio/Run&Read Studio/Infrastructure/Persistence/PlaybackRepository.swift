//
//  PlaybackRepository.swift
//  Run&Read Studio
//
//  Manages persistence of playback sessions and bookmarks
//

import Foundation
import OSLog

class PlaybackRepository {
    private let fileSystemManager: FileSystemManager
    private let logger = Logger.persistence
    
    init(fileSystemManager: FileSystemManager = .shared) {
        self.fileSystemManager = fileSystemManager
    }
    
    // MARK: - Playback Sessions
    
    func saveSession(_ session: PlaybackSession) throws {
        let path = playbackSessionPath(for: session.bookId)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(session)
        try data.write(to: path)
        logger.info("Saved playback session for book: \(session.bookId.value.uuidString)")
    }
    
    func loadSession(for bookId: BookId) throws -> PlaybackSession? {
        let path = playbackSessionPath(for: bookId)
        guard FileManager.default.fileExists(atPath: path.path) else {
            return nil
        }
        let data = try Data(contentsOf: path)
        let decoder = JSONDecoder()
        return try decoder.decode(PlaybackSession.self, from: data)
    }
    
    func deleteSession(for bookId: BookId) throws {
        let path = playbackSessionPath(for: bookId)
        try FileManager.default.removeItem(at: path)
        logger.info("Deleted playback session for book: \(bookId.value.uuidString)")
    }
    
    // MARK: - Bookmarks
    
    func saveBookmark(_ bookmark: Bookmark) throws {
        var bookmarks = try loadBookmarks(for: bookmark.bookId)

        // Replace existing bookmark with same ID or append new
        if let index = bookmarks.firstIndex(where: { $0.id == bookmark.id }) {
            bookmarks[index] = bookmark
        } else {
            bookmarks.append(bookmark)
        }

        let path = bookmarksPath(for: bookmark.bookId)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(bookmarks)
        try data.write(to: path)
        logger.info("Saved bookmark for book: \(bookmark.bookId.value.uuidString)")
    }
    
    func loadBookmarks(for bookId: BookId) throws -> [Bookmark] {
        let path = bookmarksPath(for: bookId)
        guard FileManager.default.fileExists(atPath: path.path) else {
            return []
        }
        let data = try Data(contentsOf: path)
        let decoder = JSONDecoder()
        return try decoder.decode([Bookmark].self, from: data)
    }
    
    func deleteBookmark(_ bookmarkId: UUID, for bookId: BookId) throws {
        var bookmarks = try loadBookmarks(for: bookId)
        bookmarks.removeAll { $0.id == bookmarkId }

        let path = bookmarksPath(for: bookId)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(bookmarks)
        try data.write(to: path)
        logger.info("Deleted bookmark \(bookmarkId.uuidString) for book: \(bookId.value.uuidString)")
    }
    
    // MARK: - Private Helpers
    
    private func playbackSessionPath(for bookId: BookId) -> URL {
        fileSystemManager.bookDirectory(for: bookId)
            .appendingPathComponent("playback-session.json")
    }
    
    private func bookmarksPath(for bookId: BookId) -> URL {
        fileSystemManager.bookDirectory(for: bookId)
            .appendingPathComponent("bookmarks.json")
    }
}
