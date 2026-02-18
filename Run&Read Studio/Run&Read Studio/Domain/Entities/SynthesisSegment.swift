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
    let chapterId: ChapterId
    var order: Int
    var text: String
    var status: SegmentStatus
    var audioAssetPath: String?
    var attemptCount: Int
    var providerRequestId: String?
    var errorMessage: String?
    var audioDurationSeconds: Double?
    
    init(id: UUID = UUID(), jobId: UUID, chapterId: ChapterId, order: Int, text: String) {
        self.id = id
        self.jobId = jobId
        self.chapterId = chapterId
        self.order = order
        self.text = text
        self.status = .pending
        self.attemptCount = 0
    }
}
