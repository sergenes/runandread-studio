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

    @State private var currentStep: ImportStep = .metadata
    @State private var editedTitle: String = ""
    @State private var editedAuthor: String = ""

    enum ImportStep {
        case metadata
        case startingPoint
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerView

            Divider()

            // Content
            Group {
                switch currentStep {
                case .metadata:
                    metadataStepView
                case .startingPoint:
                    startingPointStepView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 600, height: 500)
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
                        Text("\(document.chapters.count) chapter(s)")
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
                if viewModel.importedDocument?.format != .txt {
                    ActionButton(title: "Next", style: .primary) {
                        saveMetadataAndContinue()
                    }
                } else {
                    ActionButton(title: "Import", style: .primary) {
                        saveMetadataAndImport()
                    }
                }
            }
        }
        .padding(24)
    }

    private var startingPointStepView: some View {
        VStack(spacing: 20) {
            Text("Select Starting Point")
                .font(.headline)

            Text("Choose the first chapter to include in your audiobook. This lets you skip front matter like the table of contents, copyright page, etc.")
                .font(.caption)
                .foregroundColor(.primary.opacity(0.7))
                .multilineTextAlignment(.center)

            if let document = viewModel.importedDocument {
                StartingPointPickerView(
                    document: document,
                    selectedIndex: document.startingPageIndex ?? 0,
                    onSelect: { index in
                        viewModel.updateStartingPoint(index)
                    }
                )
            }

            Spacer()

            HStack(spacing: 12) {
                ActionButton(title: "Back", style: .secondary) {
                    currentStep = .metadata
                }

                ActionButton(title: "Import", style: .primary) {
                    viewModel.saveBook(onComplete: onComplete)
                }
            }
        }
        .padding(24)
    }

    private func saveMetadataAndContinue() {
        viewModel.updateMetadata(
            title: editedTitle.isEmpty ? viewModel.importedDocument?.title ?? "Untitled" : editedTitle,
            author: editedAuthor.isEmpty ? nil : editedAuthor
        )
        currentStep = .startingPoint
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
