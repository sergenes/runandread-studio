//
//  PagePlaybackViewModel.swift
//  Run&Read Studio
//
//  ViewModel for playing audio segments for a page
//

import Foundation
import AVFoundation
import Combine
import OSLog

@MainActor
class PagePlaybackViewModel: ObservableObject {
    // MARK: - Published Properties
    
    @Published private(set) var isPlaying = false
    @Published private(set) var currentSegmentId: UUID?
    @Published private(set) var playbackProgress: Double = 0.0 // 0.0 to 1.0
    @Published var errorMessage: String?
    
    // MARK: - Dependencies
    
    private var audioPlayer: AVAudioPlayer?
    private let logger = Logger.tts
    private var playbackTimer: Timer?
    
    // MARK: - State
    
    private var segments: [PageAudioStatus.SegmentInfo] = []
    private var currentSegmentIndex: Int = 0
    
    // MARK: - Public Methods
    
    /// Load segments for a page
    func loadSegments(for bookId: BookId, pageNumber: Int) {
        let status = PageAudioStatusService.shared.getStatus(for: bookId, pageNumber: pageNumber)
        
        // Only include completed segments with audio files
        self.segments = status?.segments.filter { segment in
            segment.status.isComplete && segment.audioFilePath != nil
        } ?? []
        
        logger.debug("Loaded \(self.segments.count) playable segments for page \(pageNumber)")
    }
    
    /// Play all segments sequentially
    func playAllSegments() {
        guard !segments.isEmpty else {
            errorMessage = "No audio available for this page"
            return
        }
        
        currentSegmentIndex = 0
        playCurrentSegment()
    }
    
    /// Play a specific segment
    func playSegment(id: UUID) {
        guard let index = segments.firstIndex(where: { $0.segmentId == id }) else {
            errorMessage = "Segment not found"
            return
        }
        
        currentSegmentIndex = index
        playCurrentSegment()
    }
    
    /// Pause playback
    func pause() {
        audioPlayer?.pause()
        isPlaying = false
        stopPlaybackTimer()
    }
    
    /// Stop playback
    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying = false
        currentSegmentId = nil
        playbackProgress = 0.0
        stopPlaybackTimer()
    }
    
    // MARK: - Private Methods
    
    private func playCurrentSegment() {
        guard currentSegmentIndex < segments.count else {
            // Reached end of segments
            stop()
            return
        }
        
        let segment = segments[currentSegmentIndex]
        
        guard let audioPath = segment.audioFilePath else {
            logger.error("No audio file for segment \(segment.segmentId)")
            currentSegmentIndex += 1
            playCurrentSegment() // Skip to next
            return
        }
        
        let audioURL = URL(fileURLWithPath: audioPath)

        do {
            // Stop current player if any
            audioPlayer?.stop()

            // Create new player
            audioPlayer = try AVAudioPlayer(contentsOf: audioURL)
            audioPlayer?.prepareToPlay()
            audioPlayer?.play()
            
            currentSegmentId = segment.segmentId
            isPlaying = true
            playbackProgress = 0.0
            
            startPlaybackTimer()
            
            logger.debug("Playing segment \(segment.order + 1) of \(self.segments.count)")

            // Schedule next segment when current finishes
            let duration = audioPlayer?.duration ?? 0
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(duration))
                guard let self = self else { return }

                // Check if we're still playing the same segment
                if self.currentSegmentId == segment.segmentId && self.isPlaying {
                    self.currentSegmentIndex += 1
                    self.playCurrentSegment()
                }
            }
            
        } catch {
            logger.error("Failed to play audio: \(error.localizedDescription)")
            errorMessage = "Failed to play audio: \(error.localizedDescription)"
            stop()
        }
    }
    
    private func startPlaybackTimer() {
        stopPlaybackTimer()

        playbackTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self, let player = self.audioPlayer else { return }

                if player.duration > 0 {
                    self.playbackProgress = player.currentTime / player.duration
                }
            }
        }
    }
    
    private func stopPlaybackTimer() {
        playbackTimer?.invalidate()
        playbackTimer = nil
    }
    
    deinit {
        Task { @MainActor [weak self] in
            self?.stop()
        }
    }
}
