//
//  GenerationProgressView.swift
//  Run&Read Studio
//
//  Created by Claude on 2/19/26.
//

import SwiftUI

/// Apple-style blocking modal for audiobook generation progress
struct GenerationProgressView: View {
    @StateObject private var viewModel = GenerationProgressViewModel()
    @Environment(\.dismiss) private var dismiss

    let book: Book
    let providerId: String
    let voiceId: String
    let settings: [String: String]

    var body: some View {
        ZStack {
            // Dim background
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            // Main progress card
            VStack(spacing: 0) {
                // Header
                headerSection

                Divider()

                // Content
                contentSection

                Divider()

                // Footer with actions
                footerSection
            }
            .frame(width: 700, height: 500)
            .background(Color(nsColor: .windowBackgroundColor))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
        }
        .task {
            await viewModel.startJob(
                for: book,
                providerId: providerId,
                voiceId: voiceId,
                settings: settings
            )
        }
    }

    // MARK: - Header

    @ViewBuilder
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Generating Audiobook")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.primary)

            Text(book.title)
                .font(.system(size: 14))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    // MARK: - Content

    @ViewBuilder
    private var contentSection: some View {
        VStack(spacing: 20) {
            // Main progress section
            progressSection

            // Segment list
            if let job = viewModel.job {
                segmentListSection(job: job)
            }
        }
        .padding(20)
    }

    @ViewBuilder
    private var progressSection: some View {
        VStack(spacing: 16) {
            // Progress bar
            VStack(spacing: 8) {
                HStack {
                    Text(viewModel.statusText)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)

                    Spacer()

                    Text("\(viewModel.completedCount) / \(viewModel.totalCount)")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.secondary)
                }

                ProgressView(value: viewModel.progressPercentage)
                    .progressViewStyle(.linear)
                    .tint(.accentColor)
                    .scaleEffect(y: 1.5)
            }

            // Stats row
            HStack(spacing: 40) {
                statsItem(
                    icon: "clock",
                    label: "Remaining",
                    value: viewModel.remainingTimeText
                )

                if viewModel.throughput > 0 {
                    statsItem(
                        icon: "speedometer",
                        label: "Speed",
                        value: viewModel.throughputText
                    )
                }

                if viewModel.failedCount > 0 {
                    statsItem(
                        icon: "exclamationmark.triangle",
                        label: "Failed",
                        value: "\(viewModel.failedCount)",
                        color: .red
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func statsItem(icon: String, label: String, value: String, color: Color = .secondary) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(color)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption2)
                    .foregroundColor(.secondary)

                Text(value)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
            }
        }
    }

    @ViewBuilder
    private func segmentListSection(job: SynthesisJob) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Segments")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.secondary)
                .padding(.leading, 4)

            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(job.segments) { segment in
                        SegmentStatusRow(
                            segment: segment,
                            onRetry: {
                                Task {
                                    await viewModel.retrySegment(segment.id)
                                }
                            },
                            onSkip: {
                                Task {
                                    await viewModel.skipSegment(segment.id)
                                }
                            }
                        )
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxHeight: 200)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(8)
        }
    }

    // MARK: - Footer

    @ViewBuilder
    private var footerSection: some View {
        HStack(spacing: 12) {
            // Error message
            if let error = viewModel.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)

                    Text(error)
                        .font(.system(size: 13))
                        .foregroundColor(.red)
                }
                .padding(.leading, 4)

                Spacer()
            } else {
                Spacer()
            }

            // Action buttons
            actionButtons
        }
        .padding(20)
    }

    @ViewBuilder
    private var actionButtons: some View {
        HStack(spacing: 12) {
            // Check job.status first as it's the source of truth
            if let job = viewModel.job {
                switch job.status {
                case .running:
                    // Pause button
                    ActionButton(
                        title: "Pause",
                        style: .secondary,
                        action: {
                            Task {
                                await viewModel.pauseJob()
                            }
                        }
                    )
                    .frame(width: 100)

                    // Cancel button
                    ActionButton(
                        title: "Cancel",
                        style: .destructive,
                        action: {
                            Task {
                                await viewModel.cancelJob()
                                dismiss()
                            }
                        }
                    )
                    .frame(width: 100)

                case .paused:
                    // Close button (save and dismiss)
                    ActionButton(
                        title: "Close",
                        style: .secondary,
                        action: {
                            dismiss()
                        }
                    )
                    .frame(width: 100)

                    // Resume button
                    ActionButton(
                        title: "Resume",
                        style: .primary,
                        action: {
                            Task {
                                await viewModel.resumeJob()
                            }
                        }
                    )
                    .frame(width: 100)

                    // Cancel button
                    ActionButton(
                        title: "Cancel",
                        style: .destructive,
                        action: {
                            Task {
                                await viewModel.cancelJob()
                                dismiss()
                            }
                        }
                    )
                    .frame(width: 100)

                case .completed:
                    // Done button
                    ActionButton(
                        title: "Done",
                        style: .primary,
                        action: {
                            dismiss()
                        }
                    )
                    .frame(width: 100)

                case .failed:
                    // Retry button
                    ActionButton(
                        title: "Retry",
                        style: .primary,
                        action: {
                            Task {
                                await viewModel.resumeJob()
                            }
                        }
                    )
                    .frame(width: 100)

                    // Close button
                    ActionButton(
                        title: "Close",
                        style: .secondary,
                        action: {
                            dismiss()
                        }
                    )
                    .frame(width: 100)

                case .draft, .ready, .canceled:
                    // Close button for other states
                    ActionButton(
                        title: "Close",
                        style: .secondary,
                        action: {
                            dismiss()
                        }
                    )
                    .frame(width: 100)
                }
            } else {
                // No job - show close button
                ActionButton(
                    title: "Close",
                    style: .secondary,
                    action: {
                        dismiss()
                    }
                )
                .frame(width: 100)
            }
        }
    }
}

// MARK: - Previews

#Preview("In Progress") {
    GenerationProgressView(
        book: Book(
            id: BookId(),
            title: "Sample Book Title",
            author: "Sample Author",
            importedAt: Date(),
            sourceFilePath: "/path/to/book.txt",
            chapters: [
                Chapter(
                    id: ChapterId(),
                    bookId: BookId(),
                    title: "Chapter 1",
                    order: 0,
                    rawText: String(repeating: "Sample text. ", count: 1000)
                )
            ]
        ),
        providerId: "apple-tts",
        voiceId: "com.apple.voice.compact.en-US.Samantha",
        settings: ["rate": "1.0", "pitch": "0.0", "volume": "0.8"]
    )
}

#Preview("Dark Mode") {
    GenerationProgressView(
        book: Book(
            id: BookId(),
            title: "Sample Book Title",
            author: "Sample Author",
            importedAt: Date(),
            sourceFilePath: "/path/to/book.txt",
            chapters: [
                Chapter(
                    id: ChapterId(),
                    bookId: BookId(),
                    title: "Chapter 1",
                    order: 0,
                    rawText: String(repeating: "Sample text. ", count: 1000)
                )
            ]
        ),
        providerId: "apple-tts",
        voiceId: "com.apple.voice.compact.en-US.Samantha",
        settings: ["rate": "1.0", "pitch": "0.0", "volume": "0.8"]
    )
    .preferredColorScheme(.dark)
}
