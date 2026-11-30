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
    // What the file was stitched from. Missing in manifests written by older builds.
    var jobId: UUID? = nil
    var sourceSegmentCount: Int? = nil
    var partNumber: Int? = nil
    var totalParts: Int? = nil
    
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

/// Rules for reusing a previously stitched file
enum StitchCachePolicy {
    /// File name stem of one part. It carries the job and the part count, so
    /// part 1 of 10 can never be served as part 1 of 3, or for another job.
    static func partFileStem(jobId: UUID, partNumber: Int, totalParts: Int) -> String {
        "audiobook_\(jobId.uuidString.prefix(8))_part\(partNumber)of\(totalParts)"
    }

    /// True for a part file (audio or sidecar) of the given job and split
    static func isPartFile(_ fileName: String, ofJob jobId: UUID, totalParts: Int) -> Bool {
        fileName.hasPrefix("audiobook_\(jobId.uuidString.prefix(8))_part")
            && fileName.contains("of\(totalParts).")
    }

    /// A cached file is reusable only when it was stitched from the same job
    /// and the same number of segments, and for parts, the same split.
    static func isValid(
        manifest: AudioManifest,
        jobId: UUID,
        segmentCount: Int,
        partNumber: Int? = nil,
        totalParts: Int? = nil
    ) -> Bool {
        guard manifest.segments.count == segmentCount else { return false }

        guard let cachedJobId = manifest.jobId else {
            // Manifest from an older build: only whole-book files can be trusted,
            // and only on a matching segment count.
            return partNumber == nil
        }

        return cachedJobId == jobId
            && manifest.sourceSegmentCount == segmentCount
            && manifest.partNumber == partNumber
            && manifest.totalParts == totalParts
    }
}

/// Service responsible for stitching audio segments into complete audiobook files
///
/// Performance optimization: Stitched audio files are cached in the book's merged/ directory.
/// The cache is automatically used if the requested format file already exists.
/// Each cached file has a sidecar manifest recording the job and segment count it
/// was stitched from. The cache is reused only when both still match (see StitchCachePolicy).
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

        let job = try loadJob(for: bookId)
        let segments = completedSegments(of: job).sorted { $0.order < $1.order }
        guard !segments.isEmpty else {
            throw AudioStitchingError.noCompletedSegments
        }

        let outputURL = fileSystemManager.mergedAudioPath(
            bookId: bookId,
            format: outputFormat.rawValue
        )
        // The player reads this one. It always describes the most recent stitch.
        let playerManifestURL = fileSystemManager.audioManifestPath(bookId: bookId)

        if let cached = cachedManifest(for: outputURL, legacyManifestURL: playerManifestURL, format: outputFormat),
           StitchCachePolicy.isValid(manifest: cached, jobId: job.id, segmentCount: segments.count) {
            logger.info("Using cached merged audio file: \(outputURL.path)")
            progressHandler?(1.0)
            return (outputURL, cached)
        }

        let manifest = try await render(
            segments: segments,
            job: job,
            bookId: bookId,
            to: outputURL,
            outputFormat: outputFormat,
            partNumber: nil,
            totalParts: nil,
            progressHandler: progressHandler
        )

        try save(manifest, to: playerManifestURL)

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

        guard numberOfParts > 0 else {
            throw AudioStitchingError.exportFailed
        }

        let job = try loadJob(for: bookId)

        // Filter and sort completed segments by page number
        let completedSegments = completedSegments(of: job)
            .sorted { $0.pageNumber < $1.pageNumber }

        guard !completedSegments.isEmpty else {
            throw AudioStitchingError.noCompletedSegments
        }

        // Each split is a full copy of the audio, so keep only the requested one
        removeStalePartFiles(bookId: bookId, keepingJob: job.id, totalParts: numberOfParts)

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
            currentPageIndex = endPageIndex

            // Get all segments for these pages
            let segmentsInPart = pagesInPart.flatMap { page in
                segmentsByPage[page] ?? []
            }.sorted { $0.order < $1.order }

            // More parts requested than there are pages
            guard !segmentsInPart.isEmpty else { continue }

            // Stitch this part
            let (audioURL, manifest) = try await stitchPart(
                segments: segmentsInPart,
                job: job,
                bookId: bookId,
                partNumber: partNumber,
                totalParts: numberOfParts,
                outputFormat: outputFormat,
                progressHandler: { partProgress in
                    let overallProgress = (Double(partIndex) + partProgress) / Double(numberOfParts)
                    progressHandler?(overallProgress)
                }
            )

            results.append((audioURL, manifest, partNumber))
        }

        logger.info("Split audio stitching completed: \(results.count) parts created")
        progressHandler?(1.0)

        return results
    }

    // MARK: - Private Helpers

    private func loadJob(for bookId: BookId) throws -> SynthesisJob {
        let jobRepository = SynthesisJobRepository(fileSystemManager: fileSystemManager)
        guard let job = try? jobRepository.getMostRecentJob(for: bookId) else {
            throw AudioStitchingError.noJobFound
        }
        return job
    }

    private func completedSegments(of job: SynthesisJob) -> [SynthesisSegment] {
        job.segments.filter { $0.status == SegmentStatus.done }
    }

    // MARK: Cache

    /// Sidecar manifest stored next to a stitched file, used to validate the cache
    private func sidecarManifestURL(for audioURL: URL) -> URL {
        audioURL.appendingPathExtension("manifest.json")
    }

    /// Manifest describing an existing stitched file, or nil when there is no usable cache
    private func cachedManifest(
        for audioURL: URL,
        legacyManifestURL: URL? = nil,
        format: ExportAudioFormat
    ) -> AudioManifest? {
        guard FileManager.default.fileExists(atPath: audioURL.path) else { return nil }

        if let manifest = loadManifest(at: sidecarManifestURL(for: audioURL)) {
            return manifest
        }

        // Files stitched by older builds have no sidecar. The shared manifest
        // describes them only if it was written for the same format.
        if let legacyManifestURL,
           let manifest = loadManifest(at: legacyManifestURL),
           manifest.format == format.rawValue {
            return manifest
        }

        return nil
    }

    private func loadManifest(at url: URL) -> AudioManifest? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(AudioManifest.self, from: data)
    }

    private func save(_ manifest: AudioManifest, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(manifest).write(to: url, options: .atomic)
    }

    private func removeStalePartFiles(bookId: BookId, keepingJob jobId: UUID, totalParts: Int) {
        let mergedDir = fileSystemManager.audioManifestPath(bookId: bookId).deletingLastPathComponent()
        let files = (try? FileManager.default.contentsOfDirectory(atPath: mergedDir.path)) ?? []

        // Whole-book files are named "audiobook.<ext>", every part file starts with "audiobook_"
        for file in files where file.hasPrefix("audiobook_")
            && !StitchCachePolicy.isPartFile(file, ofJob: jobId, totalParts: totalParts) {
            try? FileManager.default.removeItem(at: mergedDir.appendingPathComponent(file))
        }
    }

    // MARK: Assets

    private func createAudioAsset(url: URL) -> AVURLAsset {
        // Precise timing matters: segment durations become the transcript timestamps
        var options: [String: Any] = [AVURLAssetPreferPreciseDurationAndTimingKey: true]

        // Some cloud providers return MP3/OPUS/etc, and older builds saved those bytes under a `.m4a` filename.
        // Hint AVFoundation with a sniffed MIME type so it can parse the file reliably.
        if let mimeType = sniffMimeType(for: url) {
            options["AVURLAssetOutOfBandMIMETypeKey"] = mimeType
        }
        return AVURLAsset(url: url, options: options)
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

    // MARK: Stitching

    private func stitchPart(
        segments: [SynthesisSegment],
        job: SynthesisJob,
        bookId: BookId,
        partNumber: Int,
        totalParts: Int,
        outputFormat: ExportAudioFormat,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws -> (audioURL: URL, manifest: AudioManifest) {
        let outputURL = fileSystemManager.mergedPartPath(
            bookId: bookId,
            stem: StitchCachePolicy.partFileStem(jobId: job.id, partNumber: partNumber, totalParts: totalParts),
            fileExtension: outputFormat.rawValue
        )

        if let cached = cachedManifest(for: outputURL, format: outputFormat),
           StitchCachePolicy.isValid(
               manifest: cached,
               jobId: job.id,
               segmentCount: segments.count,
               partNumber: partNumber,
               totalParts: totalParts
           ) {
            logger.info("Using cached merged audio file for part \(partNumber): \(outputURL.path)")
            progressHandler?(1.0)
            return (outputURL, cached)
        }

        let manifest = try await render(
            segments: segments,
            job: job,
            bookId: bookId,
            to: outputURL,
            outputFormat: outputFormat,
            partNumber: partNumber,
            totalParts: totalParts,
            progressHandler: progressHandler
        )

        return (outputURL, manifest)
    }

    /// Concatenates the segments into `outputURL` and stores the sidecar manifest.
    /// Fails instead of producing audio with silent gaps when a segment file is gone.
    private func render(
        segments: [SynthesisSegment],
        job: SynthesisJob,
        bookId: BookId,
        to outputURL: URL,
        outputFormat: ExportAudioFormat,
        partNumber: Int?,
        totalParts: Int?,
        progressHandler: ((Double) -> Void)?
    ) async throws -> AudioManifest {
        let composition = AVMutableComposition()
        guard let audioTrack = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw AudioStitchingError.compositionFailed
        }

        var currentTime = CMTime.zero
        var manifestSegments: [MergedSegment] = []
        var missingCount = 0

        for (index, segment) in segments.enumerated() {
            guard let audioFilename = segment.audioAssetPath,
                  let audioURL = fileSystemManager.existingSegmentAudioURL(
                      bookId: bookId,
                      jobId: job.id,
                      filename: audioFilename
                  ) else {
                logger.warning("Audio file missing for segment \(segment.id.uuidString)")
                missingCount += 1
                continue
            }

            let asset = createAudioAsset(url: audioURL)
            guard let assetTrack = try? await asset.loadTracks(withMediaType: AVMediaType.audio).first else {
                logger.warning("Failed to load audio track from: \(audioURL.path)")
                missingCount += 1
                continue
            }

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

            // Report progress
            let progress = Double(index + 1) / Double(segments.count)
            progressHandler?(progress * 0.05) // Metadata stitching is fast, give it 5%
        }

        guard missingCount == 0 else {
            throw AudioStitchingError.missingSegmentAudio(missing: missingCount, total: segments.count)
        }

        // A file without its sidecar is never treated as a valid cache
        let sidecarURL = sidecarManifestURL(for: outputURL)
        try? FileManager.default.removeItem(at: sidecarURL)

        do {
            try await exportComposition(
                composition,
                to: outputURL,
                format: outputFormat,
                progressHandler: { exportProgress in
                    progressHandler?(0.05 + exportProgress * 0.95) // Audio processing is 95%
                }
            )
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            throw error
        }

        let manifest = AudioManifest(
            bookId: bookId,
            createdAt: Date(),
            totalDuration: currentTime.seconds,
            segments: manifestSegments,
            format: outputFormat.rawValue,
            jobId: job.id,
            sourceSegmentCount: segments.count,
            partNumber: partNumber,
            totalParts: totalParts
        )

        try save(manifest, to: sidecarURL)

        return manifest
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
            // Not "audiobook.m4a": that name is the cached M4A export
            actualOutputURL = outputURL.deletingPathExtension().appendingPathExtension("tmp.m4a")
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

        guard writer.startWriting(), reader.startReading() else {
            logger.error("Failed to start export: \(String(describing: writer.error ?? reader.error))")
            throw AudioStitchingError.exportFailed
        }
        writer.startSession(atSourceTime: .zero)

        // Process audio samples
        let duration = composition.duration.seconds
        var lastProgressUpdate: TimeInterval = 0
        
        // Every path that ends the transfer resumes the continuation exactly once.
        // After markAsFinished the block is not invoked again.
        let succeeded: Bool = await withCheckedContinuation { continuation in
            writerInput.requestMediaDataWhenReady(on: DispatchQueue(label: "audio.processing")) {
                while writerInput.isReadyForMoreMediaData {
                    guard let sampleBuffer = readerOutput.copyNextSampleBuffer() else {
                        // End of input, or the reader stopped early
                        writerInput.markAsFinished()
                        if reader.status == .completed {
                            Task { @MainActor in
                                if format == .mp3 {
                                    progressHandler?(0.6)
                                } else {
                                    progressHandler?(1.0)
                                }
                            }
                            writer.finishWriting {
                                continuation.resume(returning: writer.status == .completed)
                            }
                        } else {
                            if let error = reader.error {
                                self.logger.error("Reader failed: \(error.localizedDescription)")
                            }
                            writer.cancelWriting()
                            continuation.resume(returning: false)
                        }
                        return
                    }

                    guard writerInput.append(sampleBuffer) else {
                        // The writer failed (a full disk, for example) and will not ask for more data
                        reader.cancelReading()
                        writerInput.markAsFinished()
                        writer.cancelWriting()
                        continuation.resume(returning: false)
                        return
                    }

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
                }
            }
        }

        guard succeeded else {
            if let error = writer.error {
                logger.error("Writer failed: \(error.localizedDescription)")
            }
            try? FileManager.default.removeItem(at: actualOutputURL)
            throw AudioStitchingError.exportFailed
        }

        // If MP3 was requested, convert the M4A to MP3
        if format == .mp3 {
            // Clean up the temporary M4A file whether or not the conversion succeeds
            defer { try? FileManager.default.removeItem(at: actualOutputURL) }
            try await convertToMP3(from: actualOutputURL, to: outputURL, progressHandler: { progress in
                // Relate conversion progress (0.6 to 1.0 range)
                // WAV: 0.6 to 0.75 (15%)
                // MP3: 0.75 to 1.0 (25%)
                progressHandler?(0.6 + (progress * 0.4))
            })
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
        
        guard writer.startWriting(), reader.startReading() else {
            logger.error("Failed to start WAV conversion: \(String(describing: writer.error ?? reader.error))")
            throw AudioStitchingError.exportFailed
        }
        writer.startSession(atSourceTime: .zero)
        
        // Process audio samples
        var lastProgressUpdate: TimeInterval = 0
        
        // Same termination rules as in exportComposition
        let succeeded: Bool = await withCheckedContinuation { continuation in
            writerInput.requestMediaDataWhenReady(on: DispatchQueue(label: "wav.conversion")) {
                while writerInput.isReadyForMoreMediaData {
                    guard let sampleBuffer = readerOutput.copyNextSampleBuffer() else {
                        writerInput.markAsFinished()
                        if reader.status == .completed {
                            Task { @MainActor in
                                progressHandler?(1.0) // Finished WAV conversion
                            }
                            writer.finishWriting {
                                continuation.resume(returning: writer.status == .completed)
                            }
                        } else {
                            writer.cancelWriting()
                            continuation.resume(returning: false)
                        }
                        return
                    }

                    guard writerInput.append(sampleBuffer) else {
                        reader.cancelReading()
                        writerInput.markAsFinished()
                        writer.cancelWriting()
                        continuation.resume(returning: false)
                        return
                    }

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
                }
            }
        }
        
        guard succeeded else {
            logger.error("WAV conversion failed: \(String(describing: writer.error ?? reader.error))")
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
    case missingSegmentAudio(missing: Int, total: Int)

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
        case .missingSegmentAudio(let missing, let total):
            return "Audio for \(missing) of \(total) segments is missing or unreadable. Resume or regenerate the audiobook, then export again."
        }
    }
}
