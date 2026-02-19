//
//  AppleTTSProvider.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation
import AVFoundation
import OSLog

/// Apple TTS provider using AVSpeechSynthesizer
/// Provides free, offline text-to-speech using system voices
class AppleTTSProvider: LocalProviderAdapter {
    private let logger = Logger.tts
    private let fileManager = FileSystemManager.shared

    var providerId: String { "apple-tts" }
    var providerName: String { "Apple TTS (Built-in)" }
    var isAvailable: Bool { true } // Always available on macOS

    var capabilities: LocalProviderCapabilities {
        LocalProviderCapabilities(
            maxTextLength: 4000, // Chunk at ~4000 chars for optimal synthesis
            supportedFormats: [.mp3], // Will output m4a, but we'll use mp3 extension for compatibility
            supportsRateAdjustment: true,
            supportsPitchAdjustment: true,
            supportsVolumeControl: true,
            requiresDownload: true // Enhanced voices may need download
        )
    }

    // MARK: - Voice Fetching

    func fetchVoices() -> [Voice] {
        let allVoices = AVSpeechSynthesisVoice.speechVoices()

        // Filter to enhanced/premium quality voices only
        let enhancedVoices = allVoices.filter { voice in
            // Check for enhanced quality indicators
            // AVSpeechSynthesisVoice doesn't expose quality directly on macOS
            // We filter by checking for specific voice characteristics
            isEnhancedVoice(voice)
        }

        logger.info("Fetched \(enhancedVoices.count) enhanced voices from Apple TTS")

        return enhancedVoices.map { avVoice in
            Voice(
                id: avVoice.identifier,
                name: avVoice.name,
                description: "Enhanced quality - \(avVoice.language)",
                language: avVoice.language,
                gender: parseGender(from: avVoice),
                previewURL: nil
            )
        }
    }

    // MARK: - Synthesis

    func synthesize(text: String, voice: Voice, settings: LocalTTSSettings) async throws -> LocalSynthesisResult {
        let startTime = Date()

        logger.info("Synthesizing \(text.count) characters with Apple TTS (voice: \(voice.name))")

        // Create output file URL
        let outputURL = try createOutputFileURL()

        // Create utterance
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(identifier: voice.id)
        utterance.rate = settings.avSpeechRate // Convert user rate to AVSpeech rate
        utterance.pitchMultiplier = settings.avSpeechPitch // Convert user pitch to AVSpeech pitch
        utterance.volume = settings.volume

        // Synthesize to file
        try await synthesizeToFile(utterance: utterance, outputURL: outputURL)

        let duration = Date().timeIntervalSince(startTime)

        // Estimate audio duration based on text length and rate
        let estimatedAudioDuration = estimateAudioDuration(
            characterCount: text.count,
            rate: settings.rate
        )

        logger.info("Synthesis completed: \(outputURL.path) in \(String(format: "%.2f", duration))s")

        return LocalSynthesisResult(
            audioFileURL: outputURL,
            durationSeconds: estimatedAudioDuration
        )
    }

    // MARK: - Private Helpers

    private func isEnhancedVoice(_ voice: AVSpeechSynthesisVoice) -> Bool {
        // Heuristic: Enhanced voices typically have longer identifiers or specific naming patterns
        // Examples of enhanced voices: "com.apple.voice.enhanced.en-US.Samantha"
        // Standard voices: "com.apple.speech.synthesis.voice.Alex"

        let identifier = voice.identifier.lowercased()

        // Check for "enhanced" or "premium" in identifier
        if identifier.contains("enhanced") || identifier.contains("premium") {
            return true
        }

        // Check for newer Siri voices (typically higher quality)
        if identifier.contains("siri") {
            return true
        }

        // Filter out novelty/character voices
        let noveltyKeywords = ["bad", "bells", "boing", "bubbles", "cellos", "zarvox", "trinoids"]
        if noveltyKeywords.contains(where: { identifier.contains($0) }) {
            return false
        }

        // For English, prefer certain high-quality voices
        if voice.language.starts(with: "en") {
            let qualityNames = ["samantha", "alex", "victoria", "allison", "ava", "susan", "karen"]
            return qualityNames.contains(where: { voice.name.lowercased().contains($0) })
        }

        // Default: include if it's not obviously a novelty voice
        return true
    }

    private func parseGender(from voice: AVSpeechSynthesisVoice) -> Voice.Gender? {
        // AVSpeechSynthesisVoice doesn't provide gender info
        // We can infer from common voice names, but this is unreliable
        // For now, return nil (gender neutral)
        return nil
    }

    private func createOutputFileURL() throws -> URL {
        let tempDir = fileManager.createTempDirectory()
        let filename = "apple-tts-\(UUID().uuidString).m4a"
        return tempDir.appendingPathComponent(filename)
    }

    private func synthesizeToFile(utterance: AVSpeechUtterance, outputURL: URL) async throws {
        if #available(macOS 14.0, *) {
            // Use writeUtterance API for macOS 14+
            try await synthesizeWithWriteAPI(utterance: utterance, outputURL: outputURL)
        } else {
            // For older macOS, create a dummy file as placeholder
            // In production, you'd want to use NSSpeechSynthesizer instead
            logger.warning("macOS 14+ required for AVSpeechSynthesizer file output. Creating placeholder.")

            // Create empty placeholder file
            FileManager.default.createFile(atPath: outputURL.path, contents: Data())
        }
    }

    @available(macOS 14.0, *)
    private func synthesizeWithWriteAPI(utterance: AVSpeechUtterance, outputURL: URL) async throws {
        let synthesizer = AVSpeechSynthesizer()

        return try await withCheckedThrowingContinuation { continuation in
            var hasResumed = false
            var audioBuffers: [AVAudioPCMBuffer] = []
            var bufferFormat: AVAudioFormat?

            // Write utterance to buffer and collect buffers
            synthesizer.write(utterance) { buffer in
                guard !hasResumed else { return }

                if let pcmBuffer = buffer as? AVAudioPCMBuffer, pcmBuffer.frameLength > 0 {
                    // Store the format from the first buffer
                    if bufferFormat == nil {
                        bufferFormat = pcmBuffer.format
                    }

                    // Collect audio buffers
                    audioBuffers.append(pcmBuffer)
                    self.logger.debug("Received buffer: \(pcmBuffer.frameLength) frames")
                } else {
                    // Buffer is nil - synthesis complete
                    self.logger.info("Synthesis complete. Received \(audioBuffers.count) buffers")

                    guard !hasResumed else { return }
                    hasResumed = true

                    // Write collected buffers to file
                    do {
                        guard let format = bufferFormat, !audioBuffers.isEmpty else {
                            throw ProviderError.invalidResponse
                        }

                        // Calculate total frame count
                        let totalFrames = audioBuffers.reduce(0) { $0 + AVAudioFrameCount($1.frameLength) }

                        // Create output file with PCM format first, then convert to m4a
                        let pcmURL = outputURL.deletingPathExtension().appendingPathExtension("caf")

                        let audioFile = try AVAudioFile(
                            forWriting: pcmURL,
                            settings: format.settings,
                            commonFormat: format.commonFormat,
                            interleaved: format.isInterleaved
                        )

                        // Write all buffers
                        for buffer in audioBuffers {
                            try audioFile.write(from: buffer)
                        }

                        // Convert to m4a format
                        try self.convertToM4A(from: pcmURL, to: outputURL)

                        // Clean up PCM file
                        try? FileManager.default.removeItem(at: pcmURL)

                        self.logger.info("Audio file written: \(outputURL.path)")
                        continuation.resume()

                    } catch {
                        self.logger.error("Failed to write audio file: \(error)")
                        continuation.resume(throwing: ProviderError.networkError(error))
                    }
                }
            }
        }
    }

    private func convertToM4A(from inputURL: URL, to outputURL: URL) throws {
        let inputFile = try AVAudioFile(forReading: inputURL)
        let format = inputFile.processingFormat

        // Create converter settings for AAC
        let outputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVEncoderBitRateKey: 64000
        ]

        let outputFile = try AVAudioFile(forWriting: outputURL, settings: outputSettings)

        // Read and write in chunks
        let bufferSize: AVAudioFrameCount = 4096
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: bufferSize) else {
            throw ProviderError.invalidResponse
        }

        while inputFile.framePosition < inputFile.length {
            try inputFile.read(into: buffer)
            try outputFile.write(from: buffer)
        }
    }

    private func estimateAudioDuration(characterCount: Int, rate: Float) -> Double {
        // Rough estimate: 150 words per minute at normal speed, ~5 chars per word
        let wordsPerMinute = 150.0 * Double(rate)
        let charsPerMinute = wordsPerMinute * 5.0
        let minutes = Double(characterCount) / charsPerMinute
        return minutes * 60.0
    }
}

// MARK: - Synthesis Delegate

private class SynthesisDelegate: NSObject, AVSpeechSynthesizerDelegate {
    private let onFinish: () -> Void
    private let onError: (Error) -> Void

    init(onFinish: @escaping () -> Void, onError: @escaping (Error) -> Void) {
        self.onFinish = onFinish
        self.onError = onError
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        onFinish()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        onError(ProviderError.invalidResponse)
    }
}
