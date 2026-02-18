//
//  ProviderManager.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import OSLog

/// Central manager for all TTS providers
class ProviderManager: ObservableObject {
    static let shared = ProviderManager()

    private let logger = Logger.tts
    @Published private(set) var providers: [String: TTSProviderAdapter] = [:]
    @Published private(set) var configurations: [String: ProviderConfiguration] = [:]

    private init() {
        registerProviders()
        loadConfigurations()
    }

    // MARK: - Provider Registration

    private func registerProviders() {
        let openai = OpenAIProvider()
        let elevenlabs = ElevenLabsProvider()

        providers[openai.providerId] = openai
        providers[elevenlabs.providerId] = elevenlabs

        logger.info("Registered \(self.providers.count) TTS providers")
    }

    // MARK: - Configuration Management

    private func loadConfigurations() {
        // Load from preferences or create defaults
        for (providerId, provider) in providers {
            let hasAPIKey = KeychainManager.shared.hasAPIKey(for: providerId)

            configurations[providerId] = ProviderConfiguration(
                providerId: providerId,
                displayName: provider.providerName,
                hasAPIKey: hasAPIKey,
                isEnabled: hasAPIKey
            )
        }
    }

    func updateConfiguration(_ configuration: ProviderConfiguration) {
        configurations[configuration.providerId] = configuration
        objectWillChange.send()

        // Persist to preferences
        PreferencesManager.shared.setProviderEnabled(configuration.isEnabled, for: configuration.providerId)
    }

    // MARK: - Provider Access

    func getProvider(for providerId: String) -> TTSProviderAdapter? {
        providers[providerId]
    }

    func getConfiguration(for providerId: String) -> ProviderConfiguration? {
        configurations[providerId]
    }

    var availableProviders: [TTSProviderAdapter] {
        Array(providers.values).sorted { $0.providerName < $1.providerName }
    }

    var enabledProviders: [TTSProviderAdapter] {
        providers.values.filter { provider in
            configurations[provider.providerId]?.isEnabled == true
        }.sorted { $0.providerName < $1.providerName }
    }

    // MARK: - API Key Management

    func saveAPIKey(_ key: String, for providerId: String) throws {
        try KeychainManager.shared.saveAPIKey(key, for: providerId)

        if var config = configurations[providerId] {
            config.hasAPIKey = true
            config.validationStatus = .notValidated
            configurations[providerId] = config
            objectWillChange.send()
        }

        logger.info("Saved API key for provider: \(providerId)")
    }

    func deleteAPIKey(for providerId: String) throws {
        try KeychainManager.shared.deleteAPIKey(for: providerId)

        if var config = configurations[providerId] {
            config.hasAPIKey = false
            config.isEnabled = false
            config.validationStatus = .notValidated
            config.lastValidated = nil
            configurations[providerId] = config
            objectWillChange.send()
        }

        logger.info("Deleted API key for provider: \(providerId)")
    }

    // MARK: - Validation

    func validateProvider(_ providerId: String) async throws -> Bool {
        guard let provider = providers[providerId] else {
            throw ProviderError.invalidResponse
        }

        let isValid = try await provider.validateCredentials()

        if var config = configurations[providerId] {
            config.validationStatus = isValid ? .valid : .invalid
            config.lastValidated = Date()
            configurations[providerId] = config

            await MainActor.run {
                objectWillChange.send()
            }
        }

        logger.info("Validation for \(providerId): \(isValid ? "success" : "failed")")

        return isValid
    }

    // MARK: - Voice Fetching

    func fetchVoices(for providerId: String) async throws -> [Voice] {
        guard let provider = providers[providerId] else {
            throw ProviderError.invalidResponse
        }

        return try await provider.fetchVoices()
    }
}
