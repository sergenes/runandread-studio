//
//  ProviderManager.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import OSLog

/// Central manager for all TTS providers (both local and cloud)
@MainActor
@Observable
class ProviderManager {
    static let shared = ProviderManager()

    private let logger = Logger.tts

    // In-memory per-session cache to avoid refetching voice lists repeatedly.
    private var voiceCache: [String: [Voice]] = [:]

    // Cloud providers
    private(set) var cloudProviders: [String: TTSProviderAdapter] = [:]

    // Local providers
    private(set) var localProviders: [String: LocalProviderAdapter] = [:]

    private(set) var configurations: [String: ProviderConfiguration] = [:]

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
        let deepgram = DeepgramProvider()

        cloudProviders[openai.providerId] = openai
        cloudProviders[elevenlabs.providerId] = elevenlabs
        cloudProviders[deepgram.providerId] = deepgram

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

            // Try to load persisted configuration first
            if let savedConfig = PreferencesManager.shared.loadProviderConfiguration(for: providerId) {
                // Update hasAPIKey status (it may have changed)
                var config = savedConfig
                config.hasAPIKey = hasAPIKey
                config.isEnabled = hasAPIKey
                configurations[providerId] = config
                logger.info("Loaded saved configuration for \(providerId), validation status: \(config.validationStatus.rawValue)")
            } else {
                // Create new configuration
                configurations[providerId] = ProviderConfiguration(
                    providerId: providerId,
                    displayName: provider.providerName,
                    hasAPIKey: hasAPIKey,
                    isEnabled: hasAPIKey
                )
            }
        }
    }

    func updateConfiguration(_ configuration: ProviderConfiguration) {
        configurations[configuration.providerId] = configuration

        // Persist to preferences
        PreferencesManager.shared.setProviderEnabled(configuration.isEnabled, for: configuration.providerId)
        PreferencesManager.shared.saveProviderConfiguration(configuration)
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
        // A pasted key often carries a trailing newline, which breaks the auth header
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            throw KeychainError.invalidData
        }
        try KeychainManager.shared.saveAPIKey(trimmedKey, for: providerId)

        if var config = configurations[providerId] {
            config.hasAPIKey = true
            config.validationStatus = .notValidated
            configurations[providerId] = config
        }

        // Voices may have been previously fetched with an old/invalid key.
        voiceCache.removeValue(forKey: providerId)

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

            // Persist the updated configuration
            PreferencesManager.shared.saveProviderConfiguration(config)
        }

        voiceCache.removeValue(forKey: providerId)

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

            // Persist the updated configuration
            PreferencesManager.shared.saveProviderConfiguration(config)
        }

        // If validation just changed, allow voices to be refetched if needed.
        voiceCache.removeValue(forKey: providerId)

        logger.info("Validation for \(providerId): \(isValid ? "success" : "failed")")

        return isValid
    }

    // MARK: - Voice Fetching

    func fetchVoices(for providerId: String) async throws -> [Voice] {
        if let cached = voiceCache[providerId] {
            return cached
        }

        // Check local providers first
        if let localProvider = localProviders[providerId] {
            let voices = localProvider.fetchVoices()
            voiceCache[providerId] = voices
            return voices
        }

        // Then check cloud providers
        if let cloudProvider = cloudProviders[providerId] {
            let voices = try await cloudProvider.fetchVoices()
            voiceCache[providerId] = voices
            return voices
        }

        throw ProviderError.invalidResponse
    }

    // Synchronous voice fetching for local providers
    /// Forget cached voices, for example after the user installed system voices
    func invalidateVoiceCache(for providerId: String) {
        voiceCache.removeValue(forKey: providerId)
    }

    func fetchLocalVoices(for providerId: String) -> [Voice] {
        if let cached = voiceCache[providerId] {
            return cached
        }
        let voices = localProviders[providerId]?.fetchVoices() ?? []
        voiceCache[providerId] = voices
        return voices
    }
}
