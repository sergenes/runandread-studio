//
//  PageAudioStatusService.swift
//  Run&Read Studio
//
//  Service for querying audio segment status for individual pages
//

import Foundation
import OSLog

/// Audio status for a single page
struct PageAudioStatus {
    let pageNumber: Int
    let segments: [SegmentInfo]
    
    struct SegmentInfo {
        let segmentId: UUID
        let order: Int
        let text: String
        let status: SegmentStatus
        let audioFilePath: String?
        let duration: Double?
    }
    
    var hasAudio: Bool {
        segments.contains { $0.status.isComplete }
    }
    
    var isFullyGenerated: Bool {
        !segments.isEmpty && segments.allSatisfy { $0.status.isComplete }
    }
    
    var segmentCount: Int {
        segments.count
    }
}

/// Service for querying page audio status
class PageAudioStatusService {
    static let shared = PageAudioStatusService()
    
    private let jobRepository: SynthesisJobRepository
    private let logger = Logger.persistence
    
    init(jobRepository: SynthesisJobRepository = .shared) {
        self.jobRepository = jobRepository
    }
    
    /// Get audio status for a specific page
    func getStatus(for bookId: BookId, pageNumber: Int) -> PageAudioStatus? {
        do {
            // Get the most recent job
            guard let job = try jobRepository.getMostRecentJob(for: bookId) else {
                return nil
            }
            
            // Filter segments for this page
            let pageSegments = job.segments
                .filter { $0.pageNumber == pageNumber }
                .sorted { $0.order < $1.order }
            
            // Convert to SegmentInfo with full audio file paths
            let segmentInfos = pageSegments.map { segment in
                // Reconstruct full path from filename if available
                let fullAudioPath: String?
                if let filename = segment.audioAssetPath {
                    let jobURL = FileSystemManager.shared.jobAudioFilePath(for: job.id, filename: filename)
                    let bookURL = FileSystemManager.shared.audioSegmentPath(bookId: bookId, filename: filename)

                    if FileManager.default.fileExists(atPath: jobURL.path) {
                        fullAudioPath = jobURL.path
                    } else if FileManager.default.fileExists(atPath: bookURL.path) {
                        fullAudioPath = bookURL.path
                    } else {
                        fullAudioPath = jobURL.path
                    }
                } else {
                    fullAudioPath = nil
                }

                return PageAudioStatus.SegmentInfo(
                    segmentId: segment.id,
                    order: segment.order,
                    text: segment.text,
                    status: segment.status,
                    audioFilePath: fullAudioPath,
                    duration: segment.audioDurationSeconds
                )
            }
            
            return PageAudioStatus(
                pageNumber: pageNumber,
                segments: segmentInfos
            )
            
        } catch {
            logger.error("Failed to load audio status for page \(pageNumber): \(error.localizedDescription)")
            return nil
        }
    }
    
    /// Get audio status for multiple pages (batch query)
    func getStatuses(for bookId: BookId, pageNumbers: [Int]) -> [Int: PageAudioStatus] {
        var results: [Int: PageAudioStatus] = [:]
        
        for pageNumber in pageNumbers {
            if let status = getStatus(for: bookId, pageNumber: pageNumber) {
                results[pageNumber] = status
            }
        }
        
        return results
    }
}
