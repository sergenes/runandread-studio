//
//  Estimate.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

struct Estimate: Codable {
    let expectedDurationSeconds: Double
    let expectedCost: Decimal
    let expectedWallTimeRange: ClosedRange<TimeInterval>
    
    var formattedDuration: String {
        let hours = Int(expectedDurationSeconds) / 3600
        let minutes = (Int(expectedDurationSeconds) % 3600) / 60
        let seconds = Int(expectedDurationSeconds) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
    
    var formattedCost: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: expectedCost as NSDecimalNumber) ?? "$0.00"
    }
    
    enum CodingKeys: String, CodingKey {
        case expectedDurationSeconds
        case expectedCost
        case minWallTime
        case maxWallTime
    }
    
    init(expectedDurationSeconds: Double, expectedCost: Decimal, expectedWallTimeRange: ClosedRange<TimeInterval>) {
        self.expectedDurationSeconds = expectedDurationSeconds
        self.expectedCost = expectedCost
        self.expectedWallTimeRange = expectedWallTimeRange
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        expectedDurationSeconds = try container.decode(Double.self, forKey: .expectedDurationSeconds)
        expectedCost = try container.decode(Decimal.self, forKey: .expectedCost)
        let min = try container.decode(TimeInterval.self, forKey: .minWallTime)
        let max = try container.decode(TimeInterval.self, forKey: .maxWallTime)
        expectedWallTimeRange = min...max
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(expectedDurationSeconds, forKey: .expectedDurationSeconds)
        try container.encode(expectedCost, forKey: .expectedCost)
        try container.encode(expectedWallTimeRange.lowerBound, forKey: .minWallTime)
        try container.encode(expectedWallTimeRange.upperBound, forKey: .maxWallTime)
    }
}
