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

// MARK: - Recovery

extension SynthesisJob {
    /// Returns the job as it must look when no generation is running for it.
    /// Segments caught mid-synthesis and done segments without audio go back to pending.
    func recoveredAfterInterruption(hasAudio: (SynthesisSegment) -> Bool) -> (job: SynthesisJob, changed: Bool) {
        var job = self
        var changed = false

        for index in job.segments.indices {
            let segment = job.segments[index]
            let lostAudio = segment.status == .done && !hasAudio(segment)

            if segment.status == .synthesizing || lostAudio {
                job.segments[index].status = .pending
                job.segments[index].errorMessage = nil
                if lostAudio {
                    job.segments[index].audioAssetPath = nil
                    job.segments[index].audioDurationSeconds = nil
                }
                changed = true
            }
        }

        let hasOpenSegments = job.segments.contains { !$0.status.isComplete }
        if job.status == .running || (job.status == .completed && hasOpenSegments) {
            job.status = hasOpenSegments ? .paused : .completed
            changed = true
        }

        return (job, changed)
    }
}
