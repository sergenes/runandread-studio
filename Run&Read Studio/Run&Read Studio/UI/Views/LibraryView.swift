//
//  LibraryView.swift
//  Run&Read Studio
//
//  Main library view displaying all imported books
//

import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Bindable var viewModel: LibraryViewModel
    @Bindable var importViewModel: ImportViewModel
    @State private var showingImporter = false
    @State private var showingImportMenu = false
    @State private var showingPlayer = false
    @Binding var showingDeleteConfirmation: Bool
    @Binding var bookToDelete: Book?

    var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            toolbarView

            Divider()

            // Main content
            if viewModel.isLoading {
                loadingView
            } else if viewModel.books.isEmpty {
                emptyStateView
            } else {
                contentView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appSurface)
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.plainText, .epub, .pdf],
            allowsMultipleSelection: false
        ) { result in
            handleFileSelection(result)
        }
        .sheet(item: $importViewModel.importedDocument) { document in
            ImportFlowView(viewModel: importViewModel) { book in
                viewModel.books.append(book)
                viewModel.selectBook(book)
                importViewModel.reset()
            }
        }
        .alert("Import Error", isPresented: .constant(importViewModel.errorMessage != nil)) {
            Button("OK") {
                importViewModel.errorMessage = nil
            }
        } message: {
            Text(importViewModel.errorMessage ?? "")
        }
        .alert("Library Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }

        .onAppear {
            viewModel.loadLibrary()
        }
    }

    private var toolbarView: some View {
        VStack(alignment: .leading) {
            HStack(spacing: 16) {
                // Import button with menu
                Menu {
                    Button(action: { showingImporter = true }) {
                        Label("From File", systemImage: "doc")
                    }
                    Button(action: { importFromClipboard() }) {
                        Label("From Clipboard", systemImage: "doc.on.clipboard")
                    }
                } label: {
                    Label("Import", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel("Import book")
                .accessibilityHint("Import a book from file or clipboard")
                // Search
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.appPrimary.opacity(0.5))
                    TextField("Search library", text: $viewModel.searchText)
                        .textFieldStyle(.plain)
                }
                .padding(8)
                .background(Color.appPrimary.opacity(0.05))
                .cornerRadius(8)
                .frame(maxWidth: .infinity)
                Spacer()

            }
            
            // Sort
//            Picker("Sort", selection: $viewModel.sortOrder) {
//                Text("Title A-Z").tag(LibraryViewModel.SortOrder.titleAscending)
//                Text("Title Z-A").tag(LibraryViewModel.SortOrder.titleDescending)
//                Text("Newest First").tag(LibraryViewModel.SortOrder.importDateDescending)
//                Text("Oldest First").tag(LibraryViewModel.SortOrder.importDateAscending)
//            }
//            .pickerStyle(.menu)
//            .frame(width: 150)
        }.padding(16)
    }

    private var contentView: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(viewModel.filteredAndSortedBooks) { book in
                    BookCard(
                        book: book,
                        isSelected: viewModel.selectedBook?.id == book.id,
                        onSelect: { viewModel.selectBook(book) },
                        onDelete: {
                            bookToDelete = book
                            showingDeleteConfirmation = true
                        },
                        onPlay: {
                            viewModel.selectBook(book)
                            showingPlayer = true
                        }
                    )
                }
            }
            .padding(16)
        }
        .sheet(isPresented: $showingPlayer) {
            if let selectedBook = viewModel.selectedBook {
                PlayerView(book: selectedBook)
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text("Loading library...")
                .foregroundColor(.appPrimary.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyStateView: some View {
        VStack(spacing: 24) {
            Image(systemName: "book.closed")
                .font(.system(size: 64))
                .foregroundColor(.appPrimary.opacity(0.3))

            VStack(spacing: 8) {
                Text("No Books Yet")
                    .font(.title2)
                    .fontWeight(.medium)

                Text("Import a book to get started")
                    .foregroundColor(.appPrimary.opacity(0.7))
            }

            Menu {
                Button(action: { showingImporter = true }) {
                    Label("From File", systemImage: "doc")
                }
                Button(action: { importFromClipboard() }) {
                    Label("From Clipboard", systemImage: "doc.on.clipboard")
                }
            } label: {
                Label("Import Book", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func handleFileSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            importViewModel.importFile(url: url)
        case .failure(let error):
            viewModel.errorMessage = error.localizedDescription
        }
    }

    private func importFromClipboard() {
        importViewModel.importFromClipboard()
    }
}

// MARK: - Previews

#Preview("Library with Books") {
    LibraryView(
        viewModel: {
            let vm = LibraryViewModel(
                indexingService: LibraryIndexingService(
                    fileSystemManager: FileSystemManager.shared,
                    bookRepository: BookRepository()
                ),
                preferencesManager: PreferencesManager.shared
            )
            vm.books = MockData.sampleBooks
            return vm
        }(),
        importViewModel: ImportViewModel(importService: BookImportService(bookRepository: BookRepository())),
        showingDeleteConfirmation: .constant(false),
        bookToDelete: .constant(nil)
    )
    .frame(width: 500, height: 700)
}

#Preview("Empty Library") {
    LibraryView(
        viewModel: LibraryViewModel(
            indexingService: LibraryIndexingService(
                fileSystemManager: FileSystemManager.shared,
                bookRepository: BookRepository()
            ),
            preferencesManager: PreferencesManager.shared
        ),
        importViewModel: ImportViewModel(importService: BookImportService(bookRepository: BookRepository())),
        showingDeleteConfirmation: .constant(false),
        bookToDelete: .constant(nil)
    )
    .frame(width: 500, height: 700)
}

#Preview("Dark Mode") {
    LibraryView(
        viewModel: {
            let vm = LibraryViewModel(
                indexingService: LibraryIndexingService(
                    fileSystemManager: FileSystemManager.shared,
                    bookRepository: BookRepository()
                ),
                preferencesManager: PreferencesManager.shared
            )
            vm.books = MockData.sampleBooks
            return vm
        }(),
        importViewModel: ImportViewModel(importService: BookImportService(bookRepository: BookRepository())),
        showingDeleteConfirmation: .constant(false),
        bookToDelete: .constant(nil)
    )
    .frame(width: 500, height: 700)
    .preferredColorScheme(.dark)
}
