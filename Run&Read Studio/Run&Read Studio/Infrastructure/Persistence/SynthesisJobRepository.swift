//
//  SynthesisJobRepository.swift
//  Run&Read Studio
//
//  Created by Claude on 2/19/26.
//

import Foundation
import OSLog

/// Repository for persisting and loading synthesis jobs
class SynthesisJobRepository {
    static let shared = SynthesisJobRepository()

    private let fileSystemManager: FileSystemManager
    private let logger = Logger.persistence
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(fileSystemManager: FileSystemManager = .shared) {
        self.fileSystemManager = fileSystemManager

        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        decoder.dateDecodingStrategy = .iso8601
    }

    // MARK: - Job Persistence

    /// Save a synthesis job to disk
    func saveJob(_ job: SynthesisJob, for bookId: BookId) throws {
        let jobPath = jobFilePath(for: bookId, jobId: job.id)

        // Ensure directory exists
        try FileManager.default.createDirectory(
            at: jobPath.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let data = try encoder.encode(job)
        try data.write(to: jobPath, options: .atomic)

        logger.debug("Saved job \(job.id) to \(jobPath.path)")
    }

    /// Load a synthesis job from disk
    func loadJob(for bookId: BookId, jobId: UUID) throws -> SynthesisJob {
        let jobPath = jobFilePath(for: bookId, jobId: jobId)

        guard FileManager.default.fileExists(atPath: jobPath.path) else {
            throw RepositoryError.jobNotFound
        }

        let data = try Data(contentsOf: jobPath)
        let job = try decoder.decode(SynthesisJob.self, from: data)

        logger.debug("Loaded job \(job.id) from \(jobPath.path)")
        return job
    }

    /// Load all jobs for a book
    func loadAllJobs(for bookId: BookId) throws -> [SynthesisJob] {
        let jobsDir = jobsDirectory(for: bookId)

        guard FileManager.default.fileExists(atPath: jobsDir.path) else {
            return []
        }

        let contents = try FileManager.default.contentsOfDirectory(
            at: jobsDir,
            includingPropertiesForKeys: [.isRegularFileKey]
        )

        let jobFiles = contents.filter { $0.pathExtension == "json" }

        var jobs: [SynthesisJob] = []
        for file in jobFiles {
            do {
                let data = try Data(contentsOf: file)
                let job = try decoder.decode(SynthesisJob.self, from: data)
                jobs.append(job)
            } catch {
                logger.error("Failed to load job from \(file.path): \(error.localizedDescription)")
            }
        }

        logger.debug("Loaded \(jobs.count) jobs for book \(bookId.value)")
        return jobs.sorted { $0.createdAt > $1.createdAt }
    }

    /// Get the most recent job for a book
    func getMostRecentJob(for bookId: BookId) throws -> SynthesisJob? {
        let jobs = try loadAllJobs(for: bookId)
        return jobs.first
    }

    /// Get resumable jobs (paused or failed with retryable segments)
    func getResumableJobs(for bookId: BookId) throws -> [SynthesisJob] {
        let jobs = try loadAllJobs(for: bookId)

        // Find the most recent completed job
        let mostRecentCompleted = jobs.first { $0.status == .completed }

        // Filter resumable jobs
        let resumable = jobs.filter { job in
            job.status == .paused ||
            (job.status == .failed && job.segments.contains { $0.status == .failed })
        }

        // If there's a completed job that's newer than any resumable jobs,
        // don't return any resumable jobs (they're obsolete)
        if let completedJob = mostRecentCompleted,
           let newestResumable = resumable.first,
           completedJob.createdAt > newestResumable.createdAt {
            logger.info("Found obsolete resumable jobs - ignoring due to newer completed job")
            return []
        }

        return resumable
    }

    /// Delete a job
    func deleteJob(for bookId: BookId, jobId: UUID) throws {
        let jobPath = jobFilePath(for: bookId, jobId: jobId)

        if FileManager.default.fileExists(atPath: jobPath.path) {
            try FileManager.default.removeItem(at: jobPath)
            logger.info("Deleted job \(jobId)")
        }

        fileSystemManager.deleteJobAudio(bookId: bookId, jobId: jobId)
    }

    /// Delete all jobs for a book
    func deleteAllJobs(for bookId: BookId) throws {
        let jobsDir = jobsDirectory(for: bookId)

        if FileManager.default.fileExists(atPath: jobsDir.path) {
            try FileManager.default.removeItem(at: jobsDir)
            logger.info("Deleted all jobs for book \(bookId.value)")
        }
    }

    /// Delete every job that did not complete, together with its segment audio.
    /// Keeps completed jobs. Only call when no job of this book is generating.
    func deleteIncompleteJobs(for bookId: BookId) throws {
        let jobs = try loadAllJobs(for: bookId)

        let incompleteJobs = jobs.filter { $0.status != .completed }

        for job in incompleteJobs {
            try deleteJob(for: bookId, jobId: job.id)
        }

        logger.info("Deleted \(incompleteJobs.count) incomplete jobs for book \(bookId.value)")
    }

    // MARK: - Recovery

    /// Repairs a job after an interrupted run and saves it when something changed.
    /// - Parameter verifyAudio: when false, done segments are trusted without a file check
    @discardableResult
    func recoverJob(_ job: SynthesisJob, verifyAudio: Bool = true) throws -> SynthesisJob {
        let (recovered, changed) = job.recoveredAfterInterruption { segment in
            guard verifyAudio else { return true }
            guard let filename = segment.audioAssetPath else { return false }
            return fileSystemManager.existingSegmentAudioURL(
                bookId: job.bookId,
                jobId: job.id,
                filename: filename
            ) != nil
        }

        if changed {
            try saveJob(recovered, for: job.bookId)
            logger.info("Recovered job \(job.id): status \(recovered.status.rawValue), \(recovered.completedSegments) of \(recovered.segments.count) segments complete")
        }
        return recovered
    }

    /// Call once at launch, before any generation starts. A job still marked
    /// running on disk at that point was interrupted by a quit or a crash.
    func recoverInterruptedJobs() {
        for bookId in fileSystemManager.scanLibrary() {
            guard let jobs = try? loadAllJobs(for: bookId) else { continue }
            let hasMergedAudio = fileSystemManager.hasMergedAudio(bookId: bookId)

            for job in jobs where job.status != .canceled {
                // A completed book whose stitched file still exists stays usable
                // even if its segment files are gone (older builds kept them in temp).
                let verifyAudio = !(job.status == .completed && hasMergedAudio)
                do {
                    try recoverJob(job, verifyAudio: verifyAudio)
                } catch {
                    logger.error("Failed to recover job \(job.id): \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - File Paths

    private func jobsDirectory(for bookId: BookId) -> URL {
        fileSystemManager.bookDirectory(for: bookId)
            .appendingPathComponent("jobs", isDirectory: true)
    }

    private func jobFilePath(for bookId: BookId, jobId: UUID) -> URL {
        jobsDirectory(for: bookId)
            .appendingPathComponent("job-\(jobId.uuidString).json")
    }
}

// MARK: - Errors

enum RepositoryError: LocalizedError {
    case jobNotFound
    case encodingFailed
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .jobNotFound:
            return "Synthesis job not found"
        case .encodingFailed:
            return "Failed to encode job data"
        case .decodingFailed:
            return "Failed to decode job data"
        }
    }
}
