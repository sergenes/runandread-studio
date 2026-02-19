//
//  ProviderManager.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import Combine
import OSLog

/// Central manager for all TTS providers (both local and cloud)
class ProviderManager: ObservableObject {
    static let shared = ProviderManager()

    private let logger = Logger.tts

    // Cloud providers
    @Published private(set) var cloudProviders: [String: TTSProviderAdapter] = [:]

    // Local providers
    @Published private(set) var localProviders: [String: LocalProviderAdapter] = [:]

    @Published private(set) var configurations: [String: ProviderConfiguration] = [:]

    private init() {
        registerProviders()
        loadConfigurations()
        setDefaultProvider()
    }

    // MARK: - Provider Registration

    private func registerProviders() {
        // Register local providers
        let appleTTS = AppleTTSProvider()
        localProviders[appleTTS.providerId] = appleTTS

        // Register cloud providers
        let openai = OpenAIProvider()
        let elevenlabs = ElevenLabsProvider()

        cloudProviders[openai.providerId] = openai
        cloudProviders[elevenlabs.providerId] = elevenlabs

        logger.info("Registered \(self.localProviders.count) local + \(self.cloudProviders.count) cloud TTS providers")
    }

    private func setDefaultProvider() {
        // Set Apple TTS as default if no default is set
        if PreferencesManager.shared.defaultProviderId == nil {
            PreferencesManager.shared.defaultProviderId = "apple-tts"
            logger.info("Set Apple TTS as default provider")
        }
    }

    // MARK: - Configuration Management

    private func loadConfigurations() {
        // Load local providers (always available, no API key needed)
        for (providerId, provider) in localProviders {
            configurations[providerId] = ProviderConfiguration(
                providerId: providerId,
                displayName: provider.providerName,
                hasAPIKey: false, // Local providers don't use API keys
                isEnabled: true, // Always enabled
                validationStatus: .valid // Always valid
            )
        }

        // Load cloud providers (require API keys)
        for (providerId, provider) in cloudProviders {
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

    func getLocalProvider(for providerId: String) -> LocalProviderAdapter? {
        localProviders[providerId]
    }

    func getCloudProvider(for providerId: String) -> TTSProviderAdapter? {
        cloudProviders[providerId]
    }

    func getConfiguration(for providerId: String) -> ProviderConfiguration? {
        configurations[providerId]
    }

    func isLocalProvider(_ providerId: String) -> Bool {
        localProviders[providerId] != nil
    }

    var availableLocalProviders: [LocalProviderAdapter] {
        Array(localProviders.values).sorted { $0.providerName < $1.providerName }
    }

    var availableCloudProviders: [TTSProviderAdapter] {
        Array(cloudProviders.values).sorted { $0.providerName < $1.providerName }
    }

    var enabledLocalProviders: [LocalProviderAdapter] {
        localProviders.values.filter { provider in
            configurations[provider.providerId]?.isEnabled == true
        }.sorted { $0.providerName < $1.providerName }
    }

    var enabledCloudProviders: [TTSProviderAdapter] {
        cloudProviders.values.filter { provider in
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
        // Only cloud providers need validation (local providers don't have API keys)
        guard let provider = cloudProviders[providerId] else {
            // If it's a local provider, always valid
            if localProviders[providerId] != nil {
                return true
            }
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
        // Check local providers first
        if let localProvider = localProviders[providerId] {
            return localProvider.fetchVoices()
        }

        // Then check cloud providers
        if let cloudProvider = cloudProviders[providerId] {
            return try await cloudProvider.fetchVoices()
        }

        throw ProviderError.invalidResponse
    }

    // Synchronous voice fetching for local providers
    func fetchLocalVoices(for providerId: String) -> [Voice] {
        localProviders[providerId]?.fetchVoices() ?? []
    }
}
