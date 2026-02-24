//
//  PlaybackSession.swift
//  Run&Read Studio
//
//  Represents an active or saved playback session for an audiobook
//

import Foundation

struct PlaybackSession: Codable, Identifiable {
    let id: UUID
    let bookId: BookId
    var position: PlaybackPosition
    var playbackRate: Double
    var lastPlayedAt: Date
    var isActive: Bool
    
    init(
        id: UUID = UUID(),
        bookId: BookId,
        position: PlaybackPosition = PlaybackPosition(),
        playbackRate: Double = 1.0,
        lastPlayedAt: Date = Date(),
        isActive: Bool = false
    ) {
        self.id = id
        self.bookId = bookId
        self.position = position
        self.playbackRate = playbackRate
        self.lastPlayedAt = lastPlayedAt
        self.isActive = isActive
    }
}

/// Represents a specific position in an audiobook
struct PlaybackPosition: Codable, Equatable {
    var pageNumber: Int
    var timeInSeconds: TimeInterval
    
    init(pageNumber: Int = 1, timeInSeconds: TimeInterval = 0) {
        self.pageNumber = pageNumber
        self.timeInSeconds = timeInSeconds
    }
    
    /// Formatted display string
    var displayTime: String {
        let hours = Int(timeInSeconds) / 3600
        let minutes = (Int(timeInSeconds) % 3600) / 60
        let seconds = Int(timeInSeconds) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
}
