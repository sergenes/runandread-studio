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

    /// Narration voices, best match for the system language first
    func fetchVoices() -> [Voice] {
        let narrationVoices = AVSpeechSynthesisVoice.speechVoices()
            .filter { avVoice in
                VoiceCatalog.isNarrationVoice(
                    identifier: avVoice.identifier,
                    isNovelty: avVoice.voiceTraits.contains(.isNoveltyVoice)
                )
            }
            .map(makeVoice)

        logger.info("Fetched \(narrationVoices.count) narration voices from Apple TTS")

        return VoiceCatalog.sorted(
            narrationVoices,
            preferredLanguage: AVSpeechSynthesisVoice.currentLanguageCode()
        )
    }

    func voice(withId voiceId: String) -> Voice? {
        AVSpeechSynthesisVoice(identifier: voiceId).map(makeVoice)
    }

    private func makeVoice(from avVoice: AVSpeechSynthesisVoice) -> Voice {
        let quality = voiceQuality(of: avVoice)
        return Voice(
            id: avVoice.identifier,
            name: avVoice.name,
            description: "\(quality.displayName) quality - \(avVoice.language)",
            language: avVoice.language,
            gender: parseGender(from: avVoice),
            previewURL: nil,
            quality: quality
        )
    }

    private func voiceQuality(of avVoice: AVSpeechSynthesisVoice) -> Voice.Quality {
        switch avVoice.quality {
        case .premium: return .premium
        case .enhanced: return .enhanced
        default: return .standard
        }
    }

    private func parseGender(from avVoice: AVSpeechSynthesisVoice) -> Voice.Gender? {
        switch avVoice.gender {
        case .male: return .male
        case .female: return .female
        default: return nil
        }
    }

    // MARK: - Synthesis

    func synthesize(text: String, voice: Voice, settings: LocalTTSSettings) async throws -> LocalSynthesisResult {
        let startTime = Date()

        logger.info("Synthesizing \(text.count) characters with Apple TTS (voice: \(voice.name))")

        // Create output file URL
        let outputURL = try createOutputFileURL()
        let pcmURL = outputURL.deletingPathExtension().appendingPathExtension("caf")

        // Create utterance
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(identifier: voice.id)
        utterance.rate = settings.avSpeechRate // Convert user rate to AVSpeech rate
        utterance.pitchMultiplier = settings.avSpeechPitch // Convert user pitch to AVSpeech pitch
        utterance.volume = settings.volume

        // The session owns the synthesizer. Reading its result after the await
        // keeps both alive until synthesis has really finished.
        let session = SpeechFileSession(pcmURL: pcmURL)
        defer { try? FileManager.default.removeItem(at: pcmURL) }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                session.start(utterance, continuation: continuation)
            }
        } onCancel: {
            session.cancel()
        }

        let audioDuration = session.writtenDuration
        guard audioDuration > 0 else {
            throw AppleTTSError.noAudioProduced
        }

        // AAC encoding of a few minutes of audio is too slow for the main actor
        try await Task.detached(priority: .userInitiated) {
            try AppleTTSProvider.convertToM4A(from: pcmURL, to: outputURL)
        }.value

        let duration = Date().timeIntervalSince(startTime)
        logger.info("Synthesis completed: \(outputURL.path) in \(String(format: "%.2f", duration))s")

        return LocalSynthesisResult(
            audioFileURL: outputURL,
            durationSeconds: audioDuration
        )
    }

    // MARK: - Private Helpers

    private func createOutputFileURL() throws -> URL {
        let tempDir = fileManager.createTempDirectory()
        let filename = "apple-tts-\(UUID().uuidString).m4a"
        return tempDir.appendingPathComponent(filename)
    }

    nonisolated private static func convertToM4A(from inputURL: URL, to outputURL: URL) throws {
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
}

// MARK: - Errors

enum AppleTTSError: LocalizedError {
    case noAudioProduced
    case timedOut

    var errorDescription: String? {
        switch self {
        case .noAudioProduced:
            return "The system voice produced no audio for this text"
        case .timedOut:
            return "The system voice stopped responding"
        }
    }
}

// MARK: - Speech File Session

/// Renders one utterance into a PCM file.
///
/// Callbacks arrive on a system queue, so all state is guarded by a lock.
/// The session finishes exactly once, on whichever comes first: the delegate's
/// didFinish after the last marker buffer, a quiet period after didFinish or after
/// a marker buffer, didCancel, a write error, task cancellation, or a stall.
nonisolated private final class SpeechFileSession: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    /// Synthesis runs much faster than real time. This long without a single
    /// buffer means the voice service has stalled.
    private static let stallTimeout: TimeInterval = 60
    /// Fallback when didFinish arrived without a preceding marker buffer
    private static let quietPeriodAfterDidFinish: TimeInterval = 0.5
    /// Fallback when only marker buffers arrive and didFinish never does.
    /// Must be longer than the pause between two chunks of one utterance.
    private static let quietPeriodAfterMarker: TimeInterval = 5

    private let synthesizer = AVSpeechSynthesizer()
    private let pcmURL: URL
    private let lock = NSLock()

    private var continuation: CheckedContinuation<Void, Error>?
    private var audioFile: AVAudioFile?
    private var writtenFrames: AVAudioFramePosition = 0
    private var sampleRate: Double = 0
    private var lastActivity = Date()
    private var isFinished = false
    private var didFinishSpeaking = false
    private var lastBufferWasMarker = false
    private var sawMarker = false

    init(pcmURL: URL) {
        self.pcmURL = pcmURL
        super.init()
        synthesizer.delegate = self
    }

    /// Seconds of audio written so far
    var writtenDuration: Double {
        lock.withLock { sampleRate > 0 ? Double(writtenFrames) / sampleRate : 0 }
    }

    func start(_ utterance: AVSpeechUtterance, continuation: CheckedContinuation<Void, Error>) {
        let alreadyFinished = lock.withLock { () -> Bool in
            if isFinished { return true }
            self.continuation = continuation
            lastActivity = Date()
            return false
        }

        // Cancelled before synthesis could start
        if alreadyFinished {
            continuation.resume(throwing: CancellationError())
            return
        }

        synthesizer.write(utterance) { [weak self] buffer in
            self?.handle(buffer)
        }

        // Watchdog. Its strong reference also keeps the session alive until it finishes.
        Task.detached {
            while true {
                try? await Task.sleep(for: .milliseconds(250))
                switch self.watchdogState() {
                case .finished:
                    return
                case .drained:
                    self.finish(with: .success(()))
                    return
                case .stalled:
                    self.stopSpeaking()
                    self.finish(with: .failure(AppleTTSError.timedOut))
                    return
                case .active:
                    continue
                }
            }
        }
    }

    func cancel() {
        stopSpeaking()
        finish(with: .failure(CancellationError()))
    }

    // MARK: Buffers

    private func handle(_ buffer: AVAudioBuffer) {
        guard let pcmBuffer = buffer as? AVAudioPCMBuffer, pcmBuffer.frameLength > 0 else {
            // A zero-length buffer is NOT the end of the utterance. Current macOS sends one
            // after every chunk of roughly 12 seconds, older releases only once at the end.
            // Stopping at the first one cuts a long segment down to its first chunk.
            lock.withLock {
                lastActivity = Date()
                lastBufferWasMarker = true
                sawMarker = true
            }
            return
        }

        let writeError = lock.withLock { () -> Error? in
            guard !isFinished else { return nil }
            lastActivity = Date()
            lastBufferWasMarker = false

            do {
                if audioFile == nil {
                    let format = pcmBuffer.format
                    audioFile = try AVAudioFile(
                        forWriting: pcmURL,
                        settings: format.settings,
                        commonFormat: format.commonFormat,
                        interleaved: format.isInterleaved
                    )
                    sampleRate = format.sampleRate
                }
                try audioFile?.write(from: pcmBuffer)
                writtenFrames += AVAudioFramePosition(pcmBuffer.frameLength)
                return nil
            } catch {
                return error
            }
        }

        if let writeError {
            stopSpeaking()
            finish(with: .failure(writeError))
        }
    }

    // MARK: AVSpeechSynthesizerDelegate

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        // didFinish right after a marker buffer means every chunk was delivered.
        // In any other order, let the watchdog wait for the buffers to go quiet.
        let isComplete = lock.withLock { () -> Bool in
            didFinishSpeaking = true
            return lastBufferWasMarker
        }
        if isComplete {
            finish(with: .success(()))
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finish(with: .failure(CancellationError()))
    }

    // MARK: Completion

    private enum WatchdogState {
        case active, drained, stalled, finished
    }

    private func watchdogState() -> WatchdogState {
        lock.withLock {
            if isFinished { return .finished }

            let idle = Date().timeIntervalSince(lastActivity)
            if didFinishSpeaking && idle > Self.quietPeriodAfterDidFinish {
                return .drained
            }
            if sawMarker && lastBufferWasMarker && idle > Self.quietPeriodAfterMarker {
                return .drained
            }
            return idle > Self.stallTimeout ? .stalled : .active
        }
    }

    private func stopSpeaking() {
        DispatchQueue.main.async {
            self.synthesizer.stopSpeaking(at: .immediate)
        }
    }

    private func finish(with result: Result<Void, Error>) {
        let pending = lock.withLock { () -> CheckedContinuation<Void, Error>? in
            guard !isFinished else { return nil }
            isFinished = true
            // Releasing the file flushes and closes it before conversion reads it
            audioFile = nil
            let pending = continuation
            continuation = nil
            return pending
        }

        pending?.resume(with: result)
    }
}
