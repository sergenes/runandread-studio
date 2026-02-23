//
//  ExportAudioFormat.swift
//  Run&Read Studio
//
//  Audio format options for export and playback
//

import Foundation

enum ExportAudioFormat: String, Codable, CaseIterable {
    case m4a
    case mp3
    
    var displayName: String {
        switch self {
        case .m4a: return "M4A (AAC)"
        case .mp3: return "MP3"
        }
    }
    
    var fileExtension: String {
        rawValue
    }
}
