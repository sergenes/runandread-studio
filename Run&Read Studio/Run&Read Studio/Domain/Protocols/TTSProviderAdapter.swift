//
//  TTSProviderAdapter.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

/// Protocol defining the contract for TTS provider adapters
protocol TTSProviderAdapter: TTSProviderProtocol {
    /// Unique identifier for this provider (e.g., "openai", "elevenlabs")
    var providerId: String { get }
    
    /// Human-readable name
    var providerName: String { get }
    
    /// Provider capabilities and limitations
    var capabilities: ProviderCapabilities { get }
    
    /// Pricing model for cost estimation
    var pricingModel: ProviderPricingModel { get }
    
    /// Fetch available voices from the provider
    /// - Returns: Array of available voices
    func fetchVoices() async throws -> [Voice]
    
    /// Synthesize text to audio
    /// - Parameters:
    ///   - text: The text to synthesize
    ///   - voice: The voice to use
    ///   - settings: Provider-specific settings
    /// - Returns: Synthesis result with audio data and usage metrics
    func synthesize(text: String, voice: Voice, settings: [String: String]) async throws -> SynthesisResult
    
    /// Validate API credentials
    /// - Returns: True if credentials are valid
    func validateCredentials() async throws -> Bool
}

// MARK: - Supporting Types

struct ProviderCapabilities {
    let maxTextLength: Int
    let supportedFormats: [AudioFormat]
    let supportsStreaming: Bool
    let supportsVoiceCloning: Bool
    let requiresAPIKey: Bool
}

enum AudioFormat: String, Codable {
    case mp3
    case wav
    case opus
    case aac
    case flac
}

struct Voice: Codable, Identifiable {
    let id: String
    let name: String
    let description: String?
    let language: String?
    let gender: Gender?
    let previewURL: String?
    /// Known for local system voices only
    var quality: Quality? = nil
    
    enum Gender: String, Codable {
        case male
        case female
        case neutral
    }
}

struct SynthesisResult {
    let audioData: Data
    let durationSeconds: Double
    let usageMetrics: UsageMetrics
}

struct UsageMetrics {
    let characterCount: Int
    let tokenCount: Int?
    let requestDurationSeconds: Double
}
