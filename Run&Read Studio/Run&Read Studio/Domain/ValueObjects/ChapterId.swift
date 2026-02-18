//
//  ChapterId.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

struct ChapterId: Hashable, Codable, Identifiable {
    let value: UUID
    
    var id: UUID { value }
    
    init() {
        self.value = UUID()
    }
    
    init(value: UUID) {
        self.value = value
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.value = try container.decode(UUID.self)
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}
