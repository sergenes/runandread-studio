//
//  SampleGenerationViewModel.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import Combine
import OSLog

@MainActor
class SampleGenerationViewModel: ObservableObject {
    private let logger = Logger.tts
    private let sampleService: SampleGenerationService
    private let estimationService: EstimationService

    @Published var book: Book
    @Published var selectedExcerptLocation: ExcerptLocation = .bookStart
    @Published var targetDuration: TimeInterval = 60.0 // 60 seconds default
    @Published var selectedProviderId: String?
    @Published var selectedVoiceId: String?
    @Published var voiceSpeed: Double = 1.0
    @Published var providerSettings: [String: String] = [:]

    @Published var isGenerating: Bool = false
    @Published var generationProgress: String?
    @Published var generatedSample: GeneratedSample?
    @Published var errorMessage: String?

    // Estimates
    @Published var estimatedDuration: Double?
    @Published var estimatedCost: Decimal?
    @Published var estimatedWallTime: ClosedRange<TimeInterval>?

    init(
        book: Book,
        sampleService: SampleGenerationService = SampleGenerationService(),
        estimationService: EstimationService = DefaultEstimationService()
    ) {
        self.book = book
        self.sampleService = sampleService
        self.estimationService = estimationService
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
        generatedSample = nil
        generationProgress = "Preparing..."

        do {
            generationProgress = "Extracting text excerpt..."
            await Task.yield() // Allow UI to update

            generationProgress = "Synthesizing audio..."
            let sample = try await sampleService.generateSample(
                from: book,
                excerptLocation: selectedExcerptLocation,
                targetDuration: targetDuration,
                providerId: providerId,
                voiceId: voiceId,
                settings: providerSettings
            )

            generationProgress = "Processing audio file..."
            await Task.yield() // Allow UI to update

            generatedSample = sample
            logger.info("Sample generated successfully")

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
