//
//  AudioAsset.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

struct AudioAsset: Codable, Identifiable {
    let id: UUID
    let filePath: String
    let durationSeconds: Double
    let codec: String
    let checksum: String
    let createdAt: Date
    
    var fileURL: URL {
        URL(fileURLWithPath: filePath)
    }
}
