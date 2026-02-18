//
//  Logger+Extensions.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import OSLog

extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.runandread.studio"
    
    static let app = Logger(subsystem: subsystem, category: "app")
    static let tts = Logger(subsystem: subsystem, category: "tts")
    static let export = Logger(subsystem: subsystem, category: "export")
    static let playback = Logger(subsystem: subsystem, category: "playback")
    static let persistence = Logger(subsystem: subsystem, category: "persistence")
    static let ingestion = Logger(subsystem: subsystem, category: "ingestion")
}
