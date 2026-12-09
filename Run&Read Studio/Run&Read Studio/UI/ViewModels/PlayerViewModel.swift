//
//  PlayerViewModel.swift
//  Run&Read Studio
//
//  ViewModel for audiobook player
//

import Foundation
import OSLog

@MainActor
@Observable
class PlayerViewModel {
    var book: Book?
    var isLoading = false
    /// Progress of stitching the whole-book file, nil while nothing is stitched
    var preparingProgress: Double?
    var errorMessage: String?
    var bookmarks: [Bookmark] = []
    var showBookmarkSheet = false
    var newBookmarkTitle = ""
    var newBookmarkNote = ""

    private let audioPlayer: AudioPlayerService
    private let bookRepository: BookRepository
    private let playbackRepository: PlaybackRepository
    private let logger = Logger.playback
    
    var isPlaying: Bool {
        audioPlayer.isPlaying
    }
    
    var currentTime: TimeInterval {
        audioPlayer.currentTime
    }
    
    var duration: TimeInterval {
        audioPlayer.duration
    }
    
    var playbackRate: Double {
        audioPlayer.playbackRate
    }
    
    var currentPageNumber: Int {
        audioPlayer.currentPageNumber
    }
    
    var progress: Double {
        guard duration > 0 else { return 0 }
        return currentTime / duration
    }
    
    var currentTimeFormatted: String {
        formatTime(currentTime)
    }
    
    var durationFormatted: String {
        formatTime(duration)
    }
    
    var remainingTimeFormatted: String {
        formatTime(duration - currentTime)
    }
    
    init(
        audioPlayer: AudioPlayerService = .shared,
        bookRepository: BookRepository = BookRepository(),
        playbackRepository: PlaybackRepository = PlaybackRepository()
    ) {
        self.audioPlayer = audioPlayer
        self.bookRepository = bookRepository
        self.playbackRepository = playbackRepository
    }
    
    func loadBook(_ book: Book) async {
        self.book = book
        isLoading = true
        errorMessage = nil
        preparingProgress = nil
        defer { preparingProgress = nil }

        do {
            try await audioPlayer.loadAudiobook(bookId: book.id) { [weak self] progress in
                Task { @MainActor [weak self] in
                    // Cached files report 1.0 at once, no need to show a bar for them
                    guard let self, self.isLoading, progress < 1 else { return }
                    self.preparingProgress = progress
                }
            }
            loadBookmarks()
            isLoading = false
            logger.info("Book loaded in player: \(book.title)")
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
            logger.error("Failed to load book: \(error.localizedDescription)")
        }
    }
    
    func togglePlayPause() {
        if audioPlayer.isPlaying {
            audioPlayer.pause()
        } else {
            audioPlayer.play()
        }
    }
    
    func stop() {
        audioPlayer.stop()
    }
    
    func seek(to time: TimeInterval) {
        audioPlayer.seek(to: time)
    }
    
    func seekForward() {
        audioPlayer.seekForward(by: 15)
    }
    
    func seekBackward() {
        audioPlayer.seekBackward(by: 15)
    }
    
    func setPlaybackRate(_ rate: Double) {
        audioPlayer.setPlaybackRate(rate)
    }
    
    func jumpToPage(_ pageNumber: Int) {
        audioPlayer.jumpToPage(pageNumber)
    }
    
    func nextChapter() {
        audioPlayer.nextChapter()
    }
    
    func previousChapter() {
        audioPlayer.previousChapter()
    }
    
    func loadBookmarks() {
        do {
            bookmarks = try audioPlayer.loadBookmarks()
        } catch {
            logger.error("Failed to load bookmarks: \(error.localizedDescription)")
        }
    }
    
    func createBookmark() {
        guard !newBookmarkTitle.isEmpty else { return }
        
        do {
            try audioPlayer.createBookmark(
                title: newBookmarkTitle,
                note: newBookmarkNote.isEmpty ? nil : newBookmarkNote
            )
            loadBookmarks()
            showBookmarkSheet = false
            newBookmarkTitle = ""
            newBookmarkNote = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    func jumpToBookmark(_ bookmark: Bookmark) {
        audioPlayer.jumpToBookmark(bookmark)
    }
    
    func deleteBookmark(_ bookmark: Bookmark) {
        guard let bookId = book?.id else { return }
        
        do {
            try playbackRepository.deleteBookmark(bookmark.id, for: bookId)
            loadBookmarks()
        } catch {
            logger.error("Failed to delete bookmark: \(error.localizedDescription)")
        }
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let hours = Int(time) / 3600
        let minutes = (Int(time) % 3600) / 60
        let seconds = Int(time) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
}
