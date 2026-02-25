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
    }

    /// Delete all jobs for a book
    func deleteAllJobs(for bookId: BookId) throws {
        let jobsDir = jobsDirectory(for: bookId)

        if FileManager.default.fileExists(atPath: jobsDir.path) {
            try FileManager.default.removeItem(at: jobsDir)
            logger.info("Deleted all jobs for book \(bookId.value)")
        }
    }

    /// Delete incomplete jobs (draft, ready, paused, failed) for a book
    /// Keeps completed and canceled jobs
    func deleteIncompleteJobs(for bookId: BookId) throws {
        let jobs = try loadAllJobs(for: bookId)

        let incompleteJobs = jobs.filter { job in
            job.status == .draft || job.status == .ready ||
            job.status == .paused || job.status == .failed
        }

        for job in incompleteJobs {
            try deleteJob(for: bookId, jobId: job.id)
        }

        logger.info("Deleted \(incompleteJobs.count) incomplete jobs for book \(bookId.value)")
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
