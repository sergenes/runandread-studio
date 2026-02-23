//
//  ExportService.swift
//  Run&Read Studio
//
//  Handles exporting audiobooks to various formats
//

import Foundation
import ZIPFoundation
import OSLog

@MainActor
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
        
        // Check if already stitched
        let manifestPath = fileSystemManager.audioManifestPath(bookId: job.bookId)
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

        // Ensure destination directory exists - remove if exists first to handle overwrites
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.createDirectory(at: destinationURL, withIntermediateDirectories: true, attributes: nil)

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
        let baseFilename = sanitizeFilename(book.title)
        
        // Stitch audio if needed
        let manifestPath = fileSystemManager.audioManifestPath(bookId: job.bookId)
        var audioURLs: [(URL, AudioManifest, Int)]
        
        if job.numberOfParts > 1 {
            audioURLs = try await stitchingService.stitchBookInParts(
                bookId: job.bookId,
                numberOfParts: job.numberOfParts,
                outputFormat: job.audioFormat,
                progressHandler: { progress in
                    progressHandler?(progress * 0.7) // Reserve 30% for packaging
                }
            )
        } else {
            let (audioURL, manifest) = try await stitchingService.stitchBook(
                bookId: job.bookId,
                outputFormat: job.audioFormat,
                progressHandler: { progress in
                    progressHandler?(progress * 0.7)
                }
            )
            audioURLs = [(audioURL, manifest, 1)]
        }

        // Ensure destination directory exists - remove if exists first to handle overwrites
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.createDirectory(at: destinationURL, withIntermediateDirectories: true, attributes: nil)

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
        
        // Copy audio file
        let audioDestURL = packageDir.appendingPathComponent("audio.\(manifest.format)")
        try FileManager.default.copyItem(at: audioURL, to: audioDestURL)
        
        // Create book.json (manifest)
        let bookJSON = try createBookJSON(book: book, manifest: manifest, partNumber: partNumber, totalParts: totalParts)
        let bookJSONURL = packageDir.appendingPathComponent("book.json")
        try bookJSON.write(to: bookJSONURL, atomically: true, encoding: .utf8)
        
        // Create ZIP archive
        let zipURL = destinationDir.appendingPathComponent(packageName)
        try? FileManager.default.removeItem(at: zipURL)
        
        try FileManager.default.zipItem(at: packageDir, to: zipURL, shouldKeepParent: false)
        
        // Clean up temp directory
        try? FileManager.default.removeItem(at: tempDir)
        
        logger.info("Created RANDR package: \(zipURL.path)")
        return zipURL
    }
    
    private func createBookJSON(
        book: Book,
        manifest: AudioManifest,
        partNumber: Int,
        totalParts: Int
    ) throws -> String {
        // Create JSON structure matching the Python reference
        var json: [String: Any] = [
            "title": book.title,
            "author": book.author ?? "Unknown",
            "format_version": "1.0",
            "created_at": ISO8601DateFormatter().string(from: Date()),
            "audio_format": manifest.format,
            "total_duration_seconds": manifest.totalDuration,
            "character_count": book.totalCharacterCount
        ]
        
        if totalParts > 1 {
            json["part_number"] = partNumber
            json["total_parts"] = totalParts
        }
        
        // Add chapters with timestamps
        let chapters = manifest.chapters.map { chapter in
            [
                "page_number": chapter.pageNumber,
                "start_time": chapter.startTime,
                "duration": chapter.duration
            ] as [String : Any]
        }
        json["chapters"] = chapters
        
        // Add segments
        let segments = manifest.segments.map { segment in
            [
                "segment_id": segment.segmentId.uuidString,
                "page_number": segment.pageNumber,
                "start_time": segment.startTime,
                "duration": segment.duration,
                "text": segment.text
            ] as [String : Any]
        }
        json["segments"] = segments
        
        let jsonData = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        return String(data: jsonData, encoding: .utf8) ?? "{}"
    }
    
    // MARK: - Helpers
    
    private func sanitizeFilename(_ filename: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: ":/\\?%*|\"<>")
        return filename
            .components(separatedBy: invalidCharacters)
            .joined(separator: "_")
            .trimmingCharacters(in: .whitespaces)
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
            return "Audio has not been generated for this book"
        case .manifestNotFound:
            return "Audio manifest not found"
        case .bookNotFound:
            return "Book not found"
        case .exportFailed(let message):
            return "Export failed: \(message)"
        }
    }
}
