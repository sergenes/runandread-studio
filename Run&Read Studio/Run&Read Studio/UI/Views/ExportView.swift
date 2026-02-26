//
//  ExportView.swift
//  Run&Read Studio
//
//  Export interface for audiobooks
//

import SwiftUI
import UniformTypeIdentifiers

struct ExportView: View {
    @State private var viewModel: ExportViewModel
    @Environment(\.dismiss) private var dismiss
    let book: Book

    @State private var showingFilePicker = false
    @State private var selectedDestination: URL?

    init(book: Book) {
        self.book = book
        self._viewModel = State(initialValue: ExportViewModel())
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerSection
            
            Divider()
            
            // Main content
            if viewModel.isExporting {
                exportingView
            } else if viewModel.showSuccessMessage {
                successView
            } else {
                configurationView
            }
        }
        .frame(width: 600, height: 500)
        .task {
            viewModel.loadBook(book)
        }
        .onChange(of: selectedDestination) { _, newValue in
            if let url = newValue {
                Task {
                    await viewModel.export(to: url)
                }
            }
        }
    }
    
    // MARK: - Header
    
    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Export Audiobook")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text(book.title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button("Close") {
                dismiss()
            }
        }
        .padding()
    }
    
    // MARK: - Configuration
    
    private var configurationView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Format selection
                formatSection
                
                Divider()
                
                // Audio format (only for audio export)
                if viewModel.exportFormat == .audio {
                    audioFormatSection
                    Divider()
                }
                
                // Split configuration
                splitSection
                
                Divider()
                
                // Summary
                summarySection
                
                Spacer()
                HStack {
                    Spacer()
                    // Export button
                    Button(action: {
                        showingFilePicker = true
                    }) {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text("Export")
                        }
                        .frame(maxWidth: 250)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!viewModel.canExport)
                    .fileExporter(
                        isPresented: $showingFilePicker,
                        item: ExportItem(name: sanitizeFilename(book.title)),
                        contentTypes: [.folder],
                        defaultFilename: sanitizeFilename(book.title)
                    ) { result in
                        switch result {
                        case .success(let url):
                            // Use the selected folder directly
                            selectedDestination = url
                        case .failure(let error):
                            viewModel.errorMessage = error.localizedDescription
                        }
                    }
                    Spacer()
                }
                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding(.horizontal)
                }
            }
            .padding(24)
        }
    }
    
    private var formatSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Export Format")
                .font(.headline)
            
            ForEach(ExportJob.ExportFormat.allCases, id: \.self) { format in
                RadioButton(
                    title: format.displayName,
                    description: format.description,
                    isSelected: viewModel.exportFormat == format,
                    action: { viewModel.exportFormat = format }
                )
            }
        }
    }
    
    private var audioFormatSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Audio Format")
                .font(.headline)
            
            HStack(spacing: 16) {
                ForEach(ExportAudioFormat.allCases, id: \.self) { format in
                    Button(action: { viewModel.audioFormat = format }) {
                        HStack {
                            Image(systemName: viewModel.audioFormat == format ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(viewModel.audioFormat == format ? .accentColor : .secondary)
                            Text(format.displayName)
                                .font(.subheadline)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(viewModel.audioFormat == format ? Color.accentColor.opacity(0.1) : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(viewModel.audioFormat == format ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
    
    private var splitSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Split into Parts")
                .font(.headline)
            
            Text("Split the audiobook into multiple files for easier distribution")
                .font(.caption)
                .foregroundColor(.secondary)
            
            HStack(spacing: 16) {
                Text("Number of parts:")
                    .font(.subheadline)
                
                Stepper("\(viewModel.numberOfParts)", value: $viewModel.numberOfParts, in: 1...20)
                    .frame(width: 120)
                
                Spacer()
            }
            
            if viewModel.numberOfParts > 1 {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Each part will be approximately:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 16) {
                        Label(viewModel.estimatedPartDuration, systemImage: "clock")
                        Label(viewModel.estimatedPartSize, systemImage: "doc")
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(Color.secondary.opacity(0.05))
                .cornerRadius(8)
            }
        }
    }
    
    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Export Summary")
                .font(.headline)
            
            VStack(alignment: .leading, spacing: 8) {
                SummaryRow(label: "Format", value: viewModel.exportFormat.displayName)
                
                if viewModel.exportFormat == .audio {
                    SummaryRow(label: "Audio Format", value: viewModel.audioFormat.displayName)
                }
                
                SummaryRow(label: "Number of Files", value: "\(viewModel.numberOfParts)")
                SummaryRow(label: "Total Duration", value: book.estimatedReadingTimeFormatted)
            }
            .padding()
            .background(Color.secondary.opacity(0.05))
            .cornerRadius(8)
        }
    }
    
    // MARK: - Exporting
    
    private var exportingView: some View {
        VStack(spacing: 32) {
            Spacer()
            
            VStack(spacing: 12) {
                ProgressView(value: viewModel.progress) {
                    Text("Total Progress")
                        .font(.headline)
                }
                .progressViewStyle(.linear)
                
                Text("\(Int(viewModel.progress * 100))%")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: 400)
            
            if let subTitle = viewModel.subProgressTitle {
                VStack(spacing: 12) {
                    ProgressView(value: viewModel.subProgress) {
                        Text(subTitle)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .progressViewStyle(.linear)
                    .tint(.secondary)
                    
                    Text("\(Int(viewModel.subProgress * 100))%")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: 350)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            
            Spacer()
        }
        .padding()
        .animation(.default, value: viewModel.subProgressTitle)
    }
    
    // MARK: - Success
    
    private var successView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundColor(.green)
            
            Text("Export Complete!")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Successfully exported \(viewModel.exportedURLs.count) file(s)")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
//            VStack(alignment: .leading, spacing: 8) {
//                ForEach(viewModel.exportedURLs, id: \.self) { url in
//                    Text(url.lastPathComponent)
//                        .font(.caption)
//                        .foregroundColor(.secondary)
//                }
//            }
            
            Spacer()
            
            HStack(spacing: 12) {
                Button("Export Another") {
                    viewModel.reset()
                }
                
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
    }
    
    // MARK: - Helpers
    
    private func sanitizeFilename(_ filename: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: ":/\\?%*|\"<>")
        return filename
            .components(separatedBy: invalidCharacters)
            .joined(separator: "_")
            .trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Supporting Views

private struct RadioButton: View {
    let title: String
    let description: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.title3)
                    .foregroundColor(isSelected ? .accentColor : .secondary)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.05) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.2), lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct SummaryRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
        }
    }
}

// Helper for file exporter
private struct ExportItem: Transferable {
    let name: String
    
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .folder) { item in
            Data()
        }
    }
}

// MARK: - Preview

#Preview("Export View") {
    let book = Book(
        id: BookId(),
        title: "Sample Audiobook",
        author: "Sample Author",
        importedAt: Date(),
        sourceFilePath: "/tmp/test.epub",
        pages: [],
        generationProfile: nil,
        startingPageNumber: 1
    )

    ExportView(book: book)
}
