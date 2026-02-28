//
//  SampleGenerationService.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import OSLog

/// Service for generating TTS samples from book excerpts
class SampleGenerationService {
    private let logger = Logger.tts
    private let providerManager: ProviderManager
    private let textNormalizationService: TextNormalizationService

    init(
        providerManager: ProviderManager = .shared,
        textNormalizationService: TextNormalizationService = DefaultTextNormalizationService()
    ) {
        self.providerManager = providerManager
        self.textNormalizationService = textNormalizationService
    }

    // MARK: - Sample Generation

    /// Generate a sample audio from custom text
    /// - Parameters:
    ///   - customText: The text to synthesize
    ///   - providerId: TTS provider to use
    ///   - voiceId: Voice ID to use
    ///   - settings: Provider-specific settings (for cloud) or LocalTTSSettings (for local)
    /// - Returns: Generated sample with audio and metrics
    func generateSample(
        customText: String,
        providerId: String,
        voiceId: String,
        settings: [String: String]
    ) async throws -> GeneratedSample {
        logger.info("Generating sample from custom text: \(customText.count) characters")

        // Check if local or cloud provider
        if providerManager.isLocalProvider(providerId) {
            return try await generateLocalSample(
                customText: customText,
                providerId: providerId,
                voiceId: voiceId,
                settings: settings
            )
        } else {
            return try await generateCloudSample(
                customText: customText,
                providerId: providerId,
                voiceId: voiceId,
                settings: settings
            )
        }
    }

    /// Generate a sample audio from a book excerpt
    /// - Parameters:
    ///   - book: The book to sample from
    ///   - excerptLocation: Location in the book for the excerpt
    ///   - targetDuration: Target duration in seconds (will extract appropriate text length)
    ///   - providerId: TTS provider to use
    ///   - voiceId: Voice ID to use
    ///   - settings: Provider-specific settings (for cloud) or LocalTTSSettings (for local)
    /// - Returns: Generated sample with audio and metrics
    func generateSample(
        from book: Book,
        excerptLocation: ExcerptLocation,
        targetDuration: TimeInterval,
        providerId: String,
        voiceId: String,
        settings: [String: String]
    ) async throws -> GeneratedSample {
        logger.info("Generating sample from book: \(book.title)")

        // Check if local or cloud provider
        if providerManager.isLocalProvider(providerId) {
            return try await generateLocalSample(
                from: book,
                excerptLocation: excerptLocation,
                targetDuration: targetDuration,
                providerId: providerId,
                voiceId: voiceId,
                settings: settings
            )
        } else {
            return try await generateCloudSample(
                from: book,
                excerptLocation: excerptLocation,
                targetDuration: targetDuration,
                providerId: providerId,
                voiceId: voiceId,
                settings: settings
            )
        }
    }

    // MARK: - Local Provider Sample Generation

    private func generateLocalSample(
        from book: Book,
        excerptLocation: ExcerptLocation,
        targetDuration: TimeInterval,
        providerId: String,
        voiceId: String,
        settings: [String: String]
    ) async throws -> GeneratedSample {
        // Get local provider and voice
        guard let provider = providerManager.getLocalProvider(for: providerId) else {
            throw SampleGenerationError.providerNotFound
        }

        let voices = provider.fetchVoices()
        guard let voice = voices.first(where: { $0.id == voiceId }) else {
            throw SampleGenerationError.voiceNotFound
        }

        // Extract excerpt text
        let rawText = extractExcerpt(from: book, location: excerptLocation, targetDuration: targetDuration)

        // Normalize text
        let presetString = PreferencesManager.shared.normalizationPreset
        let preset: NormalizationPreset = presetString == "literal" ? .literal : .narrationFriendly
        let normalizedText = textNormalizationService.normalize(rawText, preset: preset)

        logger.info("Extracted excerpt: \(normalizedText.count) characters")

        // Parse local settings
        let localSettings = LocalTTSSettings(
            rate: Float(settings["rate"] ?? "1.0") ?? 1.0,
            pitch: Float(settings["pitch"] ?? "0.0") ?? 0.0,
            volume: Float(settings["volume"] ?? "0.8") ?? 0.8
        )

        // Synthesize locally (no network call)
        let result = try await provider.synthesize(
            text: normalizedText,
            voice: voice,
            settings: localSettings
        )

        logger.info("Local sample generated: \(result.audioFileURL.path), \(String(format: "%.2f", result.durationSeconds))s duration")

        // Load audio file data
        let audioData = try Data(contentsOf: result.audioFileURL)

        return GeneratedSample(
            audioData: audioData,
            text: normalizedText,
            rawText: rawText,
            voice: voice,
            providerType: .local(provider),
            duration: result.durationSeconds,
            cost: nil // Free for local providers
        )
    }

    private func generateLocalSample(
        customText: String,
        providerId: String,
        voiceId: String,
        settings: [String: String]
    ) async throws -> GeneratedSample {
        // Get local provider and voice
        guard let provider = providerManager.getLocalProvider(for: providerId) else {
            throw SampleGenerationError.providerNotFound
        }

        let voices = provider.fetchVoices()
        guard let voice = voices.first(where: { $0.id == voiceId }) else {
            throw SampleGenerationError.voiceNotFound
        }

        // Normalize text
        let presetString = PreferencesManager.shared.normalizationPreset
        let preset: NormalizationPreset = presetString == "literal" ? .literal : .narrationFriendly
        let normalizedText = textNormalizationService.normalize(customText, preset: preset)

        // Parse local settings
        let localSettings = LocalTTSSettings(
            rate: Float(settings["rate"] ?? "1.0") ?? 1.0,
            pitch: Float(settings["pitch"] ?? "0.0") ?? 0.0,
            volume: Float(settings["volume"] ?? "0.8") ?? 0.8
        )

        // Synthesize locally
        let result = try await provider.synthesize(
            text: normalizedText,
            voice: voice,
            settings: localSettings
        )

        // Load audio file data
        let audioData = try Data(contentsOf: result.audioFileURL)

        return GeneratedSample(
            audioData: audioData,
            text: normalizedText,
            rawText: customText,
            voice: voice,
            providerType: .local(provider),
            duration: result.durationSeconds,
            cost: nil
        )
    }

    // MARK: - Cloud Provider Sample Generation

    private func generateCloudSample(
        from book: Book,
        excerptLocation: ExcerptLocation,
        targetDuration: TimeInterval,
        providerId: String,
        voiceId: String,
        settings: [String: String]
    ) async throws -> GeneratedSample {
        // Get cloud provider and voice
        guard let provider = providerManager.getCloudProvider(for: providerId) else {
            throw SampleGenerationError.providerNotFound
        }

        let voices = try await provider.fetchVoices()
        guard let voice = voices.first(where: { $0.id == voiceId }) else {
            throw SampleGenerationError.voiceNotFound
        }

        // Extract excerpt text
        let rawText = extractExcerpt(from: book, location: excerptLocation, targetDuration: targetDuration)

        // Normalize text
        let presetString = PreferencesManager.shared.normalizationPreset
        let preset: NormalizationPreset = presetString == "literal" ? .literal : .narrationFriendly
        let normalizedText = textNormalizationService.normalize(rawText, preset: preset)

        logger.info("Extracted excerpt: \(normalizedText.count) characters")

        // Synthesize via cloud API
        let result = try await provider.synthesize(
            text: normalizedText,
            voice: voice,
            settings: settings
        )

        logger.info("Cloud sample generated: \(result.audioData.count) bytes, \(String(format: "%.2f", result.durationSeconds))s duration")

        // Calculate cost
        let cost = calculateCost(
            characterCount: normalizedText.count,
            pricingModel: provider.pricingModel
        )

        return GeneratedSample(
            audioData: result.audioData,
            text: normalizedText,
            rawText: rawText,
            voice: voice,
            providerType: .cloud(provider),
            duration: result.durationSeconds,
            cost: cost
        )
    }

    private func generateCloudSample(
        customText: String,
        providerId: String,
        voiceId: String,
        settings: [String: String]
    ) async throws -> GeneratedSample {
        // Get cloud provider and voice
        guard let provider = providerManager.getCloudProvider(for: providerId) else {
            throw SampleGenerationError.providerNotFound
        }

        let voices = try await provider.fetchVoices()
        guard let voice = voices.first(where: { $0.id == voiceId }) else {
            throw SampleGenerationError.voiceNotFound
        }

        // Normalize text
        let presetString = PreferencesManager.shared.normalizationPreset
        let preset: NormalizationPreset = presetString == "literal" ? .literal : .narrationFriendly
        let normalizedText = textNormalizationService.normalize(customText, preset: preset)

        // Synthesize via cloud API
        let result = try await provider.synthesize(
            text: normalizedText,
            voice: voice,
            settings: settings
        )

        // Calculate cost
        let cost = calculateCost(
            characterCount: normalizedText.count,
            pricingModel: provider.pricingModel
        )

        return GeneratedSample(
            audioData: result.audioData,
            text: normalizedText,
            rawText: customText,
            voice: voice,
            providerType: .cloud(provider),
            duration: result.durationSeconds,
            cost: cost
        )
    }

    // MARK: - Cost Calculation

    private func calculateCost(characterCount: Int, pricingModel: ProviderPricingModel) -> Decimal {
        return pricingModel.estimateCost(characters: characterCount)
    }

    // MARK: - Text Extraction

    private func extractExcerpt(
        from book: Book,
        location: ExcerptLocation,
        targetDuration: TimeInterval
    ) -> String {
        // Estimate characters needed for target duration
        // Using 0.08s per char at normal speed
        let targetChars = Int(targetDuration / 0.08)

        switch location {
        case .bookStart:
            return extractFromStart(of: book, maxChars: targetChars)

        case .page(let index):
            guard index < book.pages.count else {
                return extractFromStart(of: book, maxChars: targetChars)
            }
            return extractFromPage(book.pages[index], maxChars: targetChars)

        case .custom(let pageIndex, let characterOffset):
            guard pageIndex < book.pages.count else {
                return extractFromStart(of: book, maxChars: targetChars)
            }
            return extractFromOffset(
                book.pages[pageIndex],
                offset: characterOffset,
                maxChars: targetChars
            )
        }
    }

    private func extractFromStart(of book: Book, maxChars: Int) -> String {
        guard let firstPage = book.pages.first else {
            return ""
        }
        return extractFromPage(firstPage, maxChars: maxChars)
    }

    private func extractFromPage(_ page: Page, maxChars: Int) -> String {
        let text = page.text

        guard text.count > maxChars else {
            return text
        }

        // Try to find a sentence boundary near maxChars
        let excerpt = String(text.prefix(maxChars + 100)) // Add buffer for sentence search
        if let range = excerpt.range(of: #"[.!?]\s"#, options: .regularExpression) {
            let endIndex = range.upperBound
            return String(excerpt[..<endIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Fallback: just truncate at maxChars
        return String(text.prefix(maxChars)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func extractFromOffset(
        _ page: Page,
        offset: Int,
        maxChars: Int
    ) -> String {
        let text = page.text
        let startIndex = text.index(text.startIndex, offsetBy: min(offset, text.count))
        let remaining = String(text[startIndex...])

        var offsetPage = page
        offsetPage.text = remaining

        return extractFromPage(offsetPage, maxChars: maxChars)
    }
}

// MARK: - Supporting Types

enum ExcerptLocation: Hashable {
    case bookStart
    case page(Int)
    case custom(pageIndex: Int, characterOffset: Int)
}

enum SampleProviderType {
    case local(LocalProviderAdapter)
    case cloud(TTSProviderAdapter)

    var providerId: String {
        switch self {
        case .local(let provider):
            return provider.providerId
        case .cloud(let provider):
            return provider.providerId
        }
    }

    var providerName: String {
        switch self {
        case .local(let provider):
            return provider.providerName
        case .cloud(let provider):
            return provider.providerName
        }
    }
}

struct GeneratedSample {
    let audioData: Data
    let text: String
    let rawText: String
    let voice: Voice
    let providerType: SampleProviderType
    let duration: Double
    let cost: Decimal?

    var isLocal: Bool {
        if case .local = providerType {
            return true
        }
        return false
    }

    var isCloud: Bool {
        if case .cloud = providerType {
            return true
        }
        return false
    }
}

enum SampleGenerationError: LocalizedError {
    case providerNotFound
    case voiceNotFound
    case extractionFailed

    var errorDescription: String? {
        switch self {
        case .providerNotFound:
            return "Selected TTS provider not found"
        case .voiceNotFound:
            return "Selected voice not found"
        case .extractionFailed:
            return "Failed to extract text for sample"
        }
    }
}
