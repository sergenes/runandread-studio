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
    var status: JobStatus
    var outputPath: String?
    var createdAt: Date
    var completedAt: Date?
    
    enum ExportFormat: String, Codable {
        case mp3
        case randr
    }
}
