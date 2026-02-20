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
    /// Note: This is computed on-demand, not stored
    var hasGeneratedAudio: Bool {
        let status = PageAudioStatusService.shared.getStatus(for: bookId, pageNumber: pageNumber)
        return status?.hasAudio ?? false
    }

    /// Get the number of audio segments for this page
    var audioSegmentCount: Int {
        let status = PageAudioStatusService.shared.getStatus(for: bookId, pageNumber: pageNumber)
        return status?.segmentCount ?? 0
    }
}
