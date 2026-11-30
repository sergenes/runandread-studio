//
//  SynthesisSegment.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

struct SynthesisSegment: Codable, Identifiable {
    let id: UUID
    let jobId: UUID
    let pageNumber: Int // 1-based page number this segment belongs to
    var order: Int
    var text: String
    var status: SegmentStatus
    var audioAssetPath: String?
    var attemptCount: Int
    var providerRequestId: String?
    var errorMessage: String?
    var audioDurationSeconds: Double?

    init(id: UUID = UUID(), jobId: UUID, pageNumber: Int, order: Int, text: String) {
        self.id = id
        self.jobId = jobId
        self.pageNumber = pageNumber
        self.order = order
        self.text = text
        self.status = .pending
        self.attemptCount = 0
    }
}

extension SynthesisSegment {
    /// Text without any letter or digit (scene breaks such as "* * *") produces
    /// no speech, so such segments are skipped instead of sent to a provider.
    static func isSpeakable(_ text: String) -> Bool {
        text.unicodeScalars.contains { CharacterSet.alphanumerics.contains($0) }
    }
}
