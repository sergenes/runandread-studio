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
///
/// Performance optimization: Stitched audio files are cached in the book's merged/ directory.
/// The cache is automatically used if the requested format file already exists.
/// Cache is invalidated when:
/// - User regenerates the audiobook (deletes merged/ directory)
/// - Audio segments are modified or re-generated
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
        
        // Check if we already have a cached file in the requested format
        let outputURL = fileSystemManager.mergedAudioPath(
            bookId: bookId,
            format: outputFormat.rawValue
        )
        
        // If the file exists and manifest exists, return cached version
        let manifestURL = fileSystemManager.audioManifestPath(bookId: bookId)
        if FileManager.default.fileExists(atPath: outputURL.path),
           FileManager.default.fileExists(atPath: manifestURL.path) {
            logger.info("Using cached merged audio file: \(outputURL.path)")
            
            // Load existing manifest
            do {
                let manifestData = try Data(contentsOf: manifestURL)
                let manifest = try JSONDecoder().decode(AudioManifest.self, from: manifestData)
                progressHandler?(1.0)
                return (outputURL, manifest)
            } catch {
                logger.warning("Failed to load manifest, will regenerate: \(error.localizedDescription)")
                // Fall through to regenerate
            }
        }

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

            // Try to find the audio file in the temp job directory first, then in book's audio directory.
            // Note: for cloud providers the extension can vary (mp3/aac/opus/flac), so use the saved filename.
            let jobURL = fileSystemManager.jobAudioFilePath(for: job.id, filename: audioFilename)
            let bookURL = fileSystemManager.audioSegmentPath(bookId: bookId, filename: audioFilename)

            let actualURL: URL
            if FileManager.default.fileExists(atPath: jobURL.path) {
                actualURL = jobURL
            } else if FileManager.default.fileExists(atPath: bookURL.path) {
                actualURL = bookURL
            } else {
                logger.warning("Audio file not found at \(jobURL.path) or \(bookURL.path)")
                continue
            }

            guard FileManager.default.fileExists(atPath: actualURL.path) else {
                logger.warning("Audio file not found: \(actualURL.path)")
                continue
            }

            // Load audio asset
            let asset = createAudioAsset(url: actualURL)
            guard let assetTrack = try? await asset.loadTracks(withMediaType: AVMediaType.audio).first else {
                logger.warning("Failed to load audio track from: \(actualURL.path)")
                continue
            }

            // Log format information for first segment
            if index == 0 {
                let formatDescriptions = try? await assetTrack.load(.formatDescriptions)
                logger.info("First segment format: \(actualURL.lastPathComponent)")
                if let mimeType = sniffMimeType(for: actualURL) {
                    logger.info("First segment sniffed MIME type: \(mimeType)")
                }
                logger.info("Format descriptions: \(String(describing: formatDescriptions))")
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
            progressHandler?(progress * 0.05) // Metadata stitching is fast, give it 5%
        }
        
        // Export merged audio (reuse outputURL from cache check above)
        
        try await exportComposition(
            composition,
            to: outputURL,
            format: outputFormat,
            progressHandler: { exportProgress in
                progressHandler?(0.05 + exportProgress * 0.95) // Audio processing is 95%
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
        
        // Save manifest (reuse manifestURL from cache check above)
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
    
    private func createAudioAsset(url: URL) -> AVURLAsset {
        // Some cloud providers return MP3/OPUS/etc, and older builds saved those bytes under a `.m4a` filename.
        // Hint AVFoundation with a sniffed MIME type so it can parse the file reliably.
        if let mimeType = sniffMimeType(for: url) {
            return AVURLAsset(url: url, options: ["AVURLAssetOutOfBandMIMETypeKey": mimeType])
        }
        return AVURLAsset(url: url)
    }

    private func sniffMimeType(for url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        let header: Data
        do {
            guard let data = try handle.read(upToCount: 12), !data.isEmpty else { return nil }
            header = data
        } catch {
            return nil
        }

        if header.count >= 3, header.starts(with: [0x49, 0x44, 0x33]) { // "ID3"
            return "audio/mpeg"
        }
        if header.count >= 4, header.starts(with: [0x4F, 0x67, 0x67, 0x53]) { // "OggS"
            return "audio/ogg"
        }
        if header.count >= 4, header.starts(with: [0x66, 0x4C, 0x61, 0x43]) { // "fLaC"
            return "audio/flac"
        }
        if header.count >= 8,
           header[4] == 0x66, header[5] == 0x74, header[6] == 0x79, header[7] == 0x70 { // "ftyp"
            return "audio/mp4"
        }
        if header.count >= 2, header[0] == 0xFF, (header[1] & 0xE0) == 0xE0 {
            // MP3/AAC sync word. Treat as MP3 for our current provider set.
            return "audio/mpeg"
        }

        return nil
    }

    private func stitchSegments(
        segments: [SynthesisSegment],
        bookId: BookId,
        partNumber: Int,
        outputFormat: ExportAudioFormat,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws -> (audioURL: URL, manifest: AudioManifest) {
        // Check if we already have a cached file for this part
        let outputURL = fileSystemManager.mergedAudioPath(
            bookId: bookId,
            format: outputFormat.rawValue,
            partNumber: partNumber
        )
        
        if FileManager.default.fileExists(atPath: outputURL.path) {
            logger.info("Using cached merged audio file for part \(partNumber): \(outputURL.path)")
            
            // Create a manifest from the segments (lightweight operation)
            var runningTime: TimeInterval = 0
            let mergedSegments = segments.map { segment -> MergedSegment in
                let segmentStart = runningTime
                let segmentDuration = segment.audioDurationSeconds ?? 0
                runningTime += segmentDuration
                
                return MergedSegment(
                    segmentId: segment.id,
                    startTime: segmentStart,
                    duration: segmentDuration,
                    pageNumber: segment.pageNumber,
                    text: segment.text
                )
            }
            
            let manifest = AudioManifest(
                bookId: bookId,
                createdAt: Date(),
                totalDuration: runningTime,
                segments: mergedSegments,
                format: outputFormat.rawValue
            )
            
            progressHandler?(1.0)
            return (outputURL, manifest)
        }
        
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

            // Try to find the audio file in the temp job directory first, then in book's audio directory.
            let jobURL = fileSystemManager.jobAudioFilePath(for: jobId, filename: audioFilename)
            let bookURL = fileSystemManager.audioSegmentPath(bookId: bookId, filename: audioFilename)

            let actualURL: URL
            if FileManager.default.fileExists(atPath: jobURL.path) {
                actualURL = jobURL
            } else if FileManager.default.fileExists(atPath: bookURL.path) {
                actualURL = bookURL
            } else {
                continue
            }

            let asset = createAudioAsset(url: actualURL)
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
            progressHandler?(progress * 0.05)
        }
        
        // Export with part number in filename (reuse outputURL from cache check above)
        
        try await exportComposition(
            composition,
            to: outputURL,
            format: outputFormat,
            progressHandler: { exportProgress in
                progressHandler?(0.05 + exportProgress * 0.95)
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

        // For MP3 format, export to temporary M4A first
        let actualOutputURL: URL
        if format == .mp3 {
            actualOutputURL = outputURL.deletingPathExtension().appendingPathExtension("m4a")
            try? FileManager.default.removeItem(at: actualOutputURL)
        } else {
            actualOutputURL = outputURL
        }

        // Use AVAssetReader/AVAssetWriter for more reliable export
        logger.info("Exporting composition using AVAssetWriter")

        guard let reader = try? AVAssetReader(asset: composition) else {
            logger.error("Failed to create AVAssetReader")
            throw AudioStitchingError.exportFailed
        }

        let audioTracks = composition.tracks(withMediaType: .audio)
        guard let audioTrack = audioTracks.first else {
            logger.error("No audio track in composition")
            throw AudioStitchingError.exportFailed
        }

        // Configure reader to output uncompressed LPCM audio
        let readerOutputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]

        let readerOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: readerOutputSettings)
        reader.add(readerOutput)

        // Configure audio output settings for AAC
        let writerOutputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitRateKey: 128000
        ]

        guard let writer = try? AVAssetWriter(outputURL: actualOutputURL, fileType: .m4a) else {
            logger.error("Failed to create AVAssetWriter")
            throw AudioStitchingError.exportFailed
        }

        let writerInput = AVAssetWriterInput(mediaType: .audio, outputSettings: writerOutputSettings)
        writerInput.expectsMediaDataInRealTime = false
        writer.add(writerInput)

        writer.startWriting()
        reader.startReading()
        writer.startSession(atSourceTime: .zero)

        // Process audio samples
        let duration = composition.duration.seconds
        var lastProgressUpdate: TimeInterval = 0
        
        await withCheckedContinuation { continuation in
            writerInput.requestMediaDataWhenReady(on: DispatchQueue(label: "audio.processing")) {
                while writerInput.isReadyForMoreMediaData {
                    if let sampleBuffer = readerOutput.copyNextSampleBuffer() {
                        writerInput.append(sampleBuffer)
                        
                        // Update progress (throttle updates to avoid overwhelming the main thread)
                        if duration > 0 {
                            let presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                            let currentTime = presentationTime.seconds
                            
                            // Only update progress every 0.5 seconds to reduce overhead
                            if currentTime - lastProgressUpdate >= 0.5 || currentTime >= duration - 0.1 {
                                lastProgressUpdate = currentTime
                                let progress = min(currentTime / duration, 1.0)
                                
                                // Dispatch progress updates asynchronously to avoid blocking
                                Task { @MainActor in
                                    if format == .mp3 {
                                        progressHandler?(progress * 0.6) // AAC export is 60% of MP3 export process
                                    } else {
                                        progressHandler?(progress)
                                    }
                                }
                            }
                        }
                    } else {
                        writerInput.markAsFinished()
                        Task { @MainActor in
                            if format == .mp3 {
                                progressHandler?(0.6)
                            } else {
                                progressHandler?(1.0)
                            }
                        }
                        break
                    }
                }

                if reader.status == .completed {
                    writer.finishWriting {
                        continuation.resume()
                    }
                } else if reader.status == .failed {
                    if let error = reader.error {
                        self.logger.error("Reader failed: \(error.localizedDescription)")
                    }
                    writer.cancelWriting()
                    continuation.resume()
                }
            }
        }

        guard writer.status == .completed else {
            if let error = writer.error {
                logger.error("Writer failed: \(error.localizedDescription)")
            }
            throw AudioStitchingError.exportFailed
        }

        // If MP3 was requested, convert the M4A to MP3
        if format == .mp3 {
            try await convertToMP3(from: actualOutputURL, to: outputURL, progressHandler: { progress in
                // Relate conversion progress (0.6 to 1.0 range)
                // WAV: 0.6 to 0.75 (15%)
                // MP3: 0.75 to 1.0 (25%)
                progressHandler?(0.6 + (progress * 0.4))
            })
            // Clean up temporary M4A file
            try? FileManager.default.removeItem(at: actualOutputURL)
        }

        progressHandler?(1.0)
    }

    private func convertToMP3(from sourceURL: URL, to destinationURL: URL, progressHandler: ((Double) -> Void)? = nil) async throws {
        logger.info("Converting M4A to MP3: \(sourceURL.path) -> \(destinationURL.path)")

        // Remove destination if it exists
        try? FileManager.default.removeItem(at: destinationURL)

        // First, convert M4A to WAV (LPCM) as LAME requires WAV input
        let tempWAV = destinationURL.deletingPathExtension().appendingPathExtension("temp.wav")
        try? FileManager.default.removeItem(at: tempWAV)
        
        logger.info("Converting M4A to WAV for LAME encoding")
        try await convertToWAV(from: sourceURL, to: tempWAV, progressHandler: { progress in
            // Dispatch to MainActor to avoid blocking
            Task { @MainActor in
                progressHandler?(progress * 0.375) // 0.375 * 0.4 = 0.15 (15% of total export process)
            }
        })

        // Use LAME to encode WAV to MP3
        // Using quality 5 (medium) instead of 2 (near-best) for faster encoding
        // 128kbps is sufficient for audiobooks (voice content)
        let lameEncoder = LAMEEncoder()
        do {
            try await lameEncoder.encode(
                sourceURL: tempWAV,
                destinationURL: destinationURL,
                bitrate: 128,  // Reduced from 192 for faster encoding
                quality: 5,    // Changed from 2 (near-best) to 5 (standard) for 2-3x faster encoding
                progressHandler: { progress in
                    // Dispatch to MainActor to avoid blocking
                    Task { @MainActor in
                        progressHandler?(0.375 + progress * 0.625) // 0.625 * 0.4 = 0.25 (25% of total export process)
                    }
                }
            )
            
            // Clean up temp WAV file
            try? FileManager.default.removeItem(at: tempWAV)
            
            logger.info("MP3 conversion completed successfully")
        } catch {
            // Clean up temp file on error
            try? FileManager.default.removeItem(at: tempWAV)
            logger.error("LAME encoding failed: \(error.localizedDescription)")
            throw AudioStitchingError.exportFailed
        }
    }
    
    private func convertToWAV(from sourceURL: URL, to destinationURL: URL, progressHandler: ((Double) -> Void)? = nil) async throws {
        let asset = AVURLAsset(url: sourceURL)
        
        // Load duration to track progress
        let duration = try? await asset.load(.duration)
        let durationSeconds = duration?.seconds ?? 0
        
        guard let reader = try? AVAssetReader(asset: asset) else {
            logger.error("Failed to create AVAssetReader for WAV conversion")
            throw AudioStitchingError.exportFailed
        }
        
        let audioTracks = asset.tracks(withMediaType: .audio)
        guard let audioTrack = audioTracks.first else {
            logger.error("No audio track found for WAV conversion")
            throw AudioStitchingError.exportFailed
        }
        
        // Configure reader to output uncompressed LPCM audio
        let readerOutputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsNonInterleaved: false,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 2
        ]
        
        let readerOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: readerOutputSettings)
        reader.add(readerOutput)
        
        // Create WAV file writer
        guard let writer = try? AVAssetWriter(outputURL: destinationURL, fileType: .wav) else {
            logger.error("Failed to create AVAssetWriter for WAV conversion")
            throw AudioStitchingError.exportFailed
        }
        
        let writerInput = AVAssetWriterInput(mediaType: .audio, outputSettings: readerOutputSettings)
        writerInput.expectsMediaDataInRealTime = false
        writer.add(writerInput)
        
        writer.startWriting()
        reader.startReading()
        writer.startSession(atSourceTime: .zero)
        
        // Process audio samples
        var lastProgressUpdate: TimeInterval = 0
        
        await withCheckedContinuation { continuation in
            writerInput.requestMediaDataWhenReady(on: DispatchQueue(label: "wav.conversion")) {
                while writerInput.isReadyForMoreMediaData {
                    if let sampleBuffer = readerOutput.copyNextSampleBuffer() {
                        writerInput.append(sampleBuffer)
                        
                        // Update progress (throttled to every 0.5 seconds to reduce overhead)
                        if durationSeconds > 0 {
                            let presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                            let currentTime = presentationTime.seconds
                            
                            if currentTime - lastProgressUpdate >= 0.5 || currentTime >= durationSeconds - 0.1 {
                                lastProgressUpdate = currentTime
                                let progress = min(currentTime / durationSeconds, 1.0)
                                
                                // Dispatch progress updates asynchronously to avoid blocking
                                Task { @MainActor in
                                    progressHandler?(progress * 0.95) // First 95% is WAV conversion
                                }
                            }
                        }
                    } else {
                        writerInput.markAsFinished()
                        Task { @MainActor in
                            progressHandler?(1.0) // Finished WAV conversion
                        }
                        break
                    }
                }
                
                if reader.status == .completed {
                    writer.finishWriting {
                        continuation.resume()
                    }
                } else if reader.status == .failed {
                    writer.cancelWriting()
                    continuation.resume()
                }
            }
        }
        
        guard writer.status == .completed else {
            logger.error("WAV conversion failed")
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
