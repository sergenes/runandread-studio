//
//  ElevenLabsProvider.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import OSLog

/// ElevenLabs TTS provider adapter implementation
class ElevenLabsProvider: TTSProviderAdapter {
    private let logger = Logger.tts
    private let apiBaseURL = "https://api.elevenlabs.io/v1"

    var providerId: String { "elevenlabs" }
    var providerName: String { "ElevenLabs" }

    var capabilities: ProviderCapabilities {
        ProviderCapabilities(
            maxTextLength: 5000,
            supportedFormats: [.mp3],
            supportsStreaming: true,
            supportsVoiceCloning: true,
            requiresAPIKey: true
        )
    }

    var pricingModel: ProviderPricingModel {
        // ElevenLabs pricing varies by plan; using Creator tier as baseline
        // ~$300 per 1M characters
        .perCharacter(costPerMillion: 300.0)
    }

    // MARK: - Voice Fetching

    func fetchVoices() async throws -> [Voice] {
        guard let apiKey = try KeychainManager.shared.loadAPIKey(for: providerId) else {
            throw ProviderError.noAPIKey
        }

        var request = URLRequest(url: URL(string: "\(apiBaseURL)/voices")!)
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")

        logger.info("Fetching voices from ElevenLabs")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ProviderError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw ProviderError.apiError(statusCode: httpResponse.statusCode)
        }

        let decoder = JSONDecoder()
        let voicesResponse = try decoder.decode(ElevenLabsVoicesResponse.self, from: data)

        logger.info("Fetched \(voicesResponse.voices.count) voices from ElevenLabs")

        return voicesResponse.voices.map { elevenlabsVoice in
            Voice(
                id: elevenlabsVoice.voiceId,
                name: elevenlabsVoice.name,
                description: elevenlabsVoice.description,
                language: elevenlabsVoice.labels?.language,
                gender: parseGender(from: elevenlabsVoice.labels?.gender),
                previewURL: elevenlabsVoice.previewUrl
            )
        }
    }

    // MARK: - Synthesis

    func synthesize(text: String, voice: Voice, settings: [String: String]) async throws -> SynthesisResult {
        let startTime = Date()

        guard let apiKey = try KeychainManager.shared.loadAPIKey(for: providerId) else {
            throw ProviderError.noAPIKey
        }

        // Note: ElevenLabs API does not support system prompts/instructions parameter
        // If narration guidance is needed, it should be prepended to the text itself

        // Parse settings with defaults
        let modelId = settings["model_id"] ?? "eleven_monolingual_v1"
        let stability = Double(settings["stability"] ?? "0.5") ?? 0.5
        let similarityBoost = Double(settings["similarity_boost"] ?? "0.75") ?? 0.75
        let style = Double(settings["style"] ?? "0.0") ?? 0.0
        let useSpeakerBoost = settings["use_speaker_boost"] == "true"

        // Build request
        var request = URLRequest(url: URL(string: "\(apiBaseURL)/text-to-speech/\(voice.id)")!)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let requestBody: [String: Any] = [
            "text": text,
            "model_id": modelId,
            "voice_settings": [
                "stability": stability,
                "similarity_boost": similarityBoost,
                "style": style,
                "use_speaker_boost": useSpeakerBoost
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        logger.info("Synthesizing \(text.count) characters with ElevenLabs (voice: \(voice.name), model: \(modelId))")

        // Perform request
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ProviderError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            if let errorMessage = String(data: data, encoding: .utf8) {
                logger.error("ElevenLabs API error: \(errorMessage)")
            }
            throw ProviderError.apiError(statusCode: httpResponse.statusCode)
        }

        let duration = Date().timeIntervalSince(startTime)

        // Estimate audio duration
        let estimatedAudioDuration = estimateAudioDuration(characterCount: text.count)

        logger.info("Synthesis completed: \(data.count) bytes in \(String(format: "%.2f", duration))s")

        return SynthesisResult(
            audioData: data,
            durationSeconds: estimatedAudioDuration,
            usageMetrics: UsageMetrics(
                characterCount: text.count,
                tokenCount: nil,
                requestDurationSeconds: duration
            )
        )
    }

    // MARK: - Validation

    func validateCredentials() async throws -> Bool {
        guard let apiKey = try KeychainManager.shared.loadAPIKey(for: providerId) else {
            return false
        }

        // Test with user info endpoint
        var request = URLRequest(url: URL(string: "\(apiBaseURL)/user")!)
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            return false
        }

        return (200...299).contains(httpResponse.statusCode)
    }

    // MARK: - Private Helpers

    private func estimateAudioDuration(characterCount: Int) -> Double {
        // Rough estimate: 150 words per minute, ~5 chars per word
        let wordsPerMinute = 150.0
        let charsPerMinute = wordsPerMinute * 5.0
        let minutes = Double(characterCount) / charsPerMinute
        return minutes * 60.0
    }

    private func parseGender(from string: String?) -> Voice.Gender? {
        guard let string = string?.lowercased() else { return nil }
        switch string {
        case "male": return .male
        case "female": return .female
        case "neutral": return .neutral
        default: return nil
        }
    }
}

// MARK: - API Response Models

private struct ElevenLabsVoicesResponse: Decodable {
    let voices: [ElevenLabsVoice]
}

private struct ElevenLabsVoice: Decodable {
    let voiceId: String
    let name: String
    let description: String?
    let previewUrl: String?
    let labels: VoiceLabels?

    enum CodingKeys: String, CodingKey {
        case voiceId = "voice_id"
        case name
        case description
        case previewUrl = "preview_url"
        case labels
    }
}

private struct VoiceLabels: Decodable {
    let language: String?
    let gender: String?
}
