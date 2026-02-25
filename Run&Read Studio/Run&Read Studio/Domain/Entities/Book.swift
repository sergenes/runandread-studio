//
//  Book.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

struct Book: Codable, Identifiable {
    let id: BookId
    var title: String
    var author: String?
    let importedAt: Date
    var sourceFilePath: String?
    var pages: [Page]
    var generationProfile: GenerationProfile?
    var startingPageNumber: Int = 1 // Page number to start generation from (1-based)

    var totalCharacterCount: Int {
        pages.reduce(0) { $0 + $1.text.count }
    }

    var estimatedReadingTimeSeconds: Double {
        // Formula: totalSeconds = (characterCount × 0.08) / voiceRate
        let voiceRate = generationProfile?.voiceRate ?? 1.0
        return Double(totalCharacterCount) * 0.08 / voiceRate
    }

    var estimatedReadingTimeFormatted: String {
        let seconds = estimatedReadingTimeSeconds
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    var pagesToGenerate: [Page] {
        pages.filter { $0.pageNumber >= startingPageNumber }
    }
    
    /// Calculate storage usage for this book (call from background thread if needed)
    func calculateStorageUsage() -> UInt64 {
        return FileSystemManager.shared.calculateStorageUsage(for: id)
    }
    
    /// Calculate audio storage usage for this book
    func calculateAudioStorageUsage() -> UInt64 {
        return FileSystemManager.shared.calculateAudioStorageUsage(for: id)
    }
    
    /// Format storage size in human-readable form
    static func formatStorageSize(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}

struct GenerationProfile: Codable {
    var providerId: String
    var voiceId: String
    var voiceRate: Double // Speed multiplier (1.0 = normal)
    var audioFormat: String
    var settings: [String: String] // Provider-specific settings
}
