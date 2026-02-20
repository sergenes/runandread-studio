//
//  GenerationPipeline.swift
//  Run&Read Studio
//
//  Created by Claude on 2/19/26.
//

import Foundation
import OSLog
import Combine

/// Orchestrates the full audiobook generation pipeline with pause/resume capability
@MainActor
class GenerationPipeline: ObservableObject {
    // MARK: - Published Properties

    @Published private(set) var currentJob: SynthesisJob?
    @Published private(set) var currentSegmentIndex: Int = 0
    @Published private(set) var throughputCharsPerSecond: Double = 0
    @Published private(set) var estimatedRemainingSeconds: TimeInterval = 0

    // MARK: - Dependencies

    private let providerManager: ProviderManager
    private let segmentationService: SegmentationService
    private let normalizationService: TextNormalizationService
    private let resumptionPolicy: ResumptionPolicy
    private let jobRepository: SynthesisJobRepository
    private let fileSystemManager: FileSystemManager
    private let logger = Logger.tts

    // MARK: - State

    private var activeTasks: [UUID: Task<Void, Never>] = [:]
    private var isPaused = false
    private var isCancelled = false
    private var startTime: Date?
    private var processedCharacters: Int = 0

    // MARK: - Initialization

    init(
        providerManager: ProviderManager,
        segmentationService: SegmentationService,
        normalizationService: TextNormalizationService,
        resumptionPolicy: ResumptionPolicy,
        jobRepository: SynthesisJobRepository,
        fileSystemManager: FileSystemManager
    ) {
        self.providerManager = providerManager
        self.segmentationService = segmentationService
        self.normalizationService = normalizationService
        self.resumptionPolicy = resumptionPolicy
        self.jobRepository = jobRepository
        self.fileSystemManager = fileSystemManager
    }

    /// Convenience initializer with shared dependencies (must be called from MainActor context)
    @MainActor
    static func makeDefault() -> GenerationPipeline {
        return GenerationPipeline(
            providerManager: .shared,
            segmentationService: DefaultSegmentationService(),
            normalizationService: DefaultTextNormalizationService(),
            resumptionPolicy: DefaultResumptionPolicy(),
            jobRepository: .shared,
            fileSystemManager: .shared
        )
    }

    // MARK: - Job Creation

    /// Create a new synthesis job from a book
    func createJob(
        for book: Book,
        providerId: String,
        voiceId: String,
        settings: [String: String]
    ) throws -> SynthesisJob {
        logger.info("Creating synthesis job for book: \(book.title)")

        // Validate provider
        guard providerManager.isLocalProvider(providerId) ||
              providerManager.getCloudProvider(for: providerId) != nil else {
            throw GenerationError.providerNotFound
        }

        // Build segments from pages (starting from the configured page)
        var allSegments: [SynthesisSegment] = []
        let jobId = UUID()

        for page in book.pagesToGenerate {
            // Normalize text
            let normalizedText = normalizationService.normalize(page.normalizedText ?? page.text, preset: .narrationFriendly)

            // Determine max length based on provider
            let maxLength: Int
            if providerManager.isLocalProvider(providerId) {
                maxLength = 4000 // Apple TTS can handle longer segments
            } else if let provider = providerManager.getCloudProvider(for: providerId) {
                maxLength = provider.capabilities.maxTextLength
            } else {
                maxLength = 4000
            }

            // Segment the text
            let textSegments = segmentationService.segment(normalizedText, maxLength: maxLength)

            // Create segment entities
            for text in textSegments {
                let segment = SynthesisSegment(
                    jobId: jobId,
                    pageNumber: page.pageNumber,
                    order: allSegments.count,
                    text: text
                )
                allSegments.append(segment)
            }
        }

        logger.info("Created \(allSegments.count) segments from \(book.pages.count) pages")

        // Create job
        let job = SynthesisJob(
            id: jobId,
            bookId: book.id,
            createdAt: Date(),
            status: .ready,
            providerId: providerId,
            voiceId: voiceId,
            settings: settings,
            segments: allSegments,
            costEstimate: nil,
            timeEstimate: nil
        )

        // Persist job
        try jobRepository.saveJob(job, for: book.id)

        return job
    }

    // MARK: - Job Execution

    /// Start a synthesis job
    func startJob(_ job: SynthesisJob) async throws {
        logger.info("Starting synthesis job: \(job.id)")

        // Reset state
        isPaused = false
        isCancelled = false
        startTime = Date()
        processedCharacters = 0

        // Update job status
        var updatedJob = job
        updatedJob.status = .running
        try jobRepository.saveJob(updatedJob, for: job.bookId)

        currentJob = updatedJob

        // Start generation
        try await processSegments(job: updatedJob)
    }

    /// Resume a paused or failed job
    func resumeJob(_ job: SynthesisJob) async throws {
        logger.info("Resuming synthesis job: \(job.id)")

        // IMPORTANT: Reload job from disk to get latest segment statuses
        // This ensures we don't lose progress from previous sessions
        let reloadedJob = try jobRepository.loadJob(for: job.bookId, jobId: job.id)

        logger.info("Reloaded job from disk: \(reloadedJob.completedSegments) of \(reloadedJob.segments.count) segments completed")

        // Reset state
        isPaused = false
        isCancelled = false
        startTime = Date()

        // Calculate processed characters from completed segments
        processedCharacters = reloadedJob.segments
            .filter { $0.status.isComplete }
            .reduce(0) { $0 + $1.text.count }

        // Update job status to running
        var updatedJob = reloadedJob
        updatedJob.status = .running
        try jobRepository.saveJob(updatedJob, for: job.bookId)

        currentJob = updatedJob

        // Continue generation (will automatically skip completed segments)
        try await processSegments(job: updatedJob)
    }

    /// Pause the current job
    func pauseJob() async throws {
        logger.info("Pausing synthesis job")

        isPaused = true

        // Cancel all active tasks
        for (_, task) in activeTasks {
            task.cancel()
        }
        activeTasks.removeAll()

        // Update job status
        guard var job = currentJob else { return }
        job.status = .paused
        try jobRepository.saveJob(job, for: job.bookId)

        currentJob = job
    }

    /// Cancel the current job
    func cancelJob() async throws {
        logger.info("Cancelling synthesis job")

        isCancelled = true

        // Cancel all active tasks
        for (_, task) in activeTasks {
            task.cancel()
        }
        activeTasks.removeAll()

        // Update job status
        guard var job = currentJob else { return }
        job.status = .canceled
        try jobRepository.saveJob(job, for: job.bookId)

        currentJob = nil
    }

    // MARK: - Segment Processing

    private func processSegments(job: SynthesisJob) async throws {
        let concurrencyLimit = PreferencesManager.shared.recommendedConcurrency(for: job.providerId)
        logger.info("Processing segments with concurrency limit: \(concurrencyLimit)")

        var job = job

        // Get pending segments
        let pendingSegments = job.segments.filter { $0.status == .pending || $0.status == .failed }

        for segment in pendingSegments {
            // Check if paused or cancelled
            if isPaused {
                logger.info("Job paused, stopping segment processing")
                return
            }

            if isCancelled {
                logger.info("Job cancelled, stopping segment processing")
                return
            }

            // Wait if we're at concurrency limit
            while activeTasks.count >= concurrencyLimit {
                try await Task.sleep(for: .milliseconds(100))
            }

            // Start segment synthesis
            let task = Task {
                await processSegment(segment, in: &job)
            }

            activeTasks[segment.id] = task

            // Wait for task to complete
            await task.value
            activeTasks.removeValue(forKey: segment.id)
        }

        // Wait for all remaining tasks
        for (_, task) in activeTasks {
            await task.value
        }
        activeTasks.removeAll()

        // Don't update status if we paused or cancelled - status already set
        if isPaused || isCancelled {
            logger.info("Job processing stopped due to pause/cancel")
            return
        }

        // Check if job is complete
        if resumptionPolicy.isJobComplete(job: job) {
            job.status = .completed
            logger.info("Job completed successfully")
        } else {
            job.status = .failed
            logger.warning("Job failed with incomplete segments")
        }

        try jobRepository.saveJob(job, for: job.bookId)
        currentJob = job
    }

    private func processSegment(_ segment: SynthesisSegment, in job: inout SynthesisJob) async {
        let totalSegments = job.segments.count
        logger.debug("Processing segment \(segment.order + 1)/\(totalSegments)")

        // Find segment in job
        guard let index = job.segments.firstIndex(where: { $0.id == segment.id }) else {
            return
        }

        var segment = segment
        segment.status = .synthesizing
        segment.attemptCount += 1
        job.segments[index] = segment

        // Save progress
        try? jobRepository.saveJob(job, for: job.bookId)

        await MainActor.run {
            currentJob = job
            currentSegmentIndex = segment.order
        }

        do {
            // Synthesize audio
            let audioURL = try await synthesizeSegment(segment, providerId: job.providerId, voiceId: job.voiceId, settings: job.settings)

            // Update segment
            segment.status = .done
            segment.audioAssetPath = audioURL.lastPathComponent
            segment.errorMessage = nil

            // Update statistics
            processedCharacters += segment.text.count
            if let start = startTime {
                let elapsed = Date().timeIntervalSince(start)
                let throughput = Double(processedCharacters) / elapsed
                await MainActor.run {
                    throughputCharsPerSecond = throughput

                    // Calculate remaining time
                    let remainingChars = job.segments
                        .filter { $0.status != .done && $0.status != .skipped }
                        .reduce(0) { $0 + $1.text.count }

                    if throughput > 0 {
                        estimatedRemainingSeconds = Double(remainingChars) / throughput
                    }
                }
            }

            logger.info("Segment \(segment.order + 1) completed successfully")

        } catch {
            logger.error("Segment \(segment.order + 1) failed: \(error.localizedDescription)")

            segment.status = .failed
            segment.errorMessage = error.localizedDescription
        }

        // Update job
        job.segments[index] = segment
        try? jobRepository.saveJob(job, for: job.bookId)

        await MainActor.run {
            currentJob = job
        }
    }

    private func synthesizeSegment(
        _ segment: SynthesisSegment,
        providerId: String,
        voiceId: String,
        settings: [String: String]
    ) async throws -> URL {
        // Determine output path
        let outputURL = fileSystemManager.audioSegmentPath(
            for: segment.jobId,
            segmentId: segment.id
        )

        // Route to appropriate provider
        if providerManager.isLocalProvider(providerId) {
            return try await synthesizeWithLocalProvider(
                segment: segment,
                providerId: providerId,
                voiceId: voiceId,
                settings: settings,
                outputURL: outputURL
            )
        } else {
            return try await synthesizeWithCloudProvider(
                segment: segment,
                providerId: providerId,
                voiceId: voiceId,
                settings: settings,
                outputURL: outputURL
            )
        }
    }

    private func synthesizeWithLocalProvider(
        segment: SynthesisSegment,
        providerId: String,
        voiceId: String,
        settings: [String: String],
        outputURL: URL
    ) async throws -> URL {
        guard let provider = providerManager.getLocalProvider(for: providerId) else {
            throw GenerationError.providerNotFound
        }

        // Get voice
        let voices = provider.fetchVoices()
        guard let voice = voices.first(where: { $0.id == voiceId }) else {
            throw GenerationError.voiceNotFound
        }

        // Parse settings
        let localSettings = LocalTTSSettings(
            rate: Float(settings["rate"] ?? "1.0") ?? 1.0,
            pitch: Float(settings["pitch"] ?? "0.0") ?? 0.0,
            volume: Float(settings["volume"] ?? "0.8") ?? 0.8
        )

        // Synthesize
        let result = try await provider.synthesize(text: segment.text, voice: voice, settings: localSettings)

        // Move file to final location
        try FileManager.default.createDirectory(
            at: outputURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        try FileManager.default.moveItem(at: result.audioFileURL, to: outputURL)

        return outputURL
    }

    private func synthesizeWithCloudProvider(
        segment: SynthesisSegment,
        providerId: String,
        voiceId: String,
        settings: [String: String],
        outputURL: URL
    ) async throws -> URL {
        guard let provider = providerManager.getCloudProvider(for: providerId) else {
            throw GenerationError.providerNotFound
        }

        // Get voice
        let voices = try await provider.fetchVoices()
        guard let voice = voices.first(where: { $0.id == voiceId }) else {
            throw GenerationError.voiceNotFound
        }

        // Synthesize
        let result = try await provider.synthesize(text: segment.text, voice: voice, settings: settings)

        // Write audio data to file
        try FileManager.default.createDirectory(
            at: outputURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        try result.audioData.write(to: outputURL)

        return outputURL
    }

    // MARK: - Retry Management

    /// Retry a failed segment
    func retrySegment(_ segmentId: UUID) async throws {
        guard var job = currentJob else {
            throw GenerationError.noActiveJob
        }

        guard let index = job.segments.firstIndex(where: { $0.id == segmentId }) else {
            throw GenerationError.segmentNotFound
        }

        var segment = job.segments[index]

        // Reset segment to pending
        segment.status = .pending
        segment.errorMessage = nil
        job.segments[index] = segment

        // Save job
        try jobRepository.saveJob(job, for: job.bookId)
        currentJob = job

        logger.info("Segment \(segment.order + 1) reset for retry")
    }

    /// Skip a failed segment
    func skipSegment(_ segmentId: UUID) async throws {
        guard var job = currentJob else {
            throw GenerationError.noActiveJob
        }

        guard let index = job.segments.firstIndex(where: { $0.id == segmentId }) else {
            throw GenerationError.segmentNotFound
        }

        var segment = job.segments[index]
        segment.status = .skipped
        job.segments[index] = segment

        // Save job
        try jobRepository.saveJob(job, for: job.bookId)
        currentJob = job

        logger.info("Segment \(segment.order + 1) skipped")
    }
}

// MARK: - Errors

enum GenerationError: LocalizedError {
    case providerNotFound
    case voiceNotFound
    case noActiveJob
    case segmentNotFound
    case jobNotReady

    var errorDescription: String? {
        switch self {
        case .providerNotFound:
            return "TTS provider not found"
        case .voiceNotFound:
            return "Voice not found"
        case .noActiveJob:
            return "No active generation job"
        case .segmentNotFound:
            return "Segment not found"
        case .jobNotReady:
            return "Job is not ready to start"
        }
    }
}
