//
//  LibraryViewModel.swift
//  Run&Read Studio
//
//  ViewModel for the Library view
//

import Foundation
import OSLog

private let logger = Logger.app

@MainActor
@Observable
class LibraryViewModel {
    var books: [Book] = []
    var selectedBook: Book?
    var isLoading = false
    var searchText = ""
    var sortOrder: SortOrder = .importDateDescending
    var errorMessage: String?

    enum SortOrder {
        case titleAscending
        case titleDescending
        case importDateAscending
        case importDateDescending
    }

    private let indexingService: LibraryIndexingService
    private let preferencesManager: PreferencesManager
    private var searchDebounceTask: Task<Void, Never>?

    init(indexingService: LibraryIndexingService, preferencesManager: PreferencesManager) {
        self.indexingService = indexingService
        self.preferencesManager = preferencesManager

        // Load saved preferences
        if let savedOrder = SortOrder(from: preferencesManager.librarySortOrder) {
            self.sortOrder = savedOrder
        }
    }

    /// Called when searchText changes to trigger debounced update
    func searchTextDidChange() {
        searchDebounceTask?.cancel()
        searchDebounceTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled {
                // Trigger UI update by accessing a property
                _ = self.filteredAndSortedBooks
            }
        }
    }

    /// Called when sort order changes to save preferences
    func sortOrderDidChange() {
        if let prefsOrder = sortOrder.toLibrarySortOrder() {
            preferencesManager.librarySortOrder = prefsOrder
        }
    }

    var filteredAndSortedBooks: [Book] {
        let filtered = searchText.isEmpty ? books : books.filter { book in
            book.title.localizedCaseInsensitiveContains(searchText) ||
            (book.author?.localizedCaseInsensitiveContains(searchText) ?? false)
        }

        return filtered.sorted { lhs, rhs in
            switch sortOrder {
            case .titleAscending:
                return lhs.title < rhs.title
            case .titleDescending:
                return lhs.title > rhs.title
            case .importDateAscending:
                return lhs.importedAt < rhs.importedAt
            case .importDateDescending:
                return lhs.importedAt > rhs.importedAt
            }
        }
    }

    func loadLibrary() {
        Task {
            isLoading = true
            errorMessage = nil

            do {
                books = try await indexingService.scanLibrary()
                logger.info("Loaded \(self.books.count) books")

                // Restore last selected book
                if let lastBookId = preferencesManager.lastViewedBookId,
                   let book = books.first(where: { $0.id.value == lastBookId }) {
                    selectedBook = book
                }
            } catch {
                logger.error("Failed to load library: \(error.localizedDescription)")
                errorMessage = "Failed to load library: \(error.localizedDescription)"
            }

            isLoading = false
        }
    }

    func selectBook(_ book: Book) {
        selectedBook = book
        preferencesManager.lastViewedBookId = book.id.value
    }

    func deleteBook(_ book: Book) async {
        do {
            // Check if book has active generation job
            let jobs = try SynthesisJobRepository.shared.loadAllJobs(for: book.id)
            if let activeJob = jobs.first(where: { $0.status == .running }) {
                errorMessage = "Cannot delete book while audio generation is in progress. Please wait for generation to complete or pause it first."
                logger.warning("Blocked deletion attempt - active job running for book: \(book.title)")
                return
            }
            
            // Delete all resources (pages, audio, metadata, jobs)
            let repository = BookRepository()
            try repository.deleteAllResources(bookId: book.id)
            
            // Remove from books array
            if let index = books.firstIndex(where: { $0.id == book.id }) {
                books.remove(at: index)
            }
            
            // Clear selection if deleted book was selected
            if selectedBook?.id == book.id {
                selectedBook = nil
                preferencesManager.lastViewedBookId = nil
            }
            
            logger.info("Successfully deleted book: \(book.title) [\(book.id.value)]")
            
        } catch {
            logger.error("Failed to delete book: \(error.localizedDescription)")
            errorMessage = "Failed to delete book: \(error.localizedDescription)"
        }
    }
}

extension LibraryViewModel.SortOrder {
    init?(from prefsOrder: LibrarySortOrder) {
        switch prefsOrder {
        case .titleAscending: self = .titleAscending
        case .titleDescending: self = .titleDescending
        case .dateImportedAscending: self = .importDateAscending
        case .dateImportedDescending: self = .importDateDescending
        default: return nil
        }
    }

    func toLibrarySortOrder() -> LibrarySortOrder? {
        switch self {
        case .titleAscending: return .titleAscending
        case .titleDescending: return .titleDescending
        case .importDateAscending: return .dateImportedAscending
        case .importDateDescending: return .dateImportedDescending
        }
    }
}
