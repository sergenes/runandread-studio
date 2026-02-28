//
//  SampleGenerationViewModel.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import OSLog

@MainActor
@Observable
class SampleGenerationViewModel {
    private let logger = Logger.tts
    private let sampleService: SampleGenerationService
    private let estimationService: EstimationService

    var book: Book
    var selectedExcerptLocation: ExcerptLocation = .bookStart
    var targetDuration: TimeInterval = 60.0 // 60 seconds default
    var selectedProviderId: String?
    var selectedVoiceId: String?
    var voiceSpeed: Double = 1.0
    var providerSettings: [String: String] = [:]
    var sampleText: String = "" // Editable sample text for demo

    var isGenerating: Bool = false
    var generationProgress: String?
    var generatedSamples: [GeneratedSample] = [] // Store all samples
    var selectedSampleIndex: Int? // Track selected sample
    var errorMessage: String?

    // Estimates based on selected sample
    var estimatedDuration: Double?
    var estimatedCost: Decimal?
    var estimatedWallTime: ClosedRange<TimeInterval>?

    // Computed property for backward compatibility
    var generatedSample: GeneratedSample? {
        guard let index = selectedSampleIndex, generatedSamples.indices.contains(index) else {
            return generatedSamples.last
        }
        return generatedSamples[index]
    }

    init(book: Book) {
        self.book = book
        self.sampleService = SampleGenerationService()
        self.estimationService = DefaultEstimationService()

        // Initialize sample text with excerpt from book
        self.sampleText = extractInitialSampleText()
    }

    private func extractInitialSampleText() -> String {
        // Get first page text or first 500 characters
        guard let firstPage = book.pages.first else {
            return "Enter sample text here..."
        }

        let text = firstPage.text
        if text.count <= 500 {
            return text
        }

        // Try to break at sentence boundary
        let maxLength = 500
        if let range = text.range(of: ". ", options: [], range: text.startIndex..<text.index(text.startIndex, offsetBy: min(maxLength, text.count))) {
            return String(text[..<range.upperBound])
        }

        return String(text.prefix(maxLength)) + "..."
    }

    // MARK: - Sample Generation

    func generateSample() async {
        guard let providerId = selectedProviderId,
              let voiceId = selectedVoiceId else {
            errorMessage = "Please select a provider and voice"
            return
        }

        isGenerating = true
        errorMessage = nil
        generationProgress = "Preparing..."

        do {
            generationProgress = "Synthesizing audio..."
            await Task.yield() // Allow UI to update

            // Use custom sample text if provided, otherwise use book excerpt
            let sample: GeneratedSample
            if !sampleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                sample = try await sampleService.generateSample(
                    customText: sampleText,
                    providerId: providerId,
                    voiceId: voiceId,
                    settings: providerSettings
                )
            } else {
                sample = try await sampleService.generateSample(
                    from: book,
                    excerptLocation: selectedExcerptLocation,
                    targetDuration: targetDuration,
                    providerId: providerId,
                    voiceId: voiceId,
                    settings: providerSettings
                )
            }

            generationProgress = "Processing audio file..."
            await Task.yield() // Allow UI to update

            // Add to samples array
            generatedSamples.append(sample)

            // Auto-select the newly generated sample
            selectedSampleIndex = generatedSamples.count - 1

            logger.info("Sample generated successfully (total: \(self.generatedSamples.count))")

            // Update estimates based on sample metrics
            generationProgress = "Calculating estimates..."
            updateEstimates(from: sample)

            generationProgress = nil

        } catch {
            errorMessage = "Failed to generate sample: \(error.localizedDescription)"
            logger.error("Sample generation failed: \(error)")
            generationProgress = nil
        }

        isGenerating = false
    }

    // MARK: - Sample Selection

    func selectSample(at index: Int) {
        guard generatedSamples.indices.contains(index) else { return }
        selectedSampleIndex = index

        // Update estimates for the selected sample
        let sample = generatedSamples[index]
        updateEstimates(from: sample)
    }

    // MARK: - Estimation

    private func updateEstimates(from sample: GeneratedSample) {
        let characterCount = book.totalCharacterCount

        // Duration estimate - use actual sample duration to extrapolate
        let sampleCharCount = sample.text.count
        if sampleCharCount > 0 {
            let timePerChar = sample.duration / Double(sampleCharCount)
            estimatedDuration = timePerChar * Double(characterCount)
        } else {
            estimatedDuration = estimationService.estimateDuration(
                characterCount: characterCount,
                voiceRate: voiceSpeed
            )
        }

        // Cost estimate - use sample cost if available
        if let sampleCost = sample.cost {
            let costPerChar = sampleCost / Decimal(sampleCharCount)
            estimatedCost = costPerChar * Decimal(characterCount)
        } else {
            // Free provider (local TTS)
            estimatedCost = nil
        }

        // Wall time estimate - for local providers, use real-time factor
        if sample.isLocal {
            // Local synthesis is typically real-time or faster
            estimatedWallTime = (estimatedDuration ?? 0)...(estimatedDuration ?? 0) * 1.2
        } else {
            // Cloud providers have API latency
            estimatedWallTime = nil
        }

        let logLine = "Estimates updated: duration=\(String(format: "%.0f", self.estimatedDuration ?? 0))s"
        if let cost = self.estimatedCost {
            logger.info("\(logLine), cost=$\(cost)")
        } else {
            logger.info("\(logLine), cost=FREE")
        }
    }

    func calculateEstimates(providerId: String, pricingModel: ProviderPricingModel) {
        let characterCount = book.totalCharacterCount

        // Basic duration estimate (without sample data)
        estimatedDuration = estimationService.estimateDuration(
            characterCount: characterCount,
            voiceRate: voiceSpeed
        )

        // Basic cost estimate
        estimatedCost = estimationService.estimateCost(
            characterCount: characterCount,
            pricingModel: pricingModel
        )

        let logLine = "Basic estimates calculated: duration=\(String(format: "%.0f", self.estimatedDuration ?? 0))s"
        if let cost = self.estimatedCost {
            logger.info("\(logLine), cost=$\(cost)")
        } else {
            logger.info("\(logLine), cost=FREE")
        }
    }

    // MARK: - Profile Management

    func applySettingsToBook() -> GenerationProfile {
        let profile = GenerationProfile(
            providerId: selectedProviderId ?? "",
            voiceId: selectedVoiceId ?? "",
            voiceRate: voiceSpeed,
            audioFormat: providerSettings["response_format"] ?? "mp3",
            settings: providerSettings
        )

        book.generationProfile = profile
        return profile
    }

    // MARK: - Helpers

    func formattedDuration(_ seconds: Double) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        let secs = Int(seconds) % 60

        if hours > 0 {
            return String(format: "%dh %02dm %02ds", hours, minutes, secs)
        } else {
            return String(format: "%dm %02ds", minutes, secs)
        }
    }

    func formattedCost(_ cost: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: cost as NSDecimalNumber) ?? "$0.00"
    }

    func formattedTimeRange(_ range: ClosedRange<TimeInterval>) -> String {
        let minFormatted = formattedDuration(range.lowerBound)
        let maxFormatted = formattedDuration(range.upperBound)
        return "\(minFormatted) - \(maxFormatted)"
    }
}
