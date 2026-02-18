//
//  ProviderPricingModel.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

enum ProviderPricingModel: Codable {
    case perCharacter(costPerMillion: Decimal)
    case perToken(costPerMillion: Decimal)
    case perMinute(costPerMinute: Decimal)
    case free
    
    func estimateCost(characters: Int, tokens: Int? = nil, durationMinutes: Double? = nil) -> Decimal {
        switch self {
        case .perCharacter(let cost):
            return cost * Decimal(characters) / 1_000_000
        case .perToken(let cost):
            guard let tokens = tokens else { return 0 }
            return cost * Decimal(tokens) / 1_000_000
        case .perMinute(let cost):
            guard let duration = durationMinutes else { return 0 }
            return cost * Decimal(duration)
        case .free:
            return 0
        }
    }
}
