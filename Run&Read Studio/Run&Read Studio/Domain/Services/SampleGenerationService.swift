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

    /// Generate a sample audio from a book excerpt
    /// - Parameters:
    ///   - book: The book to sample from
    ///   - excerptLocation: Location in the book for the excerpt
    ///   - targetDuration: Target duration in seconds (will extract appropriate text length)
    ///   - providerId: TTS provider to use
    ///   - voiceId: Voice ID to use
    ///   - settings: Provider-specific settings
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

        // Get provider and voice
        guard let provider = providerManager.getProvider(for: providerId) else {
            throw SampleGenerationError.providerNotFound
        }

        let voices = try await provider.fetchVoices()
        guard let voice = voices.first(where: { $0.id == voiceId }) else {
            throw SampleGenerationError.voiceNotFound
        }

        // Extract excerpt text
        let rawText = extractExcerpt(from: book, location: excerptLocation, targetDuration: targetDuration)

        // Normalize text
        let normalizedText = textNormalizationService.normalize(
            rawText,
            preset: PreferencesManager.shared.normalizationPreset
        )

        logger.info("Extracted excerpt: \(normalizedText.count) characters")

        // Synthesize
        let result = try await provider.synthesize(
            text: normalizedText,
            voice: voice,
            settings: settings
        )

        logger.info("Sample generated: \(result.audioData.count) bytes, \(String(format: "%.2f", result.durationSeconds))s duration")

        return GeneratedSample(
            audioData: result.audioData,
            text: normalizedText,
            rawText: rawText,
            voice: voice,
            provider: provider,
            synthesisResult: result
        )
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

        case .chapter(let index):
            guard index < book.chapters.count else {
                return extractFromStart(of: book, maxChars: targetChars)
            }
            return extractFromChapter(book.chapters[index], maxChars: targetChars)

        case .custom(let chapterIndex, let characterOffset):
            guard chapterIndex < book.chapters.count else {
                return extractFromStart(of: book, maxChars: targetChars)
            }
            return extractFromOffset(
                book.chapters[chapterIndex],
                offset: characterOffset,
                maxChars: targetChars
            )
        }
    }

    private func extractFromStart(of book: Book, maxChars: Int) -> String {
        guard let firstChapter = book.chapters.first else {
            return ""
        }
        return extractFromChapter(firstChapter, maxChars: maxChars)
    }

    private func extractFromChapter(_ chapter: Chapter, maxChars: Int) -> String {
        let text = chapter.rawText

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
        _ chapter: Chapter,
        offset: Int,
        maxChars: Int
    ) -> String {
        let text = chapter.rawText
        let startIndex = text.index(text.startIndex, offsetBy: min(offset, text.count))
        let remaining = String(text[startIndex...])

        return extractFromChapter(
            Chapter(
                id: chapter.id,
                bookId: chapter.bookId,
                title: chapter.title,
                order: chapter.order,
                rawText: remaining
            ),
            maxChars: maxChars
        )
    }
}

// MARK: - Supporting Types

enum ExcerptLocation {
    case bookStart
    case chapter(Int)
    case custom(chapterIndex: Int, characterOffset: Int)
}

struct GeneratedSample {
    let audioData: Data
    let text: String
    let rawText: String
    let voice: Voice
    let provider: TTSProviderAdapter
    let synthesisResult: SynthesisResult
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
