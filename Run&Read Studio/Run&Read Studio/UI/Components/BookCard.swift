//
//  BookCard.swift
//  Run&Read Studio
//
//  Card component for displaying book information in the library
//

import SwiftUI

struct BookCard: View {
    let book: Book
    let isSelected: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void
    let onPlay: (() -> Void)?

    @State private var audioStatus: BookAudioStatus?
    @State private var storageUsage: UInt64?
    @State private var refreshTrigger: UUID = UUID()

    init(
        book: Book,
        isSelected: Bool,
        onSelect: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onPlay: (() -> Void)? = nil
    ) {
        self.book = book
        self.isSelected = isSelected
        self.onSelect = onSelect
        self.onDelete = onDelete
        self.onPlay = onPlay
    }
    
    /// Force a refresh of audio status and storage
    func refresh() {
        refreshTrigger = UUID()
    }

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 16) {
                // Book info
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(book.title)
                            .font(.headline)
                            .foregroundColor(.appPrimary)
                            .lineLimit(2)

                        Spacer()

                        // Audio status badge
                        if let status = audioStatus, status.status != .noAudio {
                            AudioStatusBadge(status: status)
                        }
                    }

                    if let author = book.author {
                        Text(author)
                            .font(.subheadline)
                            .foregroundColor(.appPrimary.opacity(0.7))
                    }

                    HStack(spacing: 12) {
                        Label("\(formattedCharacterCount)", systemImage: "doc.text")
                        Label(formattedReadingTime, systemImage: "clock")
                        
                        // Storage usage (only show if audio exists)
                        if let usage = storageUsage, usage > 0 {
                            Label(Book.formatStorageSize(usage), systemImage: "internaldrive")
                        }
                    }
                    .font(.caption)
                    .foregroundColor(.appPrimary.opacity(0.6))

                    if let status = audioStatus, status.status == .inProgress {
                        ProgressView(value: status.progressPercentage)
                            .tint(.orange)
                            .frame(height: 4)
                    }
                }

                // Play button for completed audiobooks (when selected)
                if isSelected,
                   let status = audioStatus,
                   status.status == .completed,
                   let onPlay = onPlay {
                    Button(action: {
                        onPlay()
                    }) {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.appAccent)
                    }
                    .buttonStyle(.plain)
                    .help("Play audiobook")
                }

                Spacer()
            }
            .padding(16)
            .background(isSelected ? Color.appAccent.opacity(0.1) : Color.appSurface)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.appAccent : Color.clear, lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.05), radius: 2, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint("Double-click to view book details")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .contextMenu {
            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("Delete Book", systemImage: "trash")
            }
        }
        .onAppear {
            loadAudioStatus()
            loadStorageUsage()
        }
        .onChange(of: refreshTrigger) { _, _ in
            loadAudioStatus()
            loadStorageUsage()
        }
        .onChange(of: book.id) { _, _ in
            // Reload when book changes
            loadAudioStatus()
            loadStorageUsage()
        }
        .onReceive(NotificationCenter.default.publisher(for: .bookAudioUpdated)) { notification in
            // Reload if this book's audio was updated
            if let bookIdString = notification.userInfo?["bookId"] as? String,
               bookIdString == book.id.value.uuidString {
                loadAudioStatus()
                loadStorageUsage()
            }
        }
    }

    private func loadAudioStatus() {
        // Invalidate cache to force fresh status check
        BookAudioStatusService.shared.invalidateCache(for: book.id)
        audioStatus = BookAudioStatusService.shared.getStatus(for: book.id)
    }
    
    private func loadStorageUsage() {
        Task.detached(priority: .utility) {
            let usage = book.calculateAudioStorageUsage()
            await MainActor.run {
                storageUsage = usage
            }
        }
    }

    private var formattedCharacterCount: String {
        let count = book.totalCharacterCount
        if count < 1000 {
            return "\(count) chars"
        } else if count < 1_000_000 {
            return String(format: "%.1fK chars", Double(count) / 1000)
        } else {
            return String(format: "%.1fM chars", Double(count) / 1_000_000)
        }
    }

    private var formattedReadingTime: String {
        let seconds = book.estimatedReadingTimeSeconds
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
    
    private var accessibilityDescription: String {
        var description = "Book: \(book.title)"
        
        if let author = book.author {
            description += ", by \(author)"
        }
        
        description += ", \(formattedCharacterCount), \(formattedReadingTime) reading time"
        
        if let status = audioStatus {
            switch status.status {
            case .noAudio:
                description += ", no audio generated"
            case .inProgress:
                description += ", \(Int(status.progressPercentage * 100))% audio generated"
            case .completed:
                description += ", audio complete"
            }
        }
        
        if let usage = storageUsage, usage > 0 {
            description += ", using \(Book.formatStorageSize(usage))"
        }
        
        return description
    }

}

// MARK: - Audio Status Badge

private struct AudioStatusBadge: View {
    let status: BookAudioStatus

    var body: some View {
        Text(status.displayStatus)
            .font(.caption2)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(backgroundColor)
            .cornerRadius(4)
    }

    private var backgroundColor: Color {
        switch status.status {
        case .noAudio:
            return .gray
        case .inProgress:
            return .orange
        case .completed:
            return .green
        }
    }
}

// MARK: - Previews

#Preview("Book Cards - Unselected") {
    VStack(spacing: 12) {
        BookCard(
            book: MockData.sampleBook1,
            isSelected: false,
            onSelect: {},
            onDelete: {}
        )

        BookCard(
            book: MockData.sampleBook2,
            isSelected: false,
            onSelect: {},
            onDelete: {}
        )

        BookCard(
            book: MockData.sampleBook3,
            isSelected: false,
            onSelect: {},
            onDelete: {}
        )
    }
    .padding()
    .frame(width: 400)
}

#Preview("Book Card - Selected") {
    BookCard(
        book: MockData.sampleBook1,
        isSelected: true,
        onSelect: {},
        onDelete: {}
    )
    .padding()
    .frame(width: 400)
}

#Preview("Dark Mode") {
    VStack(spacing: 12) {
        BookCard(
            book: MockData.sampleBook1,
            isSelected: false,
            onSelect: {},
            onDelete: {}
        )

        BookCard(
            book: MockData.sampleBook2,
            isSelected: true,
            onSelect: {},
            onDelete: {}
        )
    }
    .padding()
    .frame(width: 400)
    .preferredColorScheme(.dark)
}
