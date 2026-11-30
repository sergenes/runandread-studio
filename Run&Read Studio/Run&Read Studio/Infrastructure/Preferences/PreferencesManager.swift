//
//  PreferencesManager.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import OSLog

/// Manages user preferences and UI state using UserDefaults
class PreferencesManager {
    static let shared = PreferencesManager()
    
    private let defaults = UserDefaults.standard
    private let logger = Logger.app
    
    private init() {}
    
    // MARK: - Keys
    
    private enum Keys {
        static let defaultProviderId = "defaultProviderId"
        static let defaultVoiceId = "defaultVoiceId"
        static let defaultVoiceRate = "defaultVoiceRate"
        static let concurrencyLimit = "concurrencyLimit"
        static let lastViewedBookId = "lastViewedBookId"
        static let librarySortOrder = "librarySortOrder"
        static let normalizationPreset = "normalizationPreset"
        static let providerEnabledPrefix = "provider.enabled."
        static let voiceSelectionPrefix = "provider.voice."
        static let providerConfigurationsPrefix = "provider.config."
    }
    
    // MARK: - Provider Settings
    
    var defaultProviderId: String? {
        get { defaults.string(forKey: Keys.defaultProviderId) }
        set { defaults.set(newValue, forKey: Keys.defaultProviderId) }
    }
    
    var defaultVoiceId: String? {
        get { defaults.string(forKey: Keys.defaultVoiceId) }
        set { defaults.set(newValue, forKey: Keys.defaultVoiceId) }
    }
    
    var defaultVoiceRate: Double {
        get { 
            let value = defaults.double(forKey: Keys.defaultVoiceRate)
            return value > 0 ? value : 1.0
        }
        set { defaults.set(newValue, forKey: Keys.defaultVoiceRate) }
    }
    
    // MARK: - Processing Settings

    /// Maximum number of concurrent segment synthesis tasks
    /// Default: 3 for cloud providers, 1 for local providers (to prevent audio glitches)
    var concurrencyLimit: Int {
        get {
            let value = defaults.integer(forKey: Keys.concurrencyLimit)
            return value > 0 ? value : 3
        }
        set {
            let clampedValue = max(1, min(newValue, 10)) // 1-10 range
            defaults.set(clampedValue, forKey: Keys.concurrencyLimit)
        }
    }

    /// Get recommended concurrency limit for a specific provider
    func recommendedConcurrency(for providerId: String) -> Int {
        // Local providers should use concurrency of 1 to avoid audio issues
        if providerId.starts(with: "apple-") || providerId.starts(with: "local-") {
            return 1
        }
        // Cloud providers can handle more concurrency
        return concurrencyLimit
    }
    
    // MARK: - UI State
    
    var lastViewedBookId: UUID? {
        get {
            guard let string = defaults.string(forKey: Keys.lastViewedBookId) else { return nil }
            return UUID(uuidString: string)
        }
        set {
            defaults.set(newValue?.uuidString, forKey: Keys.lastViewedBookId)
        }
    }
    
    var librarySortOrder: LibrarySortOrder {
        get {
            guard let rawValue = defaults.string(forKey: Keys.librarySortOrder),
                  let order = LibrarySortOrder(rawValue: rawValue) else {
                return .dateImportedDescending
            }
            return order
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.librarySortOrder) }
    }
    
    var normalizationPreset: String {
        get { defaults.string(forKey: Keys.normalizationPreset) ?? "narrationFriendly" }
        set { defaults.set(newValue, forKey: Keys.normalizationPreset) }
    }

    // MARK: - Provider State

    func setProviderEnabled(_ enabled: Bool, for providerId: String) {
        defaults.set(enabled, forKey: Keys.providerEnabledPrefix + providerId)
    }

    func isProviderEnabled(_ providerId: String) -> Bool {
        defaults.bool(forKey: Keys.providerEnabledPrefix + providerId)
    }

    // MARK: - Provider Configuration Persistence

    func saveProviderConfiguration(_ configuration: ProviderConfiguration) {
        let key = Keys.providerConfigurationsPrefix + configuration.providerId
        do {
            let data = try JSONEncoder().encode(configuration)
            defaults.set(data, forKey: key)
            logger.info("Saved configuration for provider: \(configuration.providerId)")
        } catch {
            logger.error("Failed to save provider configuration: \(error)")
        }
    }

    func loadProviderConfiguration(for providerId: String) -> ProviderConfiguration? {
        let key = Keys.providerConfigurationsPrefix + providerId
        guard let data = defaults.data(forKey: key) else {
            return nil
        }

        do {
            let configuration = try JSONDecoder().decode(ProviderConfiguration.self, from: data)
            return configuration
        } catch {
            logger.error("Failed to load provider configuration: \(error)")
            return nil
        }
    }

    // MARK: - Voice Selection Per Provider

    /// The voice and sliders last used with one provider. Each provider keeps its own,
    /// so switching between Apple and a cloud provider brings back what was set there.
    struct VoiceSelection: Codable, Equatable {
        var voiceId: String?
        var settings: [String: String] = [:]
    }

    func saveVoiceSelection(_ selection: VoiceSelection, for providerId: String) {
        guard let data = try? JSONEncoder().encode(selection) else { return }
        defaults.set(data, forKey: Keys.voiceSelectionPrefix + providerId)
    }

    func loadVoiceSelection(for providerId: String) -> VoiceSelection? {
        guard let data = defaults.data(forKey: Keys.voiceSelectionPrefix + providerId) else { return nil }
        return try? JSONDecoder().decode(VoiceSelection.self, from: data)
    }

    // MARK: - Reset
    
    func resetToDefaults() {
        let domain = Bundle.main.bundleIdentifier!
        defaults.removePersistentDomain(forName: domain)
        logger.info("Reset preferences to defaults")
    }
}

// MARK: - Supporting Types

enum LibrarySortOrder: String {
    case titleAscending
    case titleDescending
    case authorAscending
    case authorDescending
    case dateImportedAscending
    case dateImportedDescending
}
