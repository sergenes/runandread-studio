//
//  BookAudioStatusService.swift
//  Run&Read Studio
//
//  Service for calculating audio generation status for books
//

import Foundation
import OSLog

/// Audio generation status for a book
struct BookAudioStatus {
    let bookId: BookId
    let status: Status
    let progressPercentage: Double // 0.0 to 1.0
    let completedSegments: Int
    let totalSegments: Int
    
    enum Status {
        case noAudio           // No generation has started
        case inProgress        // Generation in progress or paused
        case completed         // All segments completed
    }
    
    var displayStatus: String {
        switch status {
        case .noAudio:
            return "No Audio"
        case .inProgress:
            return String(format: "%.0f%% Generated", progressPercentage * 100)
        case .completed:
            return "Complete"
        }
    }
}

/// Service for querying book audio generation status
class BookAudioStatusService {
    static let shared = BookAudioStatusService()
    
    private let jobRepository: SynthesisJobRepository
    private let logger = Logger.persistence
    private var statusCache: [BookId: BookAudioStatus] = [:]
    
    init(jobRepository: SynthesisJobRepository = .shared) {
        self.jobRepository = jobRepository
    }
    
    /// Get audio status for a book
    func getStatus(for bookId: BookId) -> BookAudioStatus {
        // Check cache first
        if let cached = statusCache[bookId] {
            return cached
        }
        
        // Query repository
        do {
            let jobs = try jobRepository.loadAllJobs(for: bookId)
            
            // Find most recent job
            guard let mostRecentJob = jobs.first else {
                let status = BookAudioStatus(
                    bookId: bookId,
                    status: .noAudio,
                    progressPercentage: 0.0,
                    completedSegments: 0,
                    totalSegments: 0
                )
                statusCache[bookId] = status
                return status
            }
            
            // Calculate status from job
            let completedCount = mostRecentJob.completedSegments
            let totalCount = mostRecentJob.segments.count
            let progress = totalCount > 0 ? Double(completedCount) / Double(totalCount) : 0.0
            
            let statusType: BookAudioStatus.Status
            if completedCount == 0 {
                statusType = .noAudio
            } else if completedCount == totalCount {
                statusType = .completed
            } else {
                statusType = .inProgress
            }
            
            let status = BookAudioStatus(
                bookId: bookId,
                status: statusType,
                progressPercentage: progress,
                completedSegments: completedCount,
                totalSegments: totalCount
            )
            
            statusCache[bookId] = status
            return status
            
        } catch {
            logger.error("Failed to load audio status for book \(bookId.value): \(error.localizedDescription)")
            
            let status = BookAudioStatus(
                bookId: bookId,
                status: .noAudio,
                progressPercentage: 0.0,
                completedSegments: 0,
                totalSegments: 0
            )
            statusCache[bookId] = status
            return status
        }
    }
    
    /// Invalidate cache for a specific book (call after job updates)
    func invalidateCache(for bookId: BookId) {
        statusCache.removeValue(forKey: bookId)
    }
    
    /// Clear entire cache
    func clearCache() {
        statusCache.removeAll()
    }
}
