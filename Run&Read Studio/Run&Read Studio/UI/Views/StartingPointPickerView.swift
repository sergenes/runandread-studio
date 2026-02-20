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
            Text("Select where to start (character offset)")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack {
                TextField("Character offset", value: Binding(
                    get: { selectedIndex },
                    set: { onSelect($0) }
                ), format: .number)
                .textFieldStyle(.roundedBorder)
                .frame(width: 150)

                Text("of \(document.fullText.count) total")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("Preview:")
                .font(.caption)
                .foregroundColor(.secondary)

            ScrollView {
                Text(previewText)
                    .font(.body)
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color.surface.opacity(0.5))
                    .cornerRadius(8)
            }
            .frame(maxHeight: 200)
        }
    }

    private var previewText: String {
        let startIndex = document.fullText.index(
            document.fullText.startIndex,
            offsetBy: min(selectedIndex, document.fullText.count),
            limitedBy: document.fullText.endIndex
        ) ?? document.fullText.startIndex

        let preview = String(document.fullText[startIndex...].prefix(200))
        return preview.trimmingCharacters(in: .whitespacesAndNewlines)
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
