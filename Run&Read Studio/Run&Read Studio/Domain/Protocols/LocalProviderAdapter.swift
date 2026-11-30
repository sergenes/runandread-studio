//
//  LocalProviderAdapter.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

/// Base protocol for all TTS providers (local and cloud)
protocol TTSProviderProtocol {
    var providerId: String { get }
    var providerName: String { get }
}

/// Protocol defining the contract for local/offline TTS provider adapters
/// Used for built-in providers like Apple TTS (AVSpeechSynthesizer) and future local models
protocol LocalProviderAdapter: TTSProviderProtocol {
    /// Unique identifier for this provider (e.g., "apple-tts", "mlx-audio")
    var providerId: String { get }

    /// Human-readable name
    var providerName: String { get }

    /// Check if provider is available on the current system
    var isAvailable: Bool { get }

    /// Provider capabilities and limitations
    var capabilities: LocalProviderCapabilities { get }

    /// Fetch available voices from the local system
    /// - Returns: Array of available voices
    func fetchVoices() -> [Voice]

    /// Look up a voice by identifier without the listing filters, so a saved
    /// profile keeps working when the voice list rules change
    func voice(withId voiceId: String) -> Voice?

    /// Synthesize text to audio file
    /// - Parameters:
    ///   - text: The text to synthesize
    ///   - voice: The voice to use
    ///   - settings: Local-specific settings (rate, pitch, volume)
    /// - Returns: Synthesis result with audio file URL and duration
    func synthesize(text: String, voice: Voice, settings: LocalTTSSettings) async throws -> LocalSynthesisResult
}

// MARK: - Supporting Types

struct LocalProviderCapabilities {
    let maxTextLength: Int
    let supportedFormats: [AudioFormat]
    let supportsRateAdjustment: Bool
    let supportsPitchAdjustment: Bool
    let supportsVolumeControl: Bool
    let requiresDownload: Bool // For enhanced voices
}

struct LocalTTSSettings: Codable {
    let rate: Float // User-facing rate: 0.5 to 2.0 (1.0 = normal speed)
    let pitch: Float // -1.0 to 1.0 (0.0 = normal pitch)
    let volume: Float // 0.0 to 1.0 (1.0 = full volume)

    init(rate: Float = 1.0, pitch: Float = 0.0, volume: Float = 0.8) {
        self.rate = max(0.5, min(2.0, rate))
        self.pitch = max(-1.0, min(1.0, pitch))
        self.volume = max(0.0, min(1.0, volume))
    }

    /// Convert user-facing rate (0.5-2.0, where 1.0 is normal) to AVSpeechUtterance rate (0.0-1.0, where 0.5 is normal)
    ///
    /// AVSpeechUtterance uses a different scale:
    /// - AVSpeechUtteranceMinimumSpeechRate = 0.0 (slowest)
    /// - AVSpeechUtteranceDefaultSpeechRate = 0.5 (normal speed)
    /// - AVSpeechUtteranceMaximumSpeechRate = 1.0 (fastest)
    ///
    /// Conversion table:
    /// ```
    /// User Rate  →  AVSpeech Rate
    /// 0.5x       →  0.0
    /// 1.0x       →  0.5 (default)
    /// 1.5x       →  0.75
    /// 2.0x       →  1.0
    /// ```
    var avSpeechRate: Float {
        if rate <= 1.0 {
            // Map user 0.5-1.0 to AVSpeech 0.0-0.5
            // Formula: (rate - 0.5) / 0.5 * 0.5 = (rate - 0.5)
            return rate - 0.5
        } else {
            // Map user 1.0-2.0 to AVSpeech 0.5-1.0
            // Formula: (rate - 1.0) / 1.0 * 0.5 + 0.5 = (rate - 1.0) * 0.5 + 0.5
            return (rate - 1.0) * 0.5 + 0.5
        }
    }

    /// Convert user-facing pitch (-1.0 to 1.0) to AVSpeechUtterance pitchMultiplier (0.0 to 2.0, where 1.0 is normal)
    var avSpeechPitch: Float {
        return pitch + 1.0
    }

    /// Convert to dictionary for GenerationProfile storage
    func toDictionary() -> [String: String] {
        [
            "rate": String(rate),
            "pitch": String(pitch),
            "volume": String(volume)
        ]
    }

    /// Create from dictionary (from GenerationProfile)
    static func fromDictionary(_ dict: [String: String]) -> LocalTTSSettings {
        LocalTTSSettings(
            rate: Float(dict["rate"] ?? "1.0") ?? 1.0,
            pitch: Float(dict["pitch"] ?? "0.0") ?? 0.0,
            volume: Float(dict["volume"] ?? "0.8") ?? 0.8
        )
    }
}

struct LocalSynthesisResult {
    let audioFileURL: URL // Path to generated .m4a file
    let durationSeconds: Double
}

// MARK: - Voice Quality Extension

extension Voice {
    enum Quality: String, Codable {
        case standard
        case enhanced
        case premium

        var displayName: String {
            switch self {
            case .standard: return "Standard"
            case .enhanced: return "Enhanced"
            case .premium: return "Premium"
            }
        }

        /// Higher is better
        var rank: Int {
            switch self {
            case .standard: return 0
            case .enhanced: return 1
            case .premium: return 2
            }
        }
    }
}
