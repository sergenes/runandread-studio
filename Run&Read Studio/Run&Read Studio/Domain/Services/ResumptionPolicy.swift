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

    /// How many times one segment is attempted within a single run
    var maxAttemptsPerRun: Int { get }
}

// MARK: - Failure Classification

/// What the pipeline does after a segment synthesis error
enum SynthesisFailureAction: Equatable {
    /// Transient problem. Try again, after the provider's requested delay when it sent one.
    case retry(after: TimeInterval?)
    /// Credentials are rejected, so every remaining segment would fail the same way
    case abortJob
    /// The user paused or cancelled
    case cancelled
    /// Permanent problem with this segment only
    case fail
}

enum SynthesisFailureClassifier {
    static func action(for error: Error) -> SynthesisFailureAction {
        if error is CancellationError {
            return .cancelled
        }

        if let providerError = error as? ProviderError {
            switch providerError {
            case .noAPIKey:
                return .abortJob
            case .apiError(let statusCode, _, let retryAfter):
                switch statusCode {
                case 401, 403:
                    return .abortJob
                case 408, 429, 500...599:
                    return .retry(after: retryAfter)
                default:
                    return .fail
                }
            case .networkError(let underlying):
                return action(for: underlying)
            case .invalidResponse:
                return .fail
            }
        }

        if let urlError = error as? URLError {
            switch urlError.code {
            case .cancelled:
                return .cancelled
            case .timedOut, .networkConnectionLost, .notConnectedToInternet,
                 .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed:
                return .retry(after: nil)
            default:
                return .fail
            }
        }

        return .fail
    }
}

// MARK: - Default Implementation

class DefaultResumptionPolicy: ResumptionPolicy {
    private let maxRetryAttempts = 3
    let maxAttemptsPerRun = 3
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
