//
//  PlayerView.swift
//  Run&Read Studio
//
//  Full audiobook player interface with chapter navigation and bookmarks
//

import SwiftUI

struct PlayerView: View {
    @State private var viewModel: PlayerViewModel
    private var audioPlayer = AudioPlayerService.shared
    @Environment(\.dismiss) private var dismiss
    let book: Book

    init(book: Book) {
        self.book = book
        self._viewModel = State(initialValue: PlayerViewModel())
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerSection

            Divider()

            // Main content
            if viewModel.isLoading {
                loadingView
            } else if let error = viewModel.errorMessage {
                errorView(error)
            } else {
                playerContent
            }
        }
        .frame(minWidth: 600, minHeight: 400)
        .task {
            await viewModel.loadBook(book)
        }
        .onDisappear {
            // Stop playback when player is dismissed
            viewModel.stop()
        }
        .sheet(isPresented: $viewModel.showBookmarkSheet) {
            bookmarkCreationSheet
        }
    }
    
    // MARK: - Header
    
    private var headerSection: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(book.title)
                    .font(.title2)
                    .fontWeight(.semibold)

                if let author = book.author {
                    Text(author)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Text("Page \(audioPlayer.currentPageNumber)")
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.1))
                .cornerRadius(8)

            Button("Close") {
                dismiss()
            }
            .buttonStyle(.borderless)
        }
        .padding()
    }
    
    // MARK: - Player Content
    
    private var playerContent: some View {
        VStack(spacing: 24) {
            Spacer()
            
            // Time display
            timeSection
            
            // Progress slider
            progressSlider
            
            // Playback controls
            playbackControls
            
            // Speed and chapter controls
            HStack(spacing: 32) {
                speedControl
                chapterControls
            }
            
            Spacer()
            
            // Bookmarks section
            bookmarksSection
        }
        .padding(32)
    }
    
    private var timeSection: some View {
        HStack {
            Text(viewModel.currentTimeFormatted)
                .font(.system(.body, design: .monospaced))
                .foregroundColor(.secondary)
            
            Spacer()
            
            Text("-\(viewModel.remainingTimeFormatted)")
                .font(.system(.body, design: .monospaced))
                .foregroundColor(.secondary)
        }
    }
    
    private var progressSlider: some View {
        Slider(
            value: Binding(
                get: { audioPlayer.currentTime },
                set: { viewModel.seek(to: $0) }
            ),
            in: 0...max(audioPlayer.duration, 1)
        )
        .accentColor(.accentColor)
    }
    
    private var playbackControls: some View {
        HStack(spacing: 24) {
            // Skip back 15s
            Button(action: viewModel.seekBackward) {
                Image(systemName: "gobackward.15")
                    .font(.title)
            }
            .buttonStyle(.plain)
            .help("Skip back 15 seconds")
            
            // Previous chapter
            Button(action: viewModel.previousChapter) {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
            }
            .buttonStyle(.plain)
            .help("Previous chapter")
            
            // Play/Pause
            Button(action: viewModel.togglePlayPause) {
                Image(systemName: audioPlayer.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 64))
                    .foregroundColor(.accentColor)
            }
            .buttonStyle(.plain)
            .help(audioPlayer.isPlaying ? "Pause" : "Play")
            
            // Next chapter
            Button(action: viewModel.nextChapter) {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
            }
            .buttonStyle(.plain)
            .help("Next chapter")
            
            // Skip forward 15s
            Button(action: viewModel.seekForward) {
                Image(systemName: "goforward.15")
                    .font(.title)
            }
            .buttonStyle(.plain)
            .help("Skip forward 15 seconds")
        }
    }
    
    private var speedControl: some View {
        HStack(spacing: 12) {
            Text("Speed:")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                Button(action: { viewModel.setPlaybackRate(rate) }) {
                    Text("\(rate, specifier: "%.2g")×")
                        .font(.subheadline)
                        .fontWeight(abs(audioPlayer.playbackRate - rate) < 0.01 ? .bold : .regular)
                        .foregroundColor(abs(audioPlayer.playbackRate - rate) < 0.01 ? .accentColor : .primary)
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    private var chapterControls: some View {
        HStack(spacing: 12) {
            Text("Chapter Navigation:")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Button(action: viewModel.previousChapter) {
                Label("Previous", systemImage: "chevron.left")
                    .font(.subheadline)
            }
            
            Button(action: viewModel.nextChapter) {
                Label("Next", systemImage: "chevron.right")
                    .font(.subheadline)
            }
        }
    }
    
    // MARK: - Bookmarks
    
    private var bookmarksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Bookmarks")
                    .font(.headline)
                
                Spacer()
                
                Button(action: { viewModel.showBookmarkSheet = true }) {
                    Label("Add Bookmark", systemImage: "bookmark.fill")
                        .font(.subheadline)
                }
            }
            
            if viewModel.bookmarks.isEmpty {
                Text("No bookmarks yet")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(viewModel.bookmarks) { bookmark in
                            bookmarkRow(bookmark)
                        }
                    }
                }
                .frame(maxHeight: 150)
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(12)
    }
    
    private func bookmarkRow(_ bookmark: Bookmark) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(bookmark.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                HStack(spacing: 8) {
                    Text("Page \(bookmark.position.pageNumber)")
                    Text("•")
                    Text(bookmark.position.displayTime)
                }
                .font(.caption)
                .foregroundColor(.secondary)
                
                if let note = bookmark.note {
                    Text(note)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            
            Spacer()
            
            Button(action: { viewModel.jumpToBookmark(bookmark) }) {
                Image(systemName: "play.circle")
                    .font(.title3)
            }
            .buttonStyle(.plain)
            .help("Jump to bookmark")
            
            Button(action: { viewModel.deleteBookmark(bookmark) }) {
                Image(systemName: "trash")
                    .font(.subheadline)
                    .foregroundColor(.red)
            }
            .buttonStyle(.plain)
            .help("Delete bookmark")
        }
        .padding(12)
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(8)
    }
    
    // MARK: - Bookmark Creation Sheet
    
    private var bookmarkCreationSheet: some View {
        VStack(spacing: 16) {
            Text("Add Bookmark")
                .font(.title2)
                .fontWeight(.semibold)
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Title")
                    .font(.subheadline)
                    .fontWeight(.medium)
                TextField("Bookmark title", text: $viewModel.newBookmarkTitle)
                    .textFieldStyle(.roundedBorder)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Note (optional)")
                    .font(.subheadline)
                    .fontWeight(.medium)
                TextField("Add a note", text: $viewModel.newBookmarkNote)
                    .textFieldStyle(.roundedBorder)
            }
            
            HStack(spacing: 12) {
                Text("At: Page \(audioPlayer.currentPageNumber) • \(viewModel.currentTimeFormatted)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            
            HStack(spacing: 12) {
                Button("Cancel") {
                    viewModel.showBookmarkSheet = false
                    viewModel.newBookmarkTitle = ""
                    viewModel.newBookmarkNote = ""
                }
                
                Button("Add") {
                    viewModel.createBookmark()
                }
                .disabled(viewModel.newBookmarkTitle.isEmpty)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 400)
    }
    
    // MARK: - Loading & Error
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            if let progress = viewModel.preparingProgress {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .frame(maxWidth: 360)
                Text("Preparing audiobook for playback... \(Int(progress * 100))%")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                ProgressView()
                    .scaleEffect(1.5)
                Text("Loading audiobook...")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func errorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundColor(.red)
            
            Text("Error")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Preview

#Preview("Player View") {
    let book = Book(
        id: BookId(),
        title: "Sample Audiobook",
        author: "Sample Author",
        importedAt: Date(),
        sourceFilePath: "/tmp/test.epub",
        pages: [],
        generationProfile: nil,
        startingPageNumber: 1
    )

    PlayerView(book: book)
        .frame(width: 700, height: 500)
}
