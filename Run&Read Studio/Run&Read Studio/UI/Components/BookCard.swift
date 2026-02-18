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

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 16) {
                // Status indicator
                StatusIndicator(status: bookStatus)

                // Book info
                VStack(alignment: .leading, spacing: 6) {
                    Text(book.title)
                        .font(.headline)
                        .foregroundColor(.appPrimary)
                        .lineLimit(2)

                    if let author = book.author {
                        Text(author)
                            .font(.subheadline)
                            .foregroundColor(.appPrimary.opacity(0.7))
                    }

                    HStack(spacing: 12) {
                        Label("\(formattedCharacterCount)", systemImage: "doc.text")
                        Label(formattedReadingTime, systemImage: "clock")
                    }
                    .font(.caption)
                    .foregroundColor(.appPrimary.opacity(0.6))

                    if let progress = conversionProgress {
                        ProgressView(value: progress)
                            .tint(.appAccent)
                            .frame(height: 4)
                    }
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
    }

    private var bookStatus: BookStatus {
        // TODO: Calculate actual status from synthesis job
        if book.generationProfile == nil {
            return .textOnly
        }
        // For now, return textOnly
        return .textOnly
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

    private var conversionProgress: Double? {
        // TODO: Calculate from synthesis job
        return nil
    }
}

enum BookStatus {
    case textOnly
    case readyToConvert
    case partlyConverted
    case audioAvailable
}

private struct StatusIndicator: View {
    let status: BookStatus

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 12, height: 12)
    }

    private var color: Color {
        switch status {
        case .textOnly:
            return .gray
        case .readyToConvert:
            return .blue
        case .partlyConverted:
            return .orange
        case .audioAvailable:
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
            onSelect: {}
        )

        BookCard(
            book: MockData.sampleBook2,
            isSelected: false,
            onSelect: {}
        )

        BookCard(
            book: MockData.sampleBook3,
            isSelected: false,
            onSelect: {}
        )
    }
    .padding()
    .frame(width: 400)
}

#Preview("Book Card - Selected") {
    BookCard(
        book: MockData.sampleBook1,
        isSelected: true,
        onSelect: {}
    )
    .padding()
    .frame(width: 400)
}

#Preview("Dark Mode") {
    VStack(spacing: 12) {
        BookCard(
            book: MockData.sampleBook1,
            isSelected: false,
            onSelect: {}
        )

        BookCard(
            book: MockData.sampleBook2,
            isSelected: true,
            onSelect: {}
        )
    }
    .padding()
    .frame(width: 400)
    .preferredColorScheme(.dark)
}
