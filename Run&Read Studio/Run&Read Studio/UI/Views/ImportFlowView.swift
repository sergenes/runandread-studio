//
//  ImportFlowView.swift
//  Run&Read Studio
//
//  Multi-step import flow for books
//

import SwiftUI

struct ImportFlowView: View {
    @ObservedObject var viewModel: ImportViewModel
    let onComplete: (Book) -> Void

    @State private var editedTitle: String = ""
    @State private var editedAuthor: String = ""

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerView

            Divider()

            // Content
            metadataStepView
        }
        .frame(width: 600, height: 400)
        .onAppear {
            if let document = viewModel.importedDocument {
                editedTitle = document.title
                editedAuthor = document.author ?? ""
            }
        }
    }

    private var headerView: some View {
        HStack {
            Text("Import Book")
                .font(.title2)
                .fontWeight(.semibold)

            Spacer()

            if viewModel.isImporting {
                ProgressView()
                    .scaleEffect(0.8)
            }
        }
        .padding(20)
    }

    private var metadataStepView: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Book Information")
                    .font(.headline)

                TextField("Title", text: $editedTitle)
                    .textFieldStyle(.roundedBorder)

                TextField("Author (optional)", text: $editedAuthor)
                    .textFieldStyle(.roundedBorder)

                if let document = viewModel.importedDocument {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.text")
                        Text("\(document.fullText.count) characters")
                    }
                    .font(.caption)
                    .foregroundColor(.primary.opacity(0.6))
                }
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .foregroundColor(.red)
                    .font(.caption)
            }

            Spacer()

            HStack(spacing: 12) {
                ActionButton(title: "Import", style: .primary) {
                    saveMetadataAndImport()
                }
            }
        }
        .padding(24)
    }

    private func saveMetadataAndImport() {
        viewModel.updateMetadata(
            title: editedTitle.isEmpty ? viewModel.importedDocument?.title ?? "Untitled" : editedTitle,
            author: editedAuthor.isEmpty ? nil : editedAuthor
        )
        viewModel.saveBook(onComplete: onComplete)
    }
}

// MARK: - Previews

#Preview("Import Flow - Metadata Step") {
    ImportFlowView(
        viewModel: {
            let vm = ImportViewModel(importService: BookImportService(bookRepository: BookRepository()))
            vm.importedDocument = MockData.sampleImportedDocument
            return vm
        }(),
        onComplete: { _ in }
    )
}

#Preview("Dark Mode") {
    ImportFlowView(
        viewModel: {
            let vm = ImportViewModel(importService: BookImportService(bookRepository: BookRepository()))
            vm.importedDocument = MockData.sampleImportedDocument
            return vm
        }(),
        onComplete: { _ in }
    )
    .preferredColorScheme(.dark)
}
