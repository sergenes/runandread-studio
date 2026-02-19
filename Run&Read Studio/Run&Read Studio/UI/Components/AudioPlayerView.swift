//
//  AudioPlayerView.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import SwiftUI
import AVFoundation
import Combine
import OSLog

/// Audio player component for sample playback
struct AudioPlayerView: View {
    let audioData: Data
    let title: String

    @StateObject private var player = AudioPlayer()

    var body: some View {
        VStack(spacing: 16) {
            // Title
            Text(title)
                .font(.headline)
                .foregroundColor(.primary)

            // Play/Pause Button
            HStack(spacing: 20) {
                Button(action: {
                    if player.isPlaying {
                        player.pause()
                    } else {
                        if player.currentTime >= player.duration {
                            player.seek(to: 0)
                        }
                        player.play()
                    }
                }) {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                .disabled(!player.isReady)

                if player.isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }

            // Progress Bar
            if player.isReady {
                VStack(spacing: 8) {
                    // Time labels
                    HStack {
                        Text(formatTime(player.currentTime))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .monospacedDigit()

                        Spacer()

                        Text(formatTime(player.duration))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }

                    // Progress slider
                    Slider(
                        value: Binding(
                            get: { player.currentTime },
                            set: { player.seek(to: $0) }
                        ),
                        in: 0...max(player.duration, 0.1)
                    )
                    .disabled(!player.isReady)
                }
            }

            // Error message
            if let error = player.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
        .padding()
        .onAppear {
            player.loadAudio(data: audioData)
        }
        .onDisappear {
            player.stop()
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        let minutes = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", minutes, secs)
    }
}

// MARK: - Audio Player

@MainActor
class AudioPlayer: NSObject, ObservableObject {
    private let logger = Logger.playback

    @Published var isPlaying: Bool = false
    @Published var isReady: Bool = false
    @Published var isLoading: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var errorMessage: String?

    private var audioPlayer: AVAudioPlayer?
    private var timer: Timer?

    func loadAudio(data: Data) {
        isLoading = true
        errorMessage = nil

        do {
            audioPlayer = try AVAudioPlayer(data: data)
            audioPlayer?.delegate = self
            audioPlayer?.prepareToPlay()

            duration = audioPlayer?.duration ?? 0
            isReady = true
            isLoading = false

            logger.info("Audio loaded: \(String(format: "%.2f", self.duration))s duration")
        } catch {
            errorMessage = "Failed to load audio: \(error.localizedDescription)"
            isLoading = false
            isReady = false
            logger.error("Failed to load audio: \(error)")
        }
    }

    func play() {
        guard let player = audioPlayer, isReady else { return }

        player.play()
        isPlaying = true
        startTimer()

        logger.info("Audio playback started")
    }

    func pause() {
        audioPlayer?.pause()
        isPlaying = false
        stopTimer()

        logger.info("Audio playback paused")
    }

    func stop() {
        audioPlayer?.stop()
        isPlaying = false
        stopTimer()
        currentTime = 0

        logger.info("Audio playback stopped")
    }

    func seek(to time: Double) {
        guard let player = audioPlayer else { return }
        player.currentTime = time
        currentTime = time
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, let player = self.audioPlayer else { return }
            Task { @MainActor in
                self.currentTime = player.currentTime
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - AVAudioPlayerDelegate

extension AudioPlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.isPlaying = false
            self.stopTimer()
            self.currentTime = self.duration
            self.logger.info("Audio playback finished")
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in
            self.errorMessage = "Playback error: \(error?.localizedDescription ?? "Unknown error")"
            self.isPlaying = false
            self.stopTimer()
            self.logger.error("Audio decode error: \(error?.localizedDescription ?? "unknown")")
        }
    }
}

// MARK: - Previews

#Preview("Audio Player") {
    AudioPlayerView(
        audioData: Data(),
        title: "Sample Audio"
    )
    .frame(width: 400)
    .padding()
}

#Preview("Dark Mode") {
    AudioPlayerView(
        audioData: Data(),
        title: "Sample Audio"
    )
    .frame(width: 400)
    .padding()
    .preferredColorScheme(.dark)
}
