//
//  MainView.swift
//  Run&Read Studio
//
//  Main app view with sidebar navigation
//

import SwiftUI

struct MainView: View {
    @StateObject private var libraryViewModel: LibraryViewModel
    @StateObject private var importViewModel: ImportViewModel
    @State private var showingDeleteConfirmation = false
    @State private var bookToDelete: Book?

    init() {
        let fileSystemManager = FileSystemManager.shared
        let bookRepository = BookRepository()
        let preferencesManager = PreferencesManager.shared

        let indexingService = LibraryIndexingService(
            fileSystemManager: fileSystemManager,
            bookRepository: bookRepository
        )
        let importService = BookImportService(bookRepository: bookRepository)

        _libraryViewModel = StateObject(wrappedValue: LibraryViewModel(
            indexingService: indexingService,
            preferencesManager: preferencesManager
        ))
        _importViewModel = StateObject(wrappedValue: ImportViewModel(
            importService: importService
        ))
    }

    var body: some View {
        NavigationSplitView {
            // Sidebar
            sidebarView
        } detail: {
            // Detail view
            if let index = libraryViewModel.books.firstIndex(where: { $0.id == libraryViewModel.selectedBook?.id }) {
                BookDetailView(book: $libraryViewModel.books[index])
            } else {
                placeholderView
            }
        }
        .frame(minWidth: 900, minHeight: 600)
        .overlay {
            if showingDeleteConfirmation, let book = bookToDelete {
                ZStack {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                        .onTapGesture {
                            showingDeleteConfirmation = false
                            bookToDelete = nil
                        }
                    
                    DeleteConfirmationDialog(
                        bookTitle: book.title,
                        onConfirm: {
                            Task {
                                await libraryViewModel.deleteBook(book)
                                showingDeleteConfirmation = false
                                bookToDelete = nil
                            }
                        },
                        onCancel: {
                            showingDeleteConfirmation = false
                            bookToDelete = nil
                        }
                    )
                    .background(Color(NSColor.windowBackgroundColor))
                    .cornerRadius(12)
                    .shadow(radius: 20)
                }
            }
        }
    }

    private var sidebarView: some View {
        VStack(spacing: 0) {
            // Sidebar header
            HStack {
                Text("Library")
                    .font(.title2)
                    .fontWeight(.bold)
                Spacer()
            }
            .padding(16)

            Divider()

            // Library view
            LibraryView(
                viewModel: libraryViewModel,
                importViewModel: importViewModel,
                showingDeleteConfirmation: $showingDeleteConfirmation,
                bookToDelete: $bookToDelete
            )
        }
        .frame(minWidth: 350, idealWidth: 400)
    }

    private var placeholderView: some View {
        VStack(spacing: 16) {
            Image(systemName: "book.closed")
                .font(.system(size: 48))
                .foregroundColor(.appPrimary.opacity(0.3))

            Text("Select a book to view details")
                .font(.title3)
                .foregroundColor(.appPrimary.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appSurface)
    }
}

// MARK: - Previews

#Preview("Main View") {
    MainView()
        .frame(width: 1200, height: 800)
}

#Preview("Dark Mode") {
    MainView()
        .frame(width: 1200, height: 800)
        .preferredColorScheme(.dark)
}
