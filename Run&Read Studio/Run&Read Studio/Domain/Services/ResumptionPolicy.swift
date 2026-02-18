//
//  ResumptionPolicy.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

/// Policy for handling job resumption and retries
protocol ResumptionPolicy {
    /// Determine if a segment should be retried
    /// - Parameter segment: The segment to check
    /// - Returns: True if the segment should be retried
    func shouldRetry(segment: SynthesisSegment) -> Bool
    
    /// Calculate delay before next retry attempt
    /// - Parameter attemptCount: Number of previous attempts
    /// - Returns: Delay in seconds
    func retryDelay(for attemptCount: Int) -> TimeInterval
    
    /// Determine if a job is complete
    /// - Parameter job: The job to check
    /// - Returns: True if the job should be marked as complete
    func isJobComplete(job: SynthesisJob) -> Bool
}

// MARK: - Default Implementation

class DefaultResumptionPolicy: ResumptionPolicy {
    private let maxRetryAttempts = 3
    private let baseRetryDelay: TimeInterval = 2.0
    
    func shouldRetry(segment: SynthesisSegment) -> Bool {
        segment.status == .failed && segment.attemptCount < maxRetryAttempts
    }
    
    func retryDelay(for attemptCount: Int) -> TimeInterval {
        // Exponential backoff: 2s, 4s, 8s
        return baseRetryDelay * pow(2.0, Double(attemptCount))
    }
    
    func isJobComplete(job: SynthesisJob) -> Bool {
        // Job is complete when all segments are done or skipped
        let incompleteSegments = job.segments.filter { segment in
            segment.status != .done && segment.status != .skipped
        }
        return incompleteSegments.isEmpty
    }
}
