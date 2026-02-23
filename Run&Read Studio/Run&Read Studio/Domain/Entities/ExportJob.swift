//
//  ExportJob.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

struct ExportJob: Codable, Identifiable {
    let id: UUID
    let bookId: BookId
    var format: ExportFormat
    var audioFormat: ExportAudioFormat
    var numberOfParts: Int
    var status: JobStatus
    var outputPaths: [String]
    var progress: Double
    var createdAt: Date
    var completedAt: Date?
    var errorMessage: String?

    init(
        id: UUID = UUID(),
        bookId: BookId,
        format: ExportFormat,
        audioFormat: ExportAudioFormat = .m4a,
        numberOfParts: Int = 1,
        status: JobStatus = .ready,
        outputPaths: [String] = [],
        progress: Double = 0,
        createdAt: Date = Date(),
        completedAt: Date? = nil,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.bookId = bookId
        self.format = format
        self.audioFormat = audioFormat
        self.numberOfParts = numberOfParts
        self.status = status
        self.outputPaths = outputPaths
        self.progress = progress
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.errorMessage = errorMessage
    }

    enum ExportFormat: String, Codable, CaseIterable {
        case audio = "Audio"
        case randr = "RANDR"

        var displayName: String {
            switch self {
            case .audio:
                return "Audio File"
            case .randr:
                return "RANDR Package"
            }
        }

        var description: String {
            switch self {
            case .audio:
                return "Export as audio files (M4A or MP3)"
            case .randr:
                return "Export as RANDR package with metadata and timestamps"
            }
        }
    }
}
