//
//  KeychainManager.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import Security
import OSLog

/// Manages secure storage of API keys and credentials in the macOS Keychain
class KeychainManager {
    static let shared = KeychainManager()
    
    private let logger = Logger.app
    private let serviceName = "com.runandread.studio"
    
    private init() {}
    
    // MARK: - API Key Storage
    
    func saveAPIKey(_ key: String, for providerId: String) throws {
        let account = "tts.provider.\(providerId)"
        let data = key.data(using: .utf8)!
        
        // Delete existing key if present
        try? deleteAPIKey(for: providerId)
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked
        ]
        
        let status = SecItemAdd(query as CFDictionary, nil)
        
        guard status == errSecSuccess else {
            logger.error("Failed to save API key for \(providerId): \(status)")
            throw KeychainError.saveFailed(status)
        }
        
        logger.info("Saved API key for provider: \(providerId)")
    }
    
    func loadAPIKey(for providerId: String) throws -> String? {
        let account = "tts.provider.\(providerId)"
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        guard status == errSecSuccess else {
            if status == errSecItemNotFound {
                return nil
            }
            logger.error("Failed to load API key for \(providerId): \(status)")
            throw KeychainError.loadFailed(status)
        }
        
        guard let data = result as? Data,
              let key = String(data: data, encoding: .utf8) else {
            throw KeychainError.invalidData
        }
        
        return key
    }
    
    func deleteAPIKey(for providerId: String) throws {
        let account = "tts.provider.\(providerId)"
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: account
        ]
        
        let status = SecItemDelete(query as CFDictionary)
        
        guard status == errSecSuccess || status == errSecItemNotFound else {
            logger.error("Failed to delete API key for \(providerId): \(status)")
            throw KeychainError.deleteFailed(status)
        }
        
        logger.info("Deleted API key for provider: \(providerId)")
    }
    
    func hasAPIKey(for providerId: String) -> Bool {
        (try? loadAPIKey(for: providerId)) != nil
    }
}

// MARK: - Errors

enum KeychainError: LocalizedError {
    case saveFailed(OSStatus)
    case loadFailed(OSStatus)
    case deleteFailed(OSStatus)
    case invalidData
    
    var errorDescription: String? {
        switch self {
        case .saveFailed(let status):
            return "Failed to save to keychain (status: \(status))"
        case .loadFailed(let status):
            return "Failed to load from keychain (status: \(status))"
        case .deleteFailed(let status):
            return "Failed to delete from keychain (status: \(status))"
        case .invalidData:
            return "Invalid keychain data"
        }
    }
}
