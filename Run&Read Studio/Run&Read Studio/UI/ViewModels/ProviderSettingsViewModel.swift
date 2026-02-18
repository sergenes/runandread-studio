//
//  ProviderSettingsViewModel.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import Combine
import OSLog

@MainActor
class ProviderSettingsViewModel: ObservableObject {
    private let logger = Logger.app
    private let providerManager: ProviderManager
    private var cancellables = Set<AnyCancellable>()

    @Published var providers: [TTSProviderAdapter] = []
    @Published var selectedProviderId: String?
    @Published var apiKey: String = ""
    @Published var isValidating: Bool = false
    @Published var validationMessage: String?
    @Published var validationSuccess: Bool = false

    @Published var availableVoices: [Voice] = []
    @Published var selectedVoiceId: String?
    @Published var isLoadingVoices: Bool = false

    @Published var voiceSpeed: Double = 1.0
    @Published var audioFormat: String = "mp3"

    // Provider-specific settings
    @Published var openAIModel: String = "tts-1"
    @Published var elevenLabsStability: Double = 0.5
    @Published var elevenLabsSimilarityBoost: Double = 0.75
    @Published var elevenLabsStyle: Double = 0.0
    @Published var elevenLabsUseSpeakerBoost: Bool = true

    init(providerManager: ProviderManager = .shared) {
        self.providerManager = providerManager

        // Observe provider manager updates
        providerManager.objectWillChange
            .sink { [weak self] _ in
                self?.loadProviders()
            }
            .store(in: &cancellables)

        loadProviders()
    }

    // MARK: - Provider Management

    private func loadProviders() {
        providers = providerManager.availableProviders

        if selectedProviderId == nil, let firstProvider = providers.first {
            selectedProviderId = firstProvider.providerId
        }

        // Load API key status
        if let providerId = selectedProviderId {
            loadAPIKeyStatus(for: providerId)
        }
    }

    func selectProvider(_ providerId: String) {
        selectedProviderId = providerId
        loadAPIKeyStatus(for: providerId)
        availableVoices = []
        selectedVoiceId = nil
    }

    private func loadAPIKeyStatus(for providerId: String) {
        if let config = providerManager.getConfiguration(for: providerId) {
            apiKey = "" // Don't display stored keys for security
            validationMessage = config.validationStatus == .valid ? "API key validated" : nil
            validationSuccess = config.validationStatus == .valid
        }
    }

    // MARK: - API Key Management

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
            // Save key first if provided
            if !apiKey.isEmpty {
                try providerManager.saveAPIKey(apiKey, for: providerId)
            }

            let isValid = try await providerManager.validateProvider(providerId)

            validationMessage = isValid ? "API key is valid!" : "API key validation failed"
            validationSuccess = isValid

            if isValid {
                apiKey = "" // Clear input after successful validation
            }

            logger.info("API key validation for \(providerId): \(isValid ? "success" : "failed")")
        } catch {
            validationMessage = "Validation error: \(error.localizedDescription)"
            validationSuccess = false
            logger.error("API key validation error: \(error)")
        }

        isValidating = false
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
            availableVoices = []
            selectedVoiceId = nil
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

        isLoadingVoices = true

        do {
            let voices = try await providerManager.fetchVoices(for: providerId)
            availableVoices = voices

            if selectedVoiceId == nil, let firstVoice = voices.first {
                selectedVoiceId = firstVoice.id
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
        guard let providerId = selectedProviderId else {
            return [:]
        }

        var settings: [String: String] = [
            "speed": String(voiceSpeed),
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
        guard let providerId = selectedProviderId,
              let voiceId = selectedVoiceId else {
            return nil
        }

        return GenerationProfile(
            providerId: providerId,
            voiceId: voiceId,
            voiceRate: voiceSpeed,
            audioFormat: audioFormat,
            settings: currentSettings()
        )
    }
}
