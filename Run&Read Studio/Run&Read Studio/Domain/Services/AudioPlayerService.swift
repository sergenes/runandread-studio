//
//  AudioPlayerService.swift
//  Run&Read Studio
//
//  Manages audiobook playback using AVFoundation
//

import Foundation
import AVFoundation
import OSLog

/// Service for playing merged audiobook files with chapter navigation
@MainActor
@Observable
class AudioPlayerService: NSObject {
    static let shared = AudioPlayerService()

    // MARK: - Published State

    var isPlaying = false
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 0
    var playbackRate: Double = 1.0
    var currentPageNumber: Int = 1
    var errorMessage: String?
    
    // MARK: - Private Properties
    
    private var player: AVAudioPlayer?
    private var manifest: AudioManifest?
    private var bookId: BookId?
    private var timer: Timer?
    private var lastSavedTime: TimeInterval = 0
    /// How often the position is persisted while playing, so a quit loses little
    private let autosaveInterval: TimeInterval = 5
    
    private let fileSystemManager: FileSystemManager
    private let playbackRepository: PlaybackRepository
    private let logger = Logger.playback
    
    // MARK: - Initialization
    
    private override init() {
        self.fileSystemManager = .shared
        self.playbackRepository = PlaybackRepository()
        super.init()
    }
    
    // MARK: - Playback Control
    
    /// Loads an audiobook for playback
    func loadAudiobook(bookId: BookId) async throws {
        logger.info("Loading audiobook for playback: \(bookId.value)")
        
        // Stop current playback (this also saves the position of the previous book)
        stop()
        
        // Nothing below may save state for the previous book
        player = nil
        self.bookId = nil
        currentTime = 0
        currentPageNumber = 1
        
        // Load manifest
        let manifestPath = fileSystemManager.audioManifestPath(bookId: bookId)
        guard FileManager.default.fileExists(atPath: manifestPath.path) else {
            throw AudioPlayerError.manifestNotFound
        }
        
        let manifestData = try Data(contentsOf: manifestPath)
        let decoder = JSONDecoder()
        let loadedManifest = try decoder.decode(AudioManifest.self, from: manifestData)
        self.manifest = loadedManifest
        
        // Load audio file
        let audioPath = fileSystemManager.mergedAudioPath(
            bookId: bookId,
            format: loadedManifest.format
        )
        
        guard FileManager.default.fileExists(atPath: audioPath.path) else {
            throw AudioPlayerError.audioFileNotFound
        }
        
        // Create player
        player = try AVAudioPlayer(contentsOf: audioPath)
        self.bookId = bookId
        player?.delegate = self
        player?.prepareToPlay()
        player?.enableRate = true
        
        duration = player?.duration ?? 0
        
        // Restore last playback position
        if let session = try? playbackRepository.loadSession(for: bookId) {
            playbackRate = session.playbackRate
            player?.rate = Float(playbackRate)
            // A position at the very end would make the book look finished on open
            let savedTime = session.position.timeInSeconds
            seek(to: savedTime < duration - 1 ? savedTime : 0)
        }
        lastSavedTime = currentTime
        
        logger.info("Audiobook loaded successfully, duration: \(self.duration)s")
    }
    
    /// Starts or resumes playback
    func play() {
        guard let player = player else {
            errorMessage = "No audiobook loaded"
            return
        }
        
        player.play()
        isPlaying = true
        startTimer()
        savePlaybackState()
        logger.info("Playback started")
    }
    
    /// Pauses playback
    func pause() {
        player?.pause()
        isPlaying = false
        stopTimer()
        savePlaybackState()
        logger.info("Playback paused")
    }
    
    /// Stops playback. The position is kept so listening continues there next time.
    func stop() {
        if let player = player {
            currentTime = player.currentTime
        }
        player?.pause()
        isPlaying = false
        stopTimer()
        savePlaybackState()
        logger.info("Playback stopped")
    }
    
    /// Seeks to a specific time
    func seek(to time: TimeInterval) {
        guard let player = player else { return }
        
        player.currentTime = max(0, min(time, duration))
        currentTime = player.currentTime
        updateCurrentPage()
        savePlaybackState()
    }
    
    /// Seeks forward by specified seconds
    func seekForward(by seconds: TimeInterval = 15) {
        seek(to: currentTime + seconds)
    }
    
    /// Seeks backward by specified seconds
    func seekBackward(by seconds: TimeInterval = 15) {
        seek(to: currentTime - seconds)
    }
    
    /// Changes playback speed
    func setPlaybackRate(_ rate: Double) {
        playbackRate = max(0.5, min(rate, 2.0))
        player?.rate = Float(playbackRate)
        savePlaybackState()
    }
    
    /// Jumps to a specific page/chapter
    func jumpToPage(_ pageNumber: Int) {
        guard let manifest = manifest else { return }
        
        let chapter = manifest.chapters.first { $0.pageNumber == pageNumber }
        if let chapter = chapter {
            seek(to: chapter.startTime)
        }
    }
    
    /// Jumps to next chapter
    func nextChapter() {
        guard let manifest = manifest else { return }
        
        let chapters = manifest.chapters.sorted { $0.pageNumber < $1.pageNumber }
        if let currentIndex = chapters.firstIndex(where: { $0.pageNumber == currentPageNumber }),
           currentIndex + 1 < chapters.count {
            let nextChapter = chapters[currentIndex + 1]
            seek(to: nextChapter.startTime)
        }
    }
    
    /// Jumps to previous chapter
    func previousChapter() {
        guard let manifest = manifest else { return }
        
        let chapters = manifest.chapters.sorted { $0.pageNumber < $1.pageNumber }
        
        // If more than 3 seconds into current chapter, restart it
        if let currentChapter = chapters.first(where: { $0.pageNumber == currentPageNumber }) {
            if currentTime - currentChapter.startTime > 3 {
                seek(to: currentChapter.startTime)
                return
            }
        }
        
        // Otherwise go to previous chapter
        if let currentIndex = chapters.firstIndex(where: { $0.pageNumber == currentPageNumber }),
           currentIndex > 0 {
            let previousChapter = chapters[currentIndex - 1]
            seek(to: previousChapter.startTime)
        }
    }
    
    // MARK: - Bookmarks
    
    func createBookmark(title: String, note: String? = nil) throws {
        guard let bookId = bookId else {
            throw AudioPlayerError.noBookLoaded
        }
        
        let bookmark = Bookmark(
            bookId: bookId,
            title: title,
            position: PlaybackPosition(
                pageNumber: currentPageNumber,
                timeInSeconds: currentTime
            ),
            note: note
        )
        
        try playbackRepository.saveBookmark(bookmark)
        logger.info("Bookmark created: \(title)")
    }
    
    func loadBookmarks() throws -> [Bookmark] {
        guard let bookId = bookId else {
            throw AudioPlayerError.noBookLoaded
        }
        return try playbackRepository.loadBookmarks(for: bookId)
    }
    
    func jumpToBookmark(_ bookmark: Bookmark) {
        seek(to: bookmark.position.timeInSeconds)
    }
    
    // MARK: - Private Helpers
    
    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self, let player = self.player else { return }
                self.currentTime = player.currentTime
                self.updateCurrentPage()
                if abs(self.currentTime - self.lastSavedTime) >= self.autosaveInterval {
                    self.savePlaybackState()
                }
            }
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    private func updateCurrentPage() {
        guard let manifest = manifest else { return }
        
        // Find which segment/page we're currently in
        if let segment = manifest.segments.first(where: {
            currentTime >= $0.startTime && currentTime < $0.startTime + $0.duration
        }) {
            currentPageNumber = segment.pageNumber
        }
    }
    
    private func savePlaybackState() {
        // Without a loaded player there is no real position to store
        guard let bookId = bookId, player != nil else { return }
        
        let session = PlaybackSession(
            bookId: bookId,
            position: PlaybackPosition(
                pageNumber: currentPageNumber,
                timeInSeconds: currentTime
            ),
            playbackRate: playbackRate,
            lastPlayedAt: Date(),
            isActive: isPlaying
        )
        
        try? playbackRepository.saveSession(session)
        lastSavedTime = currentTime
    }
}

// MARK: - AVAudioPlayerDelegate

extension AudioPlayerService: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            isPlaying = false
            stopTimer()
            // Finished: the next session starts from the beginning
            currentTime = 0
            savePlaybackState()
            logger.info("Playback finished")
        }
    }
    
    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in
            errorMessage = error?.localizedDescription ?? "Playback error occurred"
            logger.error("Audio player error: \(self.errorMessage ?? "unknown")")
        }
    }
}

// MARK: - Errors

enum AudioPlayerError: LocalizedError {
    case manifestNotFound
    case audioFileNotFound
    case noBookLoaded
    
    var errorDescription: String? {
        switch self {
        case .manifestNotFound:
            return "Audio manifest not found. Please generate the audiobook first."
        case .audioFileNotFound:
            return "Audio file not found. Please generate the audiobook first."
        case .noBookLoaded:
            return "No audiobook is currently loaded"
        }
    }
}
