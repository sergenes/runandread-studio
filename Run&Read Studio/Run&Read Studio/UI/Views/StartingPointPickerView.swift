//
//  StartingPointPickerView.swift
//  Run&Read Studio
//
//  View for selecting the starting chapter/page for audiobook conversion
//

import SwiftUI

struct StartingPointPickerView: View {
    let document: ImportedDocument
    let selectedIndex: Int
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(spacing: 16) {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(document.chapters.enumerated()), id: \.element.order) { index, chapter in
                        ChapterRowView(
                            chapter: chapter,
                            isSelected: index == selectedIndex,
                            onSelect: { onSelect(index) }
                        )
                    }
                }
                .padding(.vertical, 8)
            }
            .frame(maxHeight: 250)
        }
    }
}

private struct ChapterRowView: View {
    let chapter: ImportedChapter
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                // Selection indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .appAccent : .appPrimary.opacity(0.3))
                    .font(.title3)

                // Chapter info
                VStack(alignment: .leading, spacing: 4) {
                    Text(chapter.title)
                        .font(.body)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundColor(.appPrimary)
                        .lineLimit(2)

                    Text(previewText)
                        .font(.caption)
                        .foregroundColor(.appPrimary.opacity(0.6))
                        .lineLimit(2)
                }

                Spacer()

                // Character count
                Text("\(chapter.text.count) chars")
                    .font(.caption)
                    .foregroundColor(.appPrimary.opacity(0.5))
            }
            .padding(12)
            .background(isSelected ? Color.appAccent.opacity(0.1) : Color.appSurface)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.appAccent : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var previewText: String {
        let trimmed = chapter.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let preview = String(trimmed.prefix(100))
        return preview.count < trimmed.count ? preview + "..." : preview
    }
}

// MARK: - Previews

#Preview("Starting Point Picker") {
    StartingPointPickerView(
        document: MockData.sampleImportedDocument,
        selectedIndex: 1,
        onSelect: { _ in }
    )
    .padding()
    .frame(width: 500, height: 400)
}

#Preview("Dark Mode") {
    StartingPointPickerView(
        document: MockData.sampleImportedDocument,
        selectedIndex: 0,
        onSelect: { _ in }
    )
    .padding()
    .frame(width: 500, height: 400)
    .preferredColorScheme(.dark)
}
