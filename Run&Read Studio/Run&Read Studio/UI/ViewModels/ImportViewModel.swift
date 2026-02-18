//
//  ImportViewModel.swift
//  Run&Read Studio
//
//  ViewModel for the import flow
//

import Foundation
import Combine
import OSLog

private let logger = Logger.ingestion

@MainActor
class ImportViewModel: ObservableObject {
    @Published var importedDocument: ImportedDocument?
    @Published var isImporting = false
    @Published var errorMessage: String?
    @Published var showingStartingPointPicker = false

    private let importService: BookImportService

    init(importService: BookImportService) {
        self.importService = importService
    }

    func importFile(url: URL) {
        Task {
            isImporting = true
            errorMessage = nil

            do {
                let document = try await importService.importDocument(from: url)
                importedDocument = document

                // For PDF/EPUB, show starting point picker
                if document.format != .txt {
                    showingStartingPointPicker = true
                }

                logger.info("File imported successfully: \(document.title)")
            } catch {
                logger.error("Import failed: \(error.localizedDescription)")
                errorMessage = error.localizedDescription
            }

            isImporting = false
        }
    }

    func saveBook(onComplete: @escaping (Book) -> Void) {
        guard let document = importedDocument else { return }

        Task {
            isImporting = true
            errorMessage = nil

            do {
                let book = try await importService.saveBook(document)
                logger.info("Book saved: \(book.title)")
                onComplete(book)
            } catch {
                logger.error("Failed to save book: \(error.localizedDescription)")
                errorMessage = "Failed to save book: \(error.localizedDescription)"
            }

            isImporting = false
        }
    }

    func updateStartingPoint(_ index: Int) {
        importedDocument?.startingPageIndex = index
    }

    func updateMetadata(title: String, author: String?) {
        importedDocument?.title = title
        importedDocument?.author = author
    }

    func reset() {
        importedDocument = nil
        errorMessage = nil
        showingStartingPointPicker = false
    }
}
