//
//  EstimationService.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

/// Service for estimating duration, cost, and processing time
protocol EstimationService {
    /// Estimate audio duration based on text length and voice rate
    /// - Parameters:
    ///   - characterCount: Total character count
    ///   - voiceRate: Voice speed multiplier (1.0 = normal)
    /// - Returns: Estimated duration in seconds
    func estimateDuration(characterCount: Int, voiceRate: Double) -> Double
    
    /// Estimate cost based on usage and pricing model
    /// - Parameters:
    ///   - characterCount: Total character count
    ///   - pricingModel: Provider's pricing model
    /// - Returns: Estimated cost
    func estimateCost(characterCount: Int, pricingModel: ProviderPricingModel) -> Decimal
    
    /// Estimate wall time for processing
    /// - Parameters:
    ///   - characterCount: Total character count
    ///   - sampleMetrics: Metrics from sample synthesis
    ///   - concurrency: Number of concurrent requests
    /// - Returns: Estimated time range in seconds
    func estimateWallTime(characterCount: Int, sampleMetrics: UsageMetrics, concurrency: Int) -> ClosedRange<TimeInterval>
}

// MARK: - Default Implementation

class DefaultEstimationService: EstimationService {
    private let secondsPerCharacter: Double = 0.08 // 80ms per character baseline
    
    func estimateDuration(characterCount: Int, voiceRate: Double) -> Double {
        // Formula: totalSeconds = (characterCount × 0.08) / voiceRate
        return (Double(characterCount) * secondsPerCharacter) / voiceRate
    }
    
    func estimateCost(characterCount: Int, pricingModel: ProviderPricingModel) -> Decimal {
        pricingModel.estimateCost(characters: characterCount)
    }
    
    func estimateWallTime(characterCount: Int, sampleMetrics: UsageMetrics, concurrency: Int) -> ClosedRange<TimeInterval> {
        // Calculate throughput from sample
        let charsPerSecond = Double(sampleMetrics.characterCount) / sampleMetrics.requestDurationSeconds
        
        // Estimate total time with concurrency
        let baseTime = Double(characterCount) / charsPerSecond / Double(concurrency)
        
        // Add overhead (20-50% range for network variance, rate limits, etc.)
        let minTime = baseTime * 1.2
        let maxTime = baseTime * 1.5
        
        return minTime...maxTime
    }
}
