//
//  JobStatus.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

enum JobStatus: String, Codable {
    case draft
    case ready
    case running
    case paused
    case completed
    case failed
    case canceled
    
    var isTerminal: Bool {
        switch self {
        case .completed, .failed, .canceled:
            return true
        case .draft, .ready, .running, .paused:
            return false
        }
    }
    
    var canStart: Bool {
        self == .ready || self == .paused
    }
    
    var canPause: Bool {
        self == .running
    }
}
