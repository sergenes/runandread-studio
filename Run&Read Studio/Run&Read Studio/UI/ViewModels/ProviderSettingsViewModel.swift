//
//  ProviderSettingsViewModel.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import Combine
import OSLog

enum ProviderType {
    case local
    case cloud
}

@MainActor
class ProviderSettingsViewModel: ObservableObject {
    private let logger = Logger.app
    private let providerManager: ProviderManager
    private var cancellables = Set<AnyCancellable>()

    // Provider selection
    @Published var selectedProviderType: ProviderType = .local
    @Published var selectedProviderId: String?

    // Local providers
    @Published var localProviders: [LocalProviderAdapter] = []
    @Published var localVoices: [Voice] = []
    @Published var selectedLocalVoiceId: String?

    // Local TTS settings
    @Published var localVoiceRate: Float = 1.0
    @Published var localVoicePitch: Float = 0.0
    @Published var localVoiceVolume: Float = 0.8

    // Cloud providers
    @Published var cloudProviders: [TTSProviderAdapter] = []
    @Published var cloudVoices: [Voice] = []
    @Published var selectedCloudVoiceId: String?

    // API key management (cloud only)
    @Published var apiKey: String = ""
    @Published var isValidating: Bool = false
    @Published var validationMessage: String?
    @Published var validationSuccess: Bool = false
    @Published var isLoadingVoices: Bool = false
    @Published var hasStoredKey: Bool = false
    @Published var isAPIKeyReadOnly: Bool = false
    @Published var showDeleteConfirmation: Bool = false

    // Cloud TTS settings
    @Published var cloudVoiceSpeed: Double = 1.0
    @Published var audioFormat: String = "mp3"

    // Provider-specific settings (cloud)
    @Published var openAIModel: String = "tts-1"
    @Published var elevenLabsStability: Double = 0.5
    @Published var elevenLabsSimilarityBoost: Double = 0.75
    @Published var elevenLabsStyle: Double = 0.0
    @Published var elevenLabsUseSpeakerBoost: Bool = true

    // UI state
    @Published var premiumSectionExpanded: Bool = false

    // Computed properties for unified access (for SampleGenerationView compatibility)
    var allProviders: [any TTSProviderProtocol] {
        var providers: [any TTSProviderProtocol] = []
        providers.append(contentsOf: localProviders.map { $0 as any TTSProviderProtocol })
        providers.append(contentsOf: cloudProviders.map { $0 as any TTSProviderProtocol })
        return providers
    }

    var availableVoices: [Voice] {
        if selectedProviderType == .local {
            return localVoices
        } else {
            return cloudVoices
        }
    }

    var selectedVoiceId: String? {
        get {
            if selectedProviderType == .local {
                return selectedLocalVoiceId
            } else {
                return selectedCloudVoiceId
            }
        }
        set {
            if selectedProviderType == .local {
                selectedLocalVoiceId = newValue
            } else {
                selectedCloudVoiceId = newValue
            }
        }
    }

    var voiceSpeed: Double {
        get {
            if selectedProviderType == .local {
                return Double(localVoiceRate)
            } else {
                return cloudVoiceSpeed
            }
        }
        set {
            if selectedProviderType == .local {
                localVoiceRate = Float(newValue)
            } else {
                cloudVoiceSpeed = newValue
            }
        }
    }

    init(providerManager: ProviderManager = .shared) {
        self.providerManager = providerManager

        // Observe provider manager updates
        providerManager.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.loadProviders()
                }
            }
            .store(in: &cancellables)

        loadProviders()
        loadDefaultProvider()
    }

    // MARK: - Provider Management

    private func loadProviders() {
        localProviders = providerManager.availableLocalProviders
        cloudProviders = providerManager.availableCloudProviders
    }

    private func loadDefaultProvider() {
        // Load default provider from preferences (Apple TTS by default)
        let defaultId = PreferencesManager.shared.defaultProviderId ?? "apple-tts"

        if providerManager.isLocalProvider(defaultId) {
            selectedProviderType = .local
            selectedProviderId = defaultId
            loadLocalProviderSettings()
        } else {
            selectedProviderType = .cloud
            selectedProviderId = defaultId
            loadCloudProviderSettings()
        }
    }

    func selectLocalProvider(_ providerId: String) {
        Task { @MainActor in
            selectedProviderType = .local
            selectedProviderId = providerId
            loadLocalProviderSettings()

            PreferencesManager.shared.defaultProviderId = providerId
        }
    }

    func selectCloudProvider(_ providerId: String) {
        Task { @MainActor in
            selectedProviderType = .cloud
            selectedProviderId = providerId
            loadCloudProviderSettings()

            PreferencesManager.shared.defaultProviderId = providerId
        }
    }

    /// Unified method to select any provider (local or cloud)
    func selectProvider(_ providerId: String) {
        if providerManager.isLocalProvider(providerId) {
            selectLocalProvider(providerId)
        } else {
            selectCloudProvider(providerId)
        }
    }

    // MARK: - Local Provider Settings

    private func loadLocalProviderSettings() {
        guard let providerId = selectedProviderId,
              providerManager.isLocalProvider(providerId) else {
            return
        }

        Task { @MainActor in
            // Load voices synchronously (local providers)
            localVoices = providerManager.fetchLocalVoices(for: providerId)

            if selectedLocalVoiceId == nil, let firstVoice = localVoices.first {
                selectedLocalVoiceId = firstVoice.id
            }

            logger.info("Loaded \(self.localVoices.count) local voices for \(providerId)")
        }
    }

    // MARK: - Cloud Provider Settings

    private func loadCloudProviderSettings() {
        guard let providerId = selectedProviderId,
              !providerManager.isLocalProvider(providerId) else {
            return
        }

        Task { @MainActor in
            // Load API key status
            if let config = providerManager.getConfiguration(for: providerId) {
                // Check if key is stored
                hasStoredKey = (try? KeychainManager.shared.loadAPIKey(for: providerId)) != nil

                if hasStoredKey, let storedKey = try? KeychainManager.shared.loadAPIKey(for: providerId) {
                    // Show prefix of stored key (first 10 chars)
                    let prefix = String(storedKey.prefix(10))
                    apiKey = "\(prefix)..."
                    isAPIKeyReadOnly = true
                } else {
                    apiKey = ""
                    isAPIKeyReadOnly = false
                }

                validationMessage = config.validationStatus == .valid ? "API key validated" : nil
                validationSuccess = config.validationStatus == .valid
            } else {
                hasStoredKey = false
                isAPIKeyReadOnly = false
                apiKey = ""
            }

            // Clear cloud voices (will be loaded on demand)
            cloudVoices = []
            selectedCloudVoiceId = nil
        }
    }

    // MARK: - API Key Management (Cloud Only)

    func saveAPIKey() {
        guard let providerId = selectedProviderId, !apiKey.isEmpty else {
            return
        }

        do {
            try providerManager.saveAPIKey(apiKey, for: providerId)
            validationMessage = "API key saved"
            logger.info("API key saved for \(providerId)")
        } catch {
            validationMessage = "Failed to save API key: \(error.localizedDescription)"
            validationSuccess = false
            logger.error("Failed to save API key: \(error)")
        }
    }

    func validateAPIKey() async {
        guard let providerId = selectedProviderId else {
            return
        }

        isValidating = true
        validationMessage = nil
        validationSuccess = false

        do {
            // Save key first if provided and not read-only
            if !apiKey.isEmpty && !isAPIKeyReadOnly {
                try providerManager.saveAPIKey(apiKey, for: providerId)
            }

            let isValid = try await providerManager.validateProvider(providerId)

            validationMessage = isValid ? "API key is valid!" : "API key validation failed"
            validationSuccess = isValid

            if isValid {
                hasStoredKey = true
                isAPIKeyReadOnly = true
                // Show prefix of stored key
                if let storedKey = try? KeychainManager.shared.loadAPIKey(for: providerId) {
                    let prefix = String(storedKey.prefix(10))
                    apiKey = "\(prefix)..."
                }
            }

            logger.info("API key validation for \(providerId): \(isValid ? "success" : "failed")")
        } catch {
            validationMessage = "Validation error: \(error.localizedDescription)"
            validationSuccess = false
            logger.error("API key validation error: \(error)")
        }

        isValidating = false
    }

    func confirmDeleteAPIKey() {
        showDeleteConfirmation = true
    }

    func deleteAPIKey() {
        guard let providerId = selectedProviderId else {
            return
        }

        do {
            try providerManager.deleteAPIKey(for: providerId)
            apiKey = ""
            validationMessage = "API key deleted"
            validationSuccess = false
            hasStoredKey = false
            isAPIKeyReadOnly = false
            cloudVoices = []
            selectedCloudVoiceId = nil
            showDeleteConfirmation = false
            logger.info("API key deleted for \(providerId)")
        } catch {
            validationMessage = "Failed to delete API key: \(error.localizedDescription)"
            logger.error("Failed to delete API key: \(error)")
        }
    }

    // MARK: - Voice Management

    func loadVoices() async {
        guard let providerId = selectedProviderId else {
            return
        }

        // Local providers load voices synchronously
        if providerManager.isLocalProvider(providerId) {
            loadLocalProviderSettings()
            return
        }

        // Cloud providers load voices asynchronously
        isLoadingVoices = true

        do {
            let voices = try await providerManager.fetchVoices(for: providerId)
            cloudVoices = voices

            if selectedCloudVoiceId == nil, let firstVoice = voices.first {
                selectedCloudVoiceId = firstVoice.id
            }

            logger.info("Loaded \(voices.count) voices for \(providerId)")
        } catch {
            validationMessage = "Failed to load voices: \(error.localizedDescription)"
            logger.error("Failed to load voices: \(error)")
        }

        isLoadingVoices = false
    }

    // MARK: - Settings Export

    func currentSettings() -> [String: String] {
        if selectedProviderType == .local {
            return currentLocalSettings().toDictionary()
        } else {
            return currentCloudSettings()
        }
    }

    func currentLocalSettings() -> LocalTTSSettings {
        LocalTTSSettings(
            rate: localVoiceRate,
            pitch: localVoicePitch,
            volume: localVoiceVolume
        )
    }

    func currentCloudSettings() -> [String: String] {
        guard let providerId = selectedProviderId else {
            return [:]
        }

        var settings: [String: String] = [
            "speed": String(cloudVoiceSpeed),
            "response_format": audioFormat
        ]

        // Add provider-specific settings
        switch providerId {
        case "openai":
            settings["model"] = openAIModel

        case "elevenlabs":
            settings["stability"] = String(elevenLabsStability)
            settings["similarity_boost"] = String(elevenLabsSimilarityBoost)
            settings["style"] = String(elevenLabsStyle)
            settings["use_speaker_boost"] = String(elevenLabsUseSpeakerBoost)

        default:
            break
        }

        return settings
    }

    func currentGenerationProfile() -> GenerationProfile? {
        guard let providerId = selectedProviderId else {
            return nil
        }

        let voiceId: String?
        let voiceRate: Double

        if selectedProviderType == .local {
            voiceId = selectedLocalVoiceId
            voiceRate = Double(localVoiceRate)
        } else {
            voiceId = selectedCloudVoiceId
            voiceRate = cloudVoiceSpeed
        }

        guard let voiceId = voiceId else {
            return nil
        }

        return GenerationProfile(
            providerId: providerId,
            voiceId: voiceId,
            voiceRate: voiceRate,
            audioFormat: audioFormat,
            settings: currentSettings()
        )
    }
}
