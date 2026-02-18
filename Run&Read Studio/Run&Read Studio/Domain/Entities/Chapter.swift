//
//  Chapter.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

struct Chapter: Codable, Identifiable {
    let id: ChapterId
    let bookId: BookId
    var title: String
    var order: Int
    var rawText: String
    var normalizedText: String?
    
    var characterCount: Int {
        rawText.count
    }
    
    var hasNormalizedText: Bool {
        normalizedText != nil && !(normalizedText?.isEmpty ?? true)
    }
}
