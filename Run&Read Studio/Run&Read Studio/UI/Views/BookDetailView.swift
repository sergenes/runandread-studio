//
//  BookDetailView.swift
//  Run&Read Studio
//
//  Detailed view of a selected book
//

import SwiftUI

struct BookDetailView: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Header
            headerView

            Divider()

            // Chapter list
            Text("Chapters")
                .font(.headline)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(book.chapters) { chapter in
                        ChapterCard(chapter: chapter)
                    }
                }
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.appSurface)
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(book.title)
                .font(.largeTitle)
                .fontWeight(.bold)

            if let author = book.author {
                Text(author)
                    .font(.title3)
                    .foregroundColor(.appPrimary.opacity(0.7))
            }

            HStack(spacing: 20) {
                InfoLabel(
                    icon: "doc.text",
                    text: "\(book.chapters.count) chapters"
                )

                InfoLabel(
                    icon: "textformat.size",
                    text: formattedCharacterCount
                )

                InfoLabel(
                    icon: "clock",
                    text: formattedReadingTime
                )
            }
            .font(.subheadline)
            .foregroundColor(.appPrimary.opacity(0.6))
        }
    }

    private var formattedCharacterCount: String {
        let count = book.totalCharacterCount
        if count < 1000 {
            return "\(count) characters"
        } else if count < 1_000_000 {
            return String(format: "%.1fK characters", Double(count) / 1000)
        } else {
            return String(format: "%.1fM characters", Double(count) / 1_000_000)
        }
    }

    private var formattedReadingTime: String {
        let seconds = book.estimatedReadingTimeSeconds
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m estimated"
        } else {
            return "\(minutes)m estimated"
        }
    }
}

private struct InfoLabel: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(text)
        }
    }
}

private struct ChapterCard: View {
    let chapter: Chapter

    var body: some View {
        HStack(spacing: 12) {
            // Order indicator
            Text("\(chapter.order + 1)")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.appPrimary.opacity(0.5))
                .frame(width: 30)

            // Chapter info
            VStack(alignment: .leading, spacing: 4) {
                Text(chapter.title)
                    .font(.body)
                    .foregroundColor(.appPrimary)

                Text("\(chapter.characterCount) characters")
                    .font(.caption)
                    .foregroundColor(.appPrimary.opacity(0.6))
            }

            Spacer()

            // Status indicator (placeholder for M3)
            Image(systemName: "circle")
                .foregroundColor(.gray)
                .font(.caption)
        }
        .padding(12)
        .background(Color.appSurface)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.appPrimary.opacity(0.1), lineWidth: 1)
        )
    }
}

// MARK: - Previews

#Preview("Book Detail") {
    BookDetailView(book: MockData.sampleBook1)
        .frame(width: 600, height: 700)
}

#Preview("Book with Multiple Chapters") {
    BookDetailView(book: MockData.sampleBook1)
        .frame(width: 600, height: 700)
}

#Preview("Dark Mode") {
    BookDetailView(book: MockData.sampleBook2)
        .frame(width: 600, height: 700)
        .preferredColorScheme(.dark)
}
