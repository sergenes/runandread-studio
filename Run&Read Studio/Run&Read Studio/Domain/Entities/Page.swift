//
//  Page.swift
//  Run&Read Studio
//
//  Created by Claude on 2/19/26.
//

import Foundation

struct Page: Codable, Identifiable {
    let id: PageId
    let bookId: BookId
    var pageNumber: Int // 1-based page number
    var text: String
    var normalizedText: String?

    var characterCount: Int {
        text.count
    }

    var hasNormalizedText: Bool {
        normalizedText != nil && !(normalizedText?.isEmpty ?? true)
    }

    /// Check if this page has any generated audio segments
    var hasGeneratedAudio: Bool {
        // This will be updated when we map segments to pages
        // For now, return false
        false
    }
}
