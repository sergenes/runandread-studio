//
//  GenerationProgressViewModel.swift
//  Run&Read Studio
//
//  Created by Claude on 2/19/26.
//

import Foundation
import OSLog

@MainActor
@Observable
class GenerationProgressViewModel {
    // MARK: - Published Properties

    private(set) var job: SynthesisJob?
    private(set) var isGenerating = false
    private(set) var isPaused = false
    private(set) var currentSegment: SynthesisSegment?
    private(set) var throughput: Double = 0 // chars/sec
    private(set) var estimatedRemainingTime: TimeInterval = 0
    var errorMessage: String?
    var showingJobSummary = false

    // MARK: - Computed Properties

    var progressPercentage: Double {
        guard let job = job else { return 0 }
        return job.progress
    }

    var completedCount: Int {
        job?.completedSegments ?? 0
    }

    var totalCount: Int {
        job?.segments.count ?? 0
    }

    var failedCount: Int {
        job?.failedSegments ?? 0
    }

    var statusText: String {
        if isGenerating {
            if let current = currentSegment {
                return "Processing segment \(current.order + 1) of \(totalCount)"
            }
            return "Generating..."
        } else if isPaused {
            return "Paused"
        } else if let job = job, job.status == .completed {
            return "Completed"
        } else if let job = job, job.status == .failed {
            return "Failed"
        } else {
            return "Ready"
        }
    }

    var remainingTimeText: String {
        guard estimatedRemainingTime > 0 else { return "Calculating..." }

        let minutes = Int(estimatedRemainingTime / 60)
        let seconds = Int(estimatedRemainingTime.truncatingRemainder(dividingBy: 60))

        if minutes > 60 {
            let hours = minutes / 60
            let mins = minutes % 60
            return "\(hours)h \(mins)m remaining"
        } else if minutes > 0 {
            return "\(minutes)m \(seconds)s remaining"
        } else {
            return "\(seconds)s remaining"
        }
    }

    var throughputText: String {
        guard throughput > 0 else { return "" }
        return String(format: "%.0f chars/sec", throughput)
    }

    // MARK: - Dependencies

    private let pipeline: GenerationPipeline
    private let logger = Logger.tts
    private nonisolated(unsafe) var observationTask: Task<Void, Never>?

    // MARK: - Initialization

    init(pipeline: GenerationPipeline? = nil) {
        self.pipeline = pipeline ?? GenerationPipeline.makeDefault()

        // Start observing pipeline changes
        startObservingPipeline()
    }

    nonisolated deinit {
        observationTask?.cancel()
    }

    private func startObservingPipeline() {
        observationTask = Task { @MainActor in
            var lastCompletedCount = 0
            
            while !Task.isCancelled {
                // Observe pipeline properties and sync them
                let pipelineJob = pipeline.currentJob
                self.throughput = pipeline.throughputCharsPerSecond
                self.estimatedRemainingTime = pipeline.estimatedRemainingSeconds

                // Update job reference - force new instance to ensure SwiftUI detects changes
                if let pipelineJob = pipelineJob {
                    let currentCompletedCount = pipelineJob.completedSegments
                    
                    // If completion count changed, log it for debugging
                    if currentCompletedCount != lastCompletedCount {
                        logger.debug("Progress update: \(currentCompletedCount) of \(pipelineJob.segments.count) segments completed (\(Int(pipelineJob.progress * 100))%)")
                        lastCompletedCount = currentCompletedCount
                    }
                    
                    // Always update the job to ensure UI reflects latest state
                    self.job = pipelineJob
                    
                    let index = pipeline.currentSegmentIndex
                    if index < pipelineJob.segments.count {
                        self.currentSegment = pipelineJob.segments[index]
                    }
                    updateGenerationState(pipelineJob)
                } else {
                    self.job = nil
                }

                // Poll at 120Hz (every ~8ms) for very smooth progress updates
                try? await Task.sleep(for: .milliseconds(8))
            }
        }
    }

    // MARK: - Job Control

    /// Start a new job
    func startJob(for book: Book, providerId: String, voiceId: String, settings: [String: String]) async {
        logger.info("Starting generation for book: \(book.title)")

        do {
            // Create job
            let job = try pipeline.createJob(
                for: book,
                providerId: providerId,
                voiceId: voiceId,
                settings: settings
            )

            self.job = job
            self.isGenerating = true
            self.isPaused = false
            self.errorMessage = nil

            // Start generation
            try await pipeline.startJob(job)

            // Generation complete
            self.isGenerating = false

            logger.info("Generation completed")
            
            // Post notification to refresh UI
            NotificationCenter.default.post(
                name: .bookAudioUpdated,
                object: nil,
                userInfo: ["bookId": book.id.value.uuidString]
            )

        } catch {
            logger.error("Generation failed: \(error.localizedDescription)")
            self.errorMessage = error.localizedDescription
            self.isGenerating = false
            
            // Post notification even on failure to update UI state
            NotificationCenter.default.post(
                name: .bookAudioUpdated,
                object: nil,
                userInfo: ["bookId": book.id.value.uuidString]
            )
        }
    }

    /// Continue a job from an earlier session instead of creating a new one
    func resumeJob(_ existingJob: SynthesisJob) async {
        self.job = existingJob
        await resumeJob()
    }

    /// Resume a paused job
    func resumeJob() async {
        guard let job = job else {
            errorMessage = "No job to resume"
            return
        }

        logger.info("Resuming job: \(job.id)")

        do {
            self.isGenerating = true
            self.isPaused = false
            self.errorMessage = nil

            try await pipeline.resumeJob(job)

            self.isGenerating = false

            logger.info("Job resumed and completed")
            
            // Post notification to refresh UI
            NotificationCenter.default.post(
                name: .bookAudioUpdated,
                object: nil,
                userInfo: ["bookId": job.bookId.value.uuidString]
            )

        } catch {
            logger.error("Resume failed: \(error.localizedDescription)")
            self.errorMessage = error.localizedDescription
            self.isGenerating = false
            
            // Post notification even on failure to update UI state
            NotificationCenter.default.post(
                name: .bookAudioUpdated,
                object: nil,
                userInfo: ["bookId": job.bookId.value.uuidString]
            )
        }
    }

    /// Pause the current job
    func pauseJob() async {
        logger.info("Pausing job")

        // Update UI state first to prevent flickering
        self.isGenerating = false
        self.isPaused = true

        do {
            try await pipeline.pauseJob()
            logger.info("Job paused successfully")
            
            // Post notification to refresh UI
            if let job = job {
                NotificationCenter.default.post(
                    name: .bookAudioUpdated,
                    object: nil,
                    userInfo: ["bookId": job.bookId.value.uuidString]
                )
            }

        } catch {
            logger.error("Pause failed: \(error.localizedDescription)")
            self.errorMessage = error.localizedDescription
            // Revert state on error
            self.isGenerating = false
            self.isPaused = true
        }
    }

    /// Cancel the current job
    func cancelJob() async {
        logger.info("Cancelling job")
        
        let bookId = job?.bookId

        do {
            try await pipeline.cancelJob()

            self.isGenerating = false
            self.isPaused = false
            self.job = nil

            logger.info("Job cancelled successfully")
            
            // Post notification to refresh UI
            if let bookId = bookId {
                NotificationCenter.default.post(
                    name: .bookAudioUpdated,
                    object: nil,
                    userInfo: ["bookId": bookId.value.uuidString]
                )
            }

        } catch {
            logger.error("Cancel failed: \(error.localizedDescription)")
            self.errorMessage = error.localizedDescription
        }
    }

    /// Retry a failed segment
    func retrySegment(_ segmentId: UUID) async {
        logger.info("Retrying segment: \(segmentId)")

        do {
            try await pipeline.retrySegment(segmentId)
            logger.info("Segment reset for retry")
        } catch {
            logger.error("Retry failed: \(error.localizedDescription)")
            self.errorMessage = error.localizedDescription
        }
    }

    /// Skip a failed segment
    func skipSegment(_ segmentId: UUID) async {
        logger.info("Skipping segment: \(segmentId)")

        do {
            try await pipeline.skipSegment(segmentId)
            logger.info("Segment skipped")
        } catch {
            logger.error("Skip failed: \(error.localizedDescription)")
            self.errorMessage = error.localizedDescription
        }
    }

    // MARK: - Private Helpers

    private func updateGenerationState(_ job: SynthesisJob?) {
        guard let job = job else {
            isGenerating = false
            isPaused = false
            return
        }

        // Don't override manual state if we're already paused
        // This prevents flickering when job updates come through
        if isPaused && job.status == .paused {
            return
        }

        switch job.status {
        case .running:
            isGenerating = true
            isPaused = false
        case .paused:
            isGenerating = false
            isPaused = true
        case .completed, .failed, .canceled:
            isGenerating = false
            isPaused = false
        case .draft, .ready:
            isGenerating = false
            isPaused = false
        }
    }

    // MARK: - Job Summary

    func loadJobSummary(for book: Book) async {
        let repository = SynthesisJobRepository.shared

        do {
            if let recentJob = try repository.getMostRecentJob(for: book.id) {
                self.job = recentJob
                self.showingJobSummary = true
            }
        } catch {
            logger.error("Failed to load job summary: \(error.localizedDescription)")
        }
    }

    func dismissJobSummary() {
        showingJobSummary = false
    }
}
