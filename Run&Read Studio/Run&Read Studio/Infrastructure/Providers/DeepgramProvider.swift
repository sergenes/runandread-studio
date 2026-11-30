//
//  DeepgramProvider.swift
//  Run&Read Studio
//
//  Created by Claude on 2/28/26.
//

import Foundation
import OSLog

/// Deepgram TTS provider adapter implementation
class DeepgramProvider: TTSProviderAdapter {
    private let logger = Logger.tts
    private let apiBaseURL = "https://api.deepgram.com/v1"

    var providerId: String { "deepgram" }
    var providerName: String { "Deepgram" }

    var capabilities: ProviderCapabilities {
        ProviderCapabilities(
            maxTextLength: 2000, // Deepgram's typical limit per request
            supportedFormats: [.mp3],
            supportsStreaming: true,
            supportsVoiceCloning: false,
            requiresAPIKey: true
        )
    }

    var pricingModel: ProviderPricingModel {
        // Deepgram Aura pricing: $0.030 per 1,000 characters = $30 per 1M characters
        .perCharacter(costPerMillion: 30.0)
    }

    // MARK: - Voice Fetching

    func fetchVoices() async throws -> [Voice] {
        // Deepgram has a fixed set of Aura voices
        return [
            Voice(
                id: "aura-asteria-en",
                name: "Asteria",
                description: "Female, warm, friendly, conversational, natural",
                language: "en",
                gender: .female,
                previewURL: nil
            ),
            Voice(
                id: "aura-luna-en",
                name: "Luna",
                description: "Female, professional, calm, business-appropriate",
                language: "en",
                gender: .female,
                previewURL: nil
            ),
            Voice(
                id: "aura-stella-en",
                name: "Stella",
                description: "Female, energetic, clear, expressive, dynamic",
                language: "en",
                gender: .female,
                previewURL: nil
            ),
            Voice(
                id: "aura-athena-en",
                name: "Athena",
                description: "Female, clear, confident, authoritative, professional",
                language: "en",
                gender: .female,
                previewURL: nil
            ),
            Voice(
                id: "aura-hera-en",
                name: "Hera",
                description: "Female, sophisticated, refined, elegant, mature",
                language: "en",
                gender: .female,
                previewURL: nil
            ),
            Voice(
                id: "aura-orion-en",
                name: "Orion",
                description: "Male, strong, commanding, confident, authoritative",
                language: "en",
                gender: .male,
                previewURL: nil
            ),
            Voice(
                id: "aura-arcas-en",
                name: "Arcas",
                description: "Male, warm, friendly, approachable, conversational",
                language: "en",
                gender: .male,
                previewURL: nil
            ),
            Voice(
                id: "aura-perseus-en",
                name: "Perseus",
                description: "Male, dynamic, energetic, engaging, youthful",
                language: "en",
                gender: .male,
                previewURL: nil
            ),
            Voice(
                id: "aura-angus-en",
                name: "Angus",
                description: "Male, reliable, trustworthy, steady, professional",
                language: "en",
                gender: .male,
                previewURL: nil
            ),
            Voice(
                id: "aura-orpheus-en",
                name: "Orpheus",
                description: "Male, smooth, articulate, refined, eloquent",
                language: "en",
                gender: .male,
                previewURL: nil
            ),
            Voice(
                id: "aura-helios-en",
                name: "Helios",
                description: "Male, bright, uplifting, cheerful, positive",
                language: "en",
                gender: .male,
                previewURL: nil
            ),
            Voice(
                id: "aura-zeus-en",
                name: "Zeus",
                description: "Male, powerful, resonant, deep, commanding",
                language: "en",
                gender: .male,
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

        let model = voice.id // Use voice ID as model name

        // Always MP3: it is the only encoding the pipeline can store and stitch.
        // MP3 does not accept sample_rate, bit_rate or container parameters.
        var urlComponents = URLComponents(string: "\(apiBaseURL)/speak")!
        urlComponents.queryItems = [
            URLQueryItem(name: "model", value: model),
            URLQueryItem(name: "encoding", value: "mp3")
        ]

        var request = URLRequest(url: urlComponents.url!)
        request.httpMethod = "POST"
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let requestBody: [String: Any] = [
            "text": text
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        logger.info("Synthesizing \(text.count) characters with Deepgram (voice: \(voice.name), model: \(model))")

        // Perform request
        let data = try await ProviderHTTPClient.send(request, providerName: providerName)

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

        // Make a test request to the speak endpoint with minimal payload
        var urlComponents = URLComponents(string: "\(apiBaseURL)/speak")!
        urlComponents.queryItems = [
            URLQueryItem(name: "model", value: "aura-asteria-en")
        ]

        var request = URLRequest(url: urlComponents.url!)
        request.httpMethod = "POST"
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Minimal test payload
        let testBody: [String: Any] = [
            "text": "test"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: testBody)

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
}
