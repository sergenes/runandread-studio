//
//  SegmentStatus.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

enum SegmentStatus: String, Codable {
    case pending
    case synthesizing
    case done
    case failed
    case skipped
    
    var isComplete: Bool {
        self == .done || self == .skipped
    }
    
    var canRetry: Bool {
        self == .failed
    }
}
