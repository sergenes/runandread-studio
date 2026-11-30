//
//  ExportViewModel.swift
//  Run&Read Studio
//
//  ViewModel for audiobook export
//

import Foundation
import OSLog

@MainActor
@Observable
class ExportViewModel {
    var book: Book?
    var exportFormat: ExportJob.ExportFormat = .audio
    var audioFormat: ExportAudioFormat = .m4a
    var numberOfParts: Int = 1
    var isExporting = false
    var progress: Double = 0
    var subProgress: Double = 0
    var subProgressTitle: String?
    var errorMessage: String?
    var exportedURLs: [URL] = []
    var showSuccessMessage = false

    private let exportService: ExportService
    private let logger = Logger.export
    
    var canExport: Bool {
        book != nil && !isExporting
    }
    
    var estimatedPartSize: String {
        guard let book = book else { return "N/A" }
        
        // Rough estimation: 80ms per character, then calculate audio size
        let totalSeconds = book.estimatedReadingTimeSeconds
        let totalMB: Double
        
        switch audioFormat {
        case .m4a:
            // AAC: ~1MB per minute at 128kbps
            totalMB = (totalSeconds / 60) * 1.0
        case .mp3:
            // MP3: ~1.5MB per minute at 192kbps
            totalMB = (totalSeconds / 60) * 1.5
        }
        
        let mbPerPart = totalMB / Double(numberOfParts)
        
        if mbPerPart < 1 {
            return String(format: "%.0f KB", mbPerPart * 1024)
        } else if mbPerPart < 1024 {
            return String(format: "%.1f MB", mbPerPart)
        } else {
            return String(format: "%.2f GB", mbPerPart / 1024)
        }
    }
    
    var estimatedPartDuration: String {
        guard let book = book else { return "N/A" }
        
        let totalSeconds = book.estimatedReadingTimeSeconds
        let secondsPerPart = totalSeconds / Double(numberOfParts)
        
        let hours = Int(secondsPerPart) / 3600
        let minutes = (Int(secondsPerPart) % 3600) / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
    
    init(exportService: ExportService? = nil) {
        if let service = exportService {
            self.exportService = service
        } else {
            // Create service inline to avoid main actor issues
            let fsManager = FileSystemManager.shared
            let bookRepo = BookRepository()
            self.exportService = ExportService(
                fileSystemManager: fsManager,
                bookRepository: bookRepo
            )
        }
    }
    
    func loadBook(_ book: Book) {
        self.book = book
    }
    
    func export(to destinationURL: URL) async {
        guard let book = book else { return }

        isExporting = true
        progress = 0
        subProgress = 0
        subProgressTitle = nil
        errorMessage = nil
        exportedURLs = []
        showSuccessMessage = false

        let job = ExportJob(
            bookId: book.id,
            format: exportFormat,
            audioFormat: audioFormat,
            numberOfParts: numberOfParts,
            status: .running
        )

        // Start accessing security-scoped resource
        let hasAccess = destinationURL.startAccessingSecurityScopedResource()
        // Encoding a long book takes a while. Keep the Mac awake and the app out of App Nap.
        let activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleSystemSleepDisabled],
            reason: "Exporting audiobook"
        )
        defer {
            ProcessInfo.processInfo.endActivity(activity)
            if hasAccess {
                destinationURL.stopAccessingSecurityScopedResource()
            }
        }

        do {
            // Run export with progress updates
            let urls = try await exportService.exportBook(
                job,
                to: destinationURL,
                progressHandler: { [weak self] progress in
                    // Update UI immediately on MainActor
                    Task { @MainActor [weak self] in
                        guard let self = self else { return }
                        
                        // Force update by setting progress explicitly
                        self.progress = progress
                        
                        // Update sub-progress title based on overall progress
                        if progress >= 0.999 {
                            self.subProgressTitle = "Done"
                            self.subProgress = 1.0
                        } else if progress > 0.7625 && job.audioFormat == .mp3 {
                            // Threshold for MP3: 0.05 + 0.95 * 0.75 = 0.7625
                            self.subProgressTitle = "Encoding MP3..."
                            self.subProgress = (progress - 0.7625) / (1.0 - 0.7625)
                        } else if progress > 0.62 && job.audioFormat == .mp3 {
                            // Threshold for WAV: 0.05 + 0.95 * 0.6 = 0.62
                            self.subProgressTitle = "Converting to WAV..."
                            self.subProgress = (progress - 0.62) / (0.7625 - 0.62)
                        } else if progress > 0.7 && job.format == .randr {
                            self.subProgressTitle = "Packaging RANDR..."
                            self.subProgress = (progress - 0.7) / 0.3
                        } else if progress > 0.05 {
                            self.subProgressTitle = "Exporting AAC..."
                            let aacEnd = job.audioFormat == .mp3 ? 0.62 : 1.0
                            self.subProgress = (progress - 0.05) / (aacEnd - 0.05)
                        } else {
                            self.subProgressTitle = "Stitching audio..."
                            self.subProgress = progress / 0.05
                        }
                        
                        // Force view update by logging
                        self.logger.debug("Export progress: \(Int(progress * 100))% - \(self.subProgressTitle ?? "N/A")")
                    }
                }
            )

            exportedURLs = urls
            showSuccessMessage = true
            isExporting = false

            logger.info("Export completed: \(urls.count) files")
        } catch {
            errorMessage = error.localizedDescription
            isExporting = false
            logger.error("Export failed: \(error.localizedDescription)")
        }
    }
    
    func reset() {
        exportFormat = .audio
        audioFormat = .m4a
        numberOfParts = 1
        progress = 0
        subProgress = 0
        subProgressTitle = nil
        errorMessage = nil
        exportedURLs = []
        showSuccessMessage = false
    }
}
