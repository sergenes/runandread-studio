//
//  ProviderSettingsViewModel.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import AVFoundation
import OSLog

enum ProviderType {
    case local
    case cloud
}

@MainActor
@Observable
class ProviderSettingsViewModel {
    private let logger = Logger.app
    private let providerManager: ProviderManager
    private nonisolated(unsafe) var providerObservationTask: Task<Void, Never>?

    // Provider selection
    var selectedProviderType: ProviderType = .local
    var selectedProviderId: String?

    // Local providers
    var localProviders: [LocalProviderAdapter] = []
    var localVoices: [Voice] = []
    var selectedLocalVoiceId: String? { didSet { persistSelection() } }

    // Local TTS settings
    var localVoiceRate: Float = 1.0 { didSet { persistSelection() } }
    var localVoicePitch: Float = 0.0 { didSet { persistSelection() } }
    var localVoiceVolume: Float = 0.8 { didSet { persistSelection() } }

    // Cloud providers
    var cloudProviders: [TTSProviderAdapter] = []
    var cloudVoices: [Voice] = []
    var selectedCloudVoiceId: String? { didSet { persistSelection() } }

    // API key management (cloud only)
    var apiKey: String = ""
    var isValidating: Bool = false
    var validationMessage: String?
    var validationSuccess: Bool = false
    var isLoadingVoices: Bool = false
    var hasStoredKey: Bool = false
    var isAPIKeyReadOnly: Bool = false
    var showDeleteConfirmation: Bool = false

    // Cloud TTS settings
    var cloudVoiceSpeed: Double = 1.0 { didSet { persistSelection() } }
    var audioFormat: String = "mp3"

    // Provider-specific settings (cloud)
    var openAIModel: String = "tts-1" { didSet { persistSelection() } }
    var elevenLabsStability: Double = 0.5 { didSet { persistSelection() } }
    var elevenLabsSimilarityBoost: Double = 0.75 { didSet { persistSelection() } }
    var elevenLabsStyle: Double = 0.0 { didSet { persistSelection() } }
    var elevenLabsUseSpeakerBoost: Bool = true { didSet { persistSelection() } }

    // UI state
    var premiumSectionExpanded: Bool = false

    /// Whether voice loading should be allowed for the currently selected provider.
    /// Note: OpenAI voices are static and can be listed without testing the key.
    var canLoadVoices: Bool {
        guard let providerId = selectedProviderId else { return false }
        if providerManager.isLocalProvider(providerId) { return true }
        if providerId == "openai" { return true }
        return hasStoredKey
    }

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

    // MARK: - Remembering the selection

    // The view model is created anew every time the settings or the sample sheet opens.
    // Only the provider used to be saved, so the voice and every slider came back as defaults.

    private var isRestoring = false
    /// A book's own profile, when the sheet was opened for a book that already has one
    private var preferredProfile: GenerationProfile?

    private func persistSelection() {
        guard !isRestoring, let providerId = selectedProviderId else { return }
        let isLocal = providerManager.isLocalProvider(providerId)
        // Nothing to remember before the voices of this provider are loaded
        guard (isLocal && selectedProviderType == .local && !localVoices.isEmpty)
                || (!isLocal && selectedProviderType == .cloud && !cloudVoices.isEmpty) else { return }
        let voiceId = isLocal ? selectedLocalVoiceId : selectedCloudVoiceId
        guard availableVoices.contains(where: { $0.id == voiceId }) else { return }
        var settings = isLocal ? [
            "rate": String(localVoiceRate),
            "pitch": String(localVoicePitch),
            "volume": String(localVoiceVolume)
        ] : currentCloudSettings()
        if !isLocal {
            settings["speed"] = String(cloudVoiceSpeed)
        }
        PreferencesManager.shared.saveVoiceSelection(
            PreferencesManager.VoiceSelection(voiceId: voiceId, settings: settings), for: providerId)
    }

    /// Brings back the voice and sliders for the selected provider, once its voices are known.
    /// A book's own profile wins over what was last used in general.
    private func restoreSelection() {
        guard let providerId = selectedProviderId else { return }
        let saved: PreferencesManager.VoiceSelection?
        if let profile = preferredProfile, profile.providerId == providerId {
            var settings = profile.settings
            settings["speed"] = String(profile.voiceRate)
            if settings["rate"] == nil {
                settings["rate"] = String(profile.voiceRate)
            }
            saved = PreferencesManager.VoiceSelection(voiceId: profile.voiceId, settings: settings)
        } else {
            saved = PreferencesManager.shared.loadVoiceSelection(for: providerId)
        }

        isRestoring = true
        defer {
            isRestoring = false
            persistSelection()
        }

        let isLocal = providerManager.isLocalProvider(providerId)
        if let settings = saved?.settings {
            func double(_ key: String) -> Double? { settings[key].flatMap(Double.init) }
            if isLocal {
                if let rate = double("rate") { localVoiceRate = Float(rate) }
                if let pitch = double("pitch") { localVoicePitch = Float(pitch) }
                if let volume = double("volume") { localVoiceVolume = Float(volume) }
            } else {
                if let speed = double("speed") { cloudVoiceSpeed = speed }
                if let model = settings["model"], providerId == "openai" { openAIModel = model }
                if let value = double("stability") { elevenLabsStability = value }
                if let value = double("similarity_boost") { elevenLabsSimilarityBoost = value }
                if let value = double("style") { elevenLabsStyle = value }
                if let value = settings["use_speaker_boost"] { elevenLabsUseSpeakerBoost = value == "true" }
            }
        }

        let voices = availableVoices
        if let voiceId = saved?.voiceId, voices.contains(where: { $0.id == voiceId }) {
            selectedVoiceId = voiceId
        } else if !voices.contains(where: { $0.id == selectedVoiceId }) {
            // Also clears a voice id left over from another provider
            selectedVoiceId = nil
        }
        syncVoiceLanguage()
    }

    /// Opens with the provider, voice and sliders of `profile` (a book's saved generation profile).
    func use(profile: GenerationProfile?) {
        guard let profile else { return }
        preferredProfile = profile
        if profile.providerId != selectedProviderId {
            selectProvider(profile.providerId)
        } else if !availableVoices.isEmpty {
            restoreSelection()
        }
    }

    // MARK: - Language first, then voice

    /// Language code chosen in the voice section ("en", "ru"). The voice list shows this language only.
    var selectedVoiceLanguage: String? {
        didSet {
            guard selectedVoiceLanguage != oldValue, let selectedVoiceLanguage else { return }
            UserDefaults.standard.set(selectedVoiceLanguage, forKey: Self.voiceLanguageKey)
        }
    }

    private static let voiceLanguageKey = "voiceLanguage"

    /// Languages covered by the voices of the selected provider
    var voiceLanguages: [VoiceCatalog.Language] {
        VoiceCatalog.languages(in: availableVoices)
    }

    /// A language step only helps when there is more than one to choose from
    var showsLanguagePicker: Bool {
        voiceLanguages.count > 1
    }

    /// Voices of the chosen language, best first
    var filteredVoices: [Voice] {
        let language = showsLanguagePicker ? selectedVoiceLanguage : nil
        return VoiceCatalog.voices(availableVoices, inLanguage: language)
    }

    /// Apple voices only: the chosen language has nothing better than the preinstalled voices
    var needsBetterVoiceHint: Bool {
        selectedProviderType == .local && !VoiceCatalog.hasHighQualityVoice(filteredVoices)
    }

    var selectedLanguageName: String {
        voiceLanguages.first { $0.code == selectedVoiceLanguage }?.displayName ?? "this language"
    }

    /// The user picked a language: show its voices and select the best one
    func selectVoiceLanguage(_ code: String?) {
        selectedVoiceLanguage = code
        if !filteredVoices.contains(where: { $0.id == selectedVoiceId }) {
            selectedVoiceId = bestVoice(in: filteredVoices)?.id
        }
    }

    /// Keeps language and voice consistent after voices load or the provider changes.
    /// A voice that is already selected decides the language, so a saved choice is never overridden.
    private func syncVoiceLanguage() {
        let languages = voiceLanguages
        guard !languages.isEmpty else {
            // Voices without a language (OpenAI): nothing to filter, but still select one
            if !availableVoices.contains(where: { $0.id == selectedVoiceId }) {
                selectedVoiceId = availableVoices.first?.id
            }
            return
        }
        let selectedVoice = availableVoices.first { $0.id == selectedVoiceId }
        selectedVoiceLanguage = VoiceCatalog.initialLanguage(
            saved: UserDefaults.standard.string(forKey: Self.voiceLanguageKey),
            selectedVoice: selectedVoice,
            available: languages,
            systemLanguage: Locale.current.identifier)
        if !filteredVoices.contains(where: { $0.id == selectedVoiceId }) {
            selectedVoiceId = bestVoice(in: filteredVoices)?.id
        }
    }

    /// System voices: best quality first, the user's own region ahead of others.
    /// Cloud voices keep the provider's order.
    private func bestVoice(in voices: [Voice]) -> Voice? {
        guard selectedProviderType == .local else { return voices.first }
        return VoiceCatalog.sorted(voices, preferredLanguage: Locale.current.identifier).first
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

    init() {
        self.providerManager = .shared

        loadProviders()
        loadDefaultProvider()

        // Start observing provider manager updates
        startObservingProviderManager()
    }

    nonisolated deinit {
        providerObservationTask?.cancel()
    }

    private func startObservingProviderManager() {
        // Voices downloaded in System Settings while the app runs show up without a relaunch
        providerObservationTask = Task { @MainActor [weak self] in
            let changes = NotificationCenter.default
                .notifications(named: AVSpeechSynthesizer.availableVoicesDidChangeNotification)
                .map { _ in () }

            for await _ in changes {
                self?.reloadLocalVoices()
            }
        }
    }

    /// Refresh providers from manager (call this when provider manager state changes)
    func refreshProviders() {
        loadProviders()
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
            Task {
                await loadCloudProviderSettings()
            }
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
            await loadCloudProviderSettings()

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

            // The saved voice if there is one, otherwise the best voice for the language
            restoreSelection()

            logger.info("Loaded \(self.localVoices.count) local voices for \(providerId)")
        }
    }

    private func reloadLocalVoices() {
        for provider in localProviders {
            providerManager.invalidateVoiceCache(for: provider.providerId)
        }

        guard selectedProviderType == .local, let providerId = selectedProviderId else { return }

        localVoices = providerManager.fetchLocalVoices(for: providerId)

        // Keep the selection unless that voice was removed
        if !localVoices.contains(where: { $0.id == selectedLocalVoiceId }) {
            isRestoring = true
            selectedLocalVoiceId = nil
            isRestoring = false
        }
        // A voice downloaded just now may be the first good one for the chosen language
        syncVoiceLanguage()
    }

    // MARK: - Cloud Provider Settings

    private func loadCloudProviderSettings() async {
        guard let providerId = selectedProviderId,
              !providerManager.isLocalProvider(providerId) else {
            return
        }

        // Load API key status
        if let config = providerManager.getConfiguration(for: providerId) {
            // Check if key is stored
            hasStoredKey = KeychainManager.shared.hasAPIKey(for: providerId)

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

            // Auto-load voices whenever the provider can load them (per-session cached in ProviderManager).
            if canLoadVoices {
                await loadVoices()
            }
        } else {
            hasStoredKey = false
            isAPIKeyReadOnly = false
            apiKey = ""
            validationSuccess = false
        }

        // Clear cloud voices only if the provider can't load them (e.g. missing API key).
        if !canLoadVoices {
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

        guard canLoadVoices else {
            validationMessage = "Configure provider settings first"
            return
        }

        // Cloud providers load voices asynchronously
        isLoadingVoices = true

        do {
            let voices = try await providerManager.fetchVoices(for: providerId)
            cloudVoices = voices

            restoreSelection()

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
