//
//  ImportViewModel.swift
//  Run&Read Studio
//
//  ViewModel for the import flow
//

import Foundation
import AppKit
import OSLog

private let logger = Logger.ingestion

@MainActor
@Observable
class ImportViewModel {
    var importedDocument: ImportedDocument?
    var isImporting = false
    var errorMessage: String?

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

    func updateMetadata(title: String, author: String?) {
        importedDocument?.title = title
        importedDocument?.author = author
    }

    func reset() {
        importedDocument = nil
        errorMessage = nil
    }

    func importFromClipboard() {
        Task {
            isImporting = true
            errorMessage = nil

            // Get text from clipboard
            let pasteboard = NSPasteboard.general
            guard let text = pasteboard.string(forType: .string), !text.isEmpty else {
                errorMessage = "No text found in clipboard"
                isImporting = false
                logger.warning("Clipboard import failed: no text")
                return
            }

            // Create ImportedDocument from clipboard text
            let document = ImportedDocument(
                sourceURL: nil,
                format: .clipboard,
                title: "Untitled",
                author: nil,
                fullText: text
            )

            importedDocument = document
            logger.info("Clipboard text imported: \(text.count) characters")
            isImporting = false
        }
    }
}
