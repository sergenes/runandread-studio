//
//  SynthesisJob.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

struct SynthesisJob: Codable, Identifiable {
    let id: UUID
    let bookId: BookId
    let createdAt: Date
    var status: JobStatus
    var providerId: String
    var voiceId: String
    var settings: [String: String]
    var segments: [SynthesisSegment]
    var costEstimate: Decimal?
    var timeEstimate: Estimate?
    
    var progress: Double {
        guard !segments.isEmpty else { return 0 }
        let completed = segments.filter { $0.status.isComplete }.count
        return Double(completed) / Double(segments.count)
    }
    
    var completedSegments: Int {
        segments.filter { $0.status.isComplete }.count
    }
    
    var failedSegments: Int {
        segments.filter { $0.status == .failed }.count
    }
}
