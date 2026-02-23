//
//  Bookmark.swift
//  Run&Read Studio
//
//  Represents a saved bookmark in an audiobook
//

import Foundation

struct Bookmark: Codable, Identifiable {
    let id: UUID
    let bookId: BookId
    var title: String
    var position: PlaybackPosition
    var note: String?
    var createdAt: Date
    
    init(
        id: UUID = UUID(),
        bookId: BookId,
        title: String,
        position: PlaybackPosition,
        note: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.bookId = bookId
        self.title = title
        self.position = position
        self.note = note
        self.createdAt = createdAt
    }
}
