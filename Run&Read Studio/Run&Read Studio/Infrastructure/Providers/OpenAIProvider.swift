//
//  OpenAIProvider.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import OSLog

/// OpenAI TTS provider adapter implementation
class OpenAIProvider: TTSProviderAdapter {
    private let logger = Logger.tts
    private let apiBaseURL = "https://api.openai.com/v1"

    var providerId: String { "openai" }
    var providerName: String { "OpenAI TTS" }

    var capabilities: ProviderCapabilities {
        ProviderCapabilities(
            maxTextLength: 4096,
            supportedFormats: [.mp3, .opus, .aac, .flac],
            supportsStreaming: true,
            supportsVoiceCloning: false,
            requiresAPIKey: true
        )
    }

    var pricingModel: ProviderPricingModel {
        // OpenAI TTS pricing: $15 per 1M characters (tts-1) or $30 per 1M (tts-1-hd)
        .perCharacter(costPerMillion: 15.0) // Base model
    }

    // MARK: - Voice Fetching

    func fetchVoices() async throws -> [Voice] {
        // OpenAI has a fixed set of voices
        return [
            Voice(
                id: "alloy",
                name: "Alloy",
                description: "Neutral, professional, clear, balanced",
                language: "en",
                gender: .neutral,
                previewURL: nil
            ),
            Voice(
                id: "echo",
                name: "Echo",
                description: "Male, warm, friendly, engaging, resonant",
                language: "en",
                gender: .male,
                previewURL: nil
            ),
            Voice(
                id: "fable",
                name: "Fable",
                description: "Neutral, energetic, expressive, warm",
                language: "en",
                gender: .neutral,
                previewURL: nil
            ),
            Voice(
                id: "onyx",
                name: "Onyx",
                description: "Male, deep, authoritative, mature, experienced",
                language: "en",
                gender: .male,
                previewURL: nil
            ),
            Voice(
                id: "nova",
                name: "Nova",
                description: "Female, bright, energetic, young, engaging",
                language: "en",
                gender: .female,
                previewURL: nil
            ),
            Voice(
                id: "shimmer",
                name: "Shimmer",
                description: "Female, bright, cheerful, lively, vibrant",
                language: "en",
                gender: .female,
                previewURL: nil
            ),
            Voice(
                id: "coral",
                name: "Coral",
                description: "Female, cheerful, vibrant, warm, expressive",
                language: "en",
                gender: .female,
                previewURL: nil
            )
        ]
    }

    // MARK: - Synthesis

    func synthesize(text: String, voice: Voice, settings: [String: String]) async throws -> SynthesisResult {
        let startTime = Date()

        guard let apiKey = try KeychainManager.shared.loadAPIKey(for: providerId) else {
            throw ProviderError.noAPIKey
        }

        // Build request
        let model = settings["model"] ?? "gpt-4o-mini-tts"
        let speed = Double(settings["speed"] ?? "1.0") ?? 1.0
        let responseFormat = settings["response_format"] ?? "mp3"
        let instructions = settings["instructions"]

        var request = URLRequest(url: URL(string: "\(apiBaseURL)/audio/speech")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var requestBody: [String: Any] = [
            "model": model,
            "input": text,
            "voice": voice.id,
            "speed": speed,
            "response_format": responseFormat
        ]

        if let instructions = instructions {
            requestBody["instructions"] = instructions
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        logger.info("Synthesizing \(text.count) characters with OpenAI (voice: \(voice.id), model: \(model))")

        // Perform request
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ProviderError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            if let errorMessage = String(data: data, encoding: .utf8) {
                logger.error("OpenAI API error: \(errorMessage)")
            }
            throw ProviderError.apiError(statusCode: httpResponse.statusCode)
        }

        let duration = Date().timeIntervalSince(startTime)

        // Estimate audio duration (OpenAI doesn't return this in headers)
        let estimatedAudioDuration = estimateAudioDuration(characterCount: text.count, speed: speed)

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

        // Make a test request to audio/speech endpoint with minimal payload
        var request = URLRequest(url: URL(string: "\(apiBaseURL)/audio/speech")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Minimal test payload
        let testBody: [String: Any] = [
            "model": "gpt-4o-mini-tts",
            "input": "test",
            "voice": "alloy"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: testBody)

        let (_, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            return false
        }

        return (200...299).contains(httpResponse.statusCode)
    }

    // MARK: - Private Helpers

    private func estimateAudioDuration(characterCount: Int, speed: Double) -> Double {
        // Rough estimate: 150 words per minute at normal speed, ~5 chars per word
        let wordsPerMinute = 150.0 * speed
        let charsPerMinute = wordsPerMinute * 5.0
        let minutes = Double(characterCount) / charsPerMinute
        return minutes * 60.0
    }
}

// MARK: - Errors

enum ProviderError: LocalizedError {
    case noAPIKey
    case invalidResponse
    case apiError(statusCode: Int)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .noAPIKey:
            return "No API key configured for this provider"
        case .invalidResponse:
            return "Invalid response from provider"
        case .apiError(let code):
            return "Provider API error (status: \(code))"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        }
    }
}
