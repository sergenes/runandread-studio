//
//  ProviderConfiguration.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

/// Entity representing provider configuration and credentials
struct ProviderConfiguration: Codable, Identifiable {
    let id: UUID
    let providerId: String
    var displayName: String
    var hasAPIKey: Bool
    var isEnabled: Bool
    var lastValidated: Date?
    var validationStatus: ValidationStatus
    var defaultVoiceId: String?
    var defaultSettings: [String: String]

    init(
        id: UUID = UUID(),
        providerId: String,
        displayName: String,
        hasAPIKey: Bool = false,
        isEnabled: Bool = false,
        lastValidated: Date? = nil,
        validationStatus: ValidationStatus = .notValidated,
        defaultVoiceId: String? = nil,
        defaultSettings: [String: String] = [:]
    ) {
        self.id = id
        self.providerId = providerId
        self.displayName = displayName
        self.hasAPIKey = hasAPIKey
        self.isEnabled = isEnabled
        self.lastValidated = lastValidated
        self.validationStatus = validationStatus
        self.defaultVoiceId = defaultVoiceId
        self.defaultSettings = defaultSettings
    }

    enum ValidationStatus: String, Codable {
        case notValidated
        case valid
        case invalid
        case expired
    }
}
