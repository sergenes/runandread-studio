//
//  AudioStitchingService.swift
//  Run&Read Studio
//
//  Merges individual audio segments into complete audiobook files.
//  Generates timestamped manifest for chapter/segment navigation.
//

import Foundation
import AVFoundation
import OSLog

/// Represents a merged audio segment with timing information
struct MergedSegment: Codable {
    let segmentId: UUID
    let startTime: TimeInterval
    let duration: TimeInterval
    let pageNumber: Int
    let text: String
}

/// Manifest for a merged audio file with chapter/segment timestamps
struct AudioManifest: Codable {
    let bookId: BookId
    let createdAt: Date
    let totalDuration: TimeInterval
    let segments: [MergedSegment]
    let format: String
    
    var chapters: [ChapterInfo] {
        // Group segments by page number to create chapters
        Dictionary(grouping: segments, by: { $0.pageNumber })
            .map { pageNumber, segments in
                ChapterInfo(
                    pageNumber: pageNumber,
                    startTime: segments.first?.startTime ?? 0,
                    duration: segments.reduce(0) { $0 + $1.duration }
                )
            }
            .sorted { $0.pageNumber < $1.pageNumber }
    }
    
    struct ChapterInfo: Codable {
        let pageNumber: Int
        let startTime: TimeInterval
        let duration: TimeInterval
    }
}

/// Service responsible for stitching audio segments into complete audiobook files
@MainActor
class AudioStitchingService {
    private let fileSystemManager: FileSystemManager
    private let logger = Logger.tts
    
    init(fileSystemManager: FileSystemManager = .shared) {
        self.fileSystemManager = fileSystemManager
    }
    
    /// Stitches all audio segments for a book into a single file
    /// - Parameters:
    ///   - bookId: The book identifier
    ///   - outputFormat: Desired output format (m4a or mp3)
    ///   - progressHandler: Called with progress updates (0.0 to 1.0)
    /// - Returns: URL of the merged audio file and the manifest
    func stitchBook(
        bookId: BookId,
        outputFormat: ExportAudioFormat = .m4a,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws -> (audioURL: URL, manifest: AudioManifest) {
        logger.info("Starting audio stitching for book: \(bookId.value)")

        // Load synthesis job to get segments
        let jobRepository = SynthesisJobRepository(fileSystemManager: fileSystemManager)
        guard let job = try? jobRepository.getMostRecentJob(for: bookId) else {
            throw AudioStitchingError.noJobFound
        }

        // Filter only completed segments
        let completedSegments = job.segments.filter { $0.status == SegmentStatus.done }
        guard !completedSegments.isEmpty else {
            throw AudioStitchingError.noCompletedSegments
        }

        // Sort segments by order
        let sortedSegments = completedSegments.sorted { $0.order < $1.order }

        // Create temporary composition
        let composition = AVMutableComposition()
        guard let audioTrack = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw AudioStitchingError.compositionFailed
        }

        var currentTime = CMTime.zero
        var manifestSegments: [MergedSegment] = []

        // Process each segment
        for (index, segment) in sortedSegments.enumerated() {
            guard let audioFilename = segment.audioAssetPath else {
                logger.warning("Segment \(segment.id.uuidString) has no audio file, skipping")
                continue
            }

            // Try to find the audio file in the temp job directory first, then in book's audio directory
            let segmentURL = fileSystemManager.audioSegmentPath(for: job.id, segmentId: segment.id)
            let fallbackURL = fileSystemManager.audioSegmentPath(bookId: bookId, filename: audioFilename)

            let actualURL: URL
            if FileManager.default.fileExists(atPath: segmentURL.path) {
                actualURL = segmentURL
            } else if FileManager.default.fileExists(atPath: fallbackURL.path) {
                actualURL = fallbackURL
            } else {
                logger.warning("Audio file not found at \(segmentURL.path) or \(fallbackURL.path)")
                continue
            }

            guard FileManager.default.fileExists(atPath: actualURL.path) else {
                logger.warning("Audio file not found: \(actualURL.path)")
                continue
            }

            // Load audio asset
            let asset = AVURLAsset(url: actualURL)
            guard let assetTrack = try? await asset.loadTracks(withMediaType: AVMediaType.audio).first else {
                logger.warning("Failed to load audio track from: \(actualURL.path)")
                continue
            }

            let duration: CMTime = try await asset.load(.duration)
            let timeRange = CMTimeRange(start: .zero, duration: duration)
            
            // Insert into composition
            try audioTrack.insertTimeRange(
                timeRange,
                of: assetTrack,
                at: currentTime
            )
            
            // Add to manifest
            manifestSegments.append(MergedSegment(
                segmentId: segment.id,
                startTime: currentTime.seconds,
                duration: duration.seconds,
                pageNumber: segment.pageNumber,
                text: segment.text
            ))
            
            currentTime = CMTimeAdd(currentTime, duration)
            
            // Report progress
            let progress = Double(index + 1) / Double(sortedSegments.count)
            progressHandler?(progress * 0.9) // Reserve last 10% for export
        }
        
        // Export merged audio
        let outputURL = fileSystemManager.mergedAudioPath(
            bookId: bookId,
            format: outputFormat.rawValue
        )
        
        try await exportComposition(
            composition,
            to: outputURL,
            format: outputFormat,
            progressHandler: { exportProgress in
                progressHandler?(0.9 + exportProgress * 0.1)
            }
        )
        
        // Create manifest
        let manifest = AudioManifest(
            bookId: bookId,
            createdAt: Date(),
            totalDuration: currentTime.seconds,
            segments: manifestSegments,
            format: outputFormat.rawValue
        )
        
        // Save manifest
        let manifestURL = fileSystemManager.audioManifestPath(bookId: bookId)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let manifestData = try encoder.encode(manifest)
        try manifestData.write(to: manifestURL)
        
        logger.info("Audio stitching completed: \(outputURL.path)")
        progressHandler?(1.0)
        
        return (outputURL, manifest)
    }
    
    /// Stitches segments into multiple parts for easier distribution
    /// - Parameters:
    ///   - bookId: The book identifier
    ///   - numberOfParts: How many parts to split into
    ///   - outputFormat: Desired output format
    ///   - progressHandler: Called with progress updates (0.0 to 1.0)
    /// - Returns: Array of part URLs with their manifests
    func stitchBookInParts(
        bookId: BookId,
        numberOfParts: Int,
        outputFormat: ExportAudioFormat = .m4a,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws -> [(audioURL: URL, manifest: AudioManifest, partNumber: Int)] {
        logger.info("Starting split audio stitching for book: \(bookId.value) into \(numberOfParts) parts")
        
        // Load synthesis job to get segments
        let jobRepository = SynthesisJobRepository(fileSystemManager: fileSystemManager)
        guard let job = try? jobRepository.getMostRecentJob(for: bookId) else {
            throw AudioStitchingError.noJobFound
        }
        
        // Filter and sort completed segments by page number
        let completedSegments = job.segments
            .filter { $0.status == SegmentStatus.done }
            .sorted { $0.pageNumber < $1.pageNumber }
        
        guard !completedSegments.isEmpty else {
            throw AudioStitchingError.noCompletedSegments
        }
        
        // Calculate pages per part using the specified algorithm
        let totalPages = Set(completedSegments.map { $0.pageNumber }).count
        let baseSize = totalPages / numberOfParts
        let remainder = totalPages % numberOfParts
        
        var pageSizes: [Int] = []
        for i in 0..<numberOfParts {
            // First 'remainder' parts get baseSize + 1, rest get baseSize
            pageSizes.append(baseSize + (i < remainder ? 1 : 0))
        }
        
        // Group segments by page
        let segmentsByPage = Dictionary(grouping: completedSegments, by: { $0.pageNumber })
        let sortedPages = segmentsByPage.keys.sorted()
        
        // Split pages into parts
        var results: [(audioURL: URL, manifest: AudioManifest, partNumber: Int)] = []
        var currentPageIndex = 0
        
        for (partIndex, pageCount) in pageSizes.enumerated() {
            let partNumber = partIndex + 1
            let endPageIndex = min(currentPageIndex + pageCount, sortedPages.count)
            let pagesInPart = Array(sortedPages[currentPageIndex..<endPageIndex])
            
            // Get all segments for these pages
            let segmentsInPart = pagesInPart.flatMap { page in
                segmentsByPage[page] ?? []
            }.sorted { $0.order < $1.order }
            
            // Stitch this part
            let (audioURL, manifest) = try await stitchSegments(
                segments: segmentsInPart,
                bookId: bookId,
                partNumber: partNumber,
                outputFormat: outputFormat,
                progressHandler: { partProgress in
                    let overallProgress = (Double(partIndex) + partProgress) / Double(numberOfParts)
                    progressHandler?(overallProgress)
                }
            )
            
            results.append((audioURL, manifest, partNumber))
            currentPageIndex = endPageIndex
        }
        
        logger.info("Split audio stitching completed: \(results.count) parts created")
        progressHandler?(1.0)
        
        return results
    }
    
    // MARK: - Private Helpers
    
    private func stitchSegments(
        segments: [SynthesisSegment],
        bookId: BookId,
        partNumber: Int,
        outputFormat: ExportAudioFormat,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws -> (audioURL: URL, manifest: AudioManifest) {
        // Get job ID from the first segment
        guard let firstSegment = segments.first else {
            throw AudioStitchingError.noCompletedSegments
        }
        let jobId = firstSegment.jobId

        let composition = AVMutableComposition()
        guard let audioTrack = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw AudioStitchingError.compositionFailed
        }

        var currentTime = CMTime.zero
        var manifestSegments: [MergedSegment] = []

        for (index, segment) in segments.enumerated() {
            guard let audioFilename = segment.audioAssetPath else { continue }

            // Try to find the audio file in the temp job directory first, then in book's audio directory
            let segmentURL = fileSystemManager.audioSegmentPath(for: jobId, segmentId: segment.id)
            let fallbackURL = fileSystemManager.audioSegmentPath(bookId: bookId, filename: audioFilename)

            let actualURL: URL
            if FileManager.default.fileExists(atPath: segmentURL.path) {
                actualURL = segmentURL
            } else if FileManager.default.fileExists(atPath: fallbackURL.path) {
                actualURL = fallbackURL
            } else {
                continue
            }

            let asset = AVURLAsset(url: actualURL)
            guard let assetTrack = try? await asset.loadTracks(withMediaType: AVMediaType.audio).first else { continue }

            let duration: CMTime = try await asset.load(.duration)
            let timeRange = CMTimeRange(start: .zero, duration: duration)
            
            try audioTrack.insertTimeRange(timeRange, of: assetTrack, at: currentTime)
            
            manifestSegments.append(MergedSegment(
                segmentId: segment.id,
                startTime: currentTime.seconds,
                duration: duration.seconds,
                pageNumber: segment.pageNumber,
                text: segment.text
            ))
            
            currentTime = CMTimeAdd(currentTime, duration)
            
            let progress = Double(index + 1) / Double(segments.count)
            progressHandler?(progress * 0.9)
        }
        
        // Export with part number in filename
        let outputURL = fileSystemManager.mergedAudioPath(
            bookId: bookId,
            format: outputFormat.rawValue,
            partNumber: partNumber
        )
        
        try await exportComposition(
            composition,
            to: outputURL,
            format: outputFormat,
            progressHandler: { exportProgress in
                progressHandler?(0.9 + exportProgress * 0.1)
            }
        )
        
        let manifest = AudioManifest(
            bookId: bookId,
            createdAt: Date(),
            totalDuration: currentTime.seconds,
            segments: manifestSegments,
            format: outputFormat.rawValue
        )
        
        return (outputURL, manifest)
    }
    
    private func exportComposition(
        _ composition: AVMutableComposition,
        to outputURL: URL,
        format: ExportAudioFormat,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws {
        // Remove existing file if present
        try? FileManager.default.removeItem(at: outputURL)
        
        guard let exportSession = AVAssetExportSession(
            asset: composition,
            presetName: AVAssetExportPresetAppleM4A
        ) else {
            throw AudioStitchingError.exportFailed
        }
        
        exportSession.outputURL = outputURL
        exportSession.outputFileType = format == .mp3 ? .mp3 : .m4a
        
        // Monitor progress
        let timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            progressHandler?(Double(exportSession.progress))
        }
        
        await exportSession.export()
        timer.invalidate()
        
        guard exportSession.status == .completed else {
            if let error = exportSession.error {
                throw AudioStitchingError.exportFailed
            }
            throw AudioStitchingError.exportFailed
        }
    }
}

// MARK: - Supporting Types

enum AudioStitchingError: LocalizedError {
    case noJobFound
    case noCompletedSegments
    case compositionFailed
    case exportFailed
    
    var errorDescription: String? {
        switch self {
        case .noJobFound:
            return "No synthesis job found for this book"
        case .noCompletedSegments:
            return "No completed audio segments to stitch"
        case .compositionFailed:
            return "Failed to create audio composition"
        case .exportFailed:
            return "Failed to export merged audio"
        }
    }
}
