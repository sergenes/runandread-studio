//
//  ExportService.swift
//  Run&Read Studio
//
//  Handles exporting audiobooks to various formats
//

import Foundation
import ZIPFoundation
import OSLog

class ExportService {
    private let fileSystemManager: FileSystemManager
    private let bookRepository: BookRepository
    private let stitchingService: AudioStitchingService
    private let logger = Logger.export

    init(
        fileSystemManager: FileSystemManager = .shared,
        bookRepository: BookRepository = BookRepository()
    ) {
        self.fileSystemManager = fileSystemManager
        self.bookRepository = bookRepository
        self.stitchingService = AudioStitchingService(fileSystemManager: fileSystemManager)
    }
    
    /// Exports an audiobook in the specified format
    func exportBook(
        _ job: ExportJob,
        to destinationURL: URL,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws -> [URL] {
        logger.info("Starting export job: \(job.id.uuidString)")
        
        switch job.format {
        case .audio:
            return try await exportAsAudio(job, to: destinationURL, progressHandler: progressHandler)
        case .randr:
            return try await exportAsRANDR(job, to: destinationURL, progressHandler: progressHandler)
        }
    }
    
    // MARK: - Audio Export
    
    private func exportAsAudio(
        _ job: ExportJob,
        to destinationURL: URL,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws -> [URL] {
        logger.info("Exporting as audio format: \(job.audioFormat.rawValue)")
        
        var audioURLs: [(URL, AudioManifest, Int)]
        
        if job.numberOfParts > 1 {
            // Export in multiple parts
            audioURLs = try await stitchingService.stitchBookInParts(
                bookId: job.bookId,
                numberOfParts: job.numberOfParts,
                outputFormat: job.audioFormat,
                progressHandler: { progress in
                    progressHandler?(progress * 0.9) // Reserve 10% for file operations
                }
            )
        } else {
            // Export as single file
            let (audioURL, manifest) = try await stitchingService.stitchBook(
                bookId: job.bookId,
                outputFormat: job.audioFormat,
                progressHandler: { progress in
                    progressHandler?(progress * 0.9)
                }
            )
            audioURLs = [(audioURL, manifest, 1)]
        }

        try prepareDestinationFolder(destinationURL)

        // Copy to destination
        var exportedURLs: [URL] = []
        let book = try bookRepository.load(bookId: job.bookId)
        let baseFilename = sanitizeFilename(book.title)

        for (sourceURL, _, partNumber) in audioURLs {
            let filename: String
            if audioURLs.count > 1 {
                filename = "\(baseFilename)_part\(partNumber).\(job.audioFormat.fileExtension)"
            } else {
                filename = "\(baseFilename).\(job.audioFormat.fileExtension)"
            }

            let destURL = destinationURL.appendingPathComponent(filename)

            logger.info("Copying from: \(sourceURL.path)")
            logger.info("Copying to: \(destURL.path)")

            // Remove if exists
            try? FileManager.default.removeItem(at: destURL)

            // Copy file
            do {
                try FileManager.default.copyItem(at: sourceURL, to: destURL)
                exportedURLs.append(destURL)
                logger.info("Successfully exported audio part to: \(destURL.path)")
            } catch {
                logger.error("Failed to copy file: \(error.localizedDescription)")
                throw ExportError.exportFailed("Failed to copy audio file: \(error.localizedDescription)")
            }
        }

        progressHandler?(1.0)
        return exportedURLs
    }
    
    // MARK: - RANDR Export
    
    private func exportAsRANDR(
        _ job: ExportJob,
        to destinationURL: URL,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws -> [URL] {
        logger.info("Exporting as RANDR format")

        let book = try bookRepository.load(bookId: job.bookId)

        // Stitch audio if needed - RANDR format requires MP3
        var audioURLs: [(URL, AudioManifest, Int)]

        if job.numberOfParts > 1 {
            audioURLs = try await stitchingService.stitchBookInParts(
                bookId: job.bookId,
                numberOfParts: job.numberOfParts,
                outputFormat: .mp3, // RANDR requires MP3 format
                progressHandler: { progress in
                    progressHandler?(progress * 0.7) // Reserve 30% for packaging
                }
            )
        } else {
            let (audioURL, manifest) = try await stitchingService.stitchBook(
                bookId: job.bookId,
                outputFormat: .mp3, // RANDR requires MP3 format
                progressHandler: { progress in
                    progressHandler?(progress * 0.7)
                }
            )
            audioURLs = [(audioURL, manifest, 1)]
        }

        try prepareDestinationFolder(destinationURL)

        // Create RANDR packages
        var exportedURLs: [URL] = []

        for (audioURL, manifest, partNumber) in audioURLs {
            let randrURL = try createRANDRPackage(
                book: book,
                audioURL: audioURL,
                manifest: manifest,
                partNumber: partNumber,
                totalParts: audioURLs.count,
                destinationDir: destinationURL
            )
            exportedURLs.append(randrURL)
            
            let packProgress = 0.7 + (Double(partNumber) / Double(audioURLs.count)) * 0.3
            progressHandler?(packProgress)
        }
        
        progressHandler?(1.0)
        return exportedURLs
    }
    
    private func createRANDRPackage(
        book: Book,
        audioURL: URL,
        manifest: AudioManifest,
        partNumber: Int,
        totalParts: Int,
        destinationDir: URL
    ) throws -> URL {
        // Create temporary directory for RANDR contents
        let tempDir = fileSystemManager.createTempDirectory()
        let bookName = sanitizeFilename(book.title)
        let partSuffix = totalParts > 1 ? "_part\(partNumber)" : ""
        let packageName = "\(bookName)\(partSuffix).randr"
        let packageDir = tempDir.appendingPathComponent(packageName)
        
        try FileManager.default.createDirectory(at: packageDir, withIntermediateDirectories: true)

        // Copy audio file - RANDR format requires audio.mp3
        let audioDestURL = packageDir.appendingPathComponent("audio.mp3")
        try FileManager.default.copyItem(at: audioURL, to: audioDestURL)

        // Load synthesis job to get TTS configuration
        let jobRepository = SynthesisJobRepository(fileSystemManager: fileSystemManager)
        let job = try? jobRepository.getMostRecentJob(for: book.id)

        // Create book.json (manifest)
        let bookJSON = try createBookJSON(
            book: book,
            manifest: manifest,
            job: job,
            partNumber: partNumber,
            totalParts: totalParts
        )
        let bookJSONURL = packageDir.appendingPathComponent("book.json")
        try bookJSON.write(to: bookJSONURL, atomically: true, encoding: .utf8)
        
        // Create ZIP archive
        let zipURL = destinationDir.appendingPathComponent(packageName)
        try? FileManager.default.removeItem(at: zipURL)
        
        try FileManager.default.zipItem(at: packageDir, to: zipURL, shouldKeepParent: true)
        
        // Clean up temp directory
        try? FileManager.default.removeItem(at: tempDir)
        
        logger.info("Created RANDR package: \(zipURL.path)")
        return zipURL
    }
    
    private func createBookJSON(
        book: Book,
        manifest: AudioManifest,
        job: SynthesisJob?,
        partNumber: Int,
        totalParts: Int
    ) throws -> String {
        // Create JSON structure matching the reference format
        var json: [String: Any] = [
            "title": book.title,
            "author": book.author ?? "Unknown",
            "language": "en_US", // Default to English, could be enhanced later
            "rate": 1.0,
            "voice": job?.voiceId ?? "Unknown",
            "model": job?.providerId ?? "Unknown",
            "book_source": "Unknown"
        ]

        // Create text array with segments in the reference format
        let textSegments = manifest.segments.map { segment -> [String: Any] in
            let startTimeMs = Int(segment.startTime * 1000)
            var segmentDict: [String: Any] = [
                "start_time_ms": startTimeMs,
                "text": segment.text
            ]

            // Add end_time_ms if we can calculate it
            let endTimeMs = Int((segment.startTime + segment.duration) * 1000)
            segmentDict["end_time_ms"] = endTimeMs

            return segmentDict
        }
        json["text"] = textSegments

        let jsonData = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        return String(data: jsonData, encoding: .utf8) ?? "{}"
    }
    
    // MARK: - Helpers

    /// Creates the export folder. An existing folder is kept, with everything
    /// already in it: the export replaces only its own files. A file with the
    /// same name is replaced, the save panel already asked the user about that.
    private func prepareDestinationFolder(_ url: URL) throws {
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) {
            if isDirectory.boolValue { return }
            try FileManager.default.removeItem(at: url)
        }
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    private func sanitizeFilename(_ filename: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: ":/\\?%*|\"<>").union(.whitespacesAndNewlines)
        return filename
            .components(separatedBy: invalidCharacters)
            .joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum ExportError: LocalizedError {
    case audioNotGenerated
    case manifestNotFound
    case bookNotFound
    case exportFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .audioNotGenerated:
            return "No audio available for export. Please generate the audiobook first."
        case .manifestNotFound:
            return "Audio manifest is missing. The audiobook may be incomplete."
        case .bookNotFound:
            return "Book not found. It may have been deleted."
        case .exportFailed(let message):
            return "Export failed: \(message)"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .audioNotGenerated:
            return "Go back to Book Detail and generate the audiobook before exporting."
        case .manifestNotFound:
            return "Try regenerating the audiobook to create a complete audio manifest."
        case .bookNotFound:
            return "Return to the Library and select a different book."
        case .exportFailed:
            return "Check that you have enough disk space and write permissions for the export location."
        }
    }
}
