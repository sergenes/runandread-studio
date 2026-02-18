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
    var chapters: [Chapter]
    var generationProfile: GenerationProfile?
    
    var totalCharacterCount: Int {
        chapters.reduce(0) { $0 + $1.rawText.count }
    }
    
    var estimatedReadingTimeSeconds: Double {
        // Formula: totalSeconds = (characterCount × 0.08) / voiceRate
        let voiceRate = generationProfile?.voiceRate ?? 1.0
        return Double(totalCharacterCount) * 0.08 / voiceRate
    }
}

struct GenerationProfile: Codable {
    var providerId: String
    var voiceId: String
    var voiceRate: Double // Speed multiplier (1.0 = normal)
    var audioFormat: String
    var settings: [String: String] // Provider-specific settings
}
