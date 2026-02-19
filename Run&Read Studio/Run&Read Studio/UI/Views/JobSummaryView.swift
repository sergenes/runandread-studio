//
//  JobSummaryView.swift
//  Run&Read Studio
//
//  Created by Claude on 2/19/26.
//

import SwiftUI

/// Summary view for resumable synthesis jobs
struct JobSummaryView: View {
    let book: Book
    let job: SynthesisJob
    let onResume: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerSection

            Divider()

            // Content
            ScrollView {
                VStack(spacing: 20) {
                    // Status card
                    statusCard

                    // Progress breakdown
                    progressBreakdown

                    // Failed segments (if any)
                    if job.failedSegments > 0 {
                        failedSegmentsSection
                    }
                }
                .padding(24)
            }

            Divider()

            // Footer with actions
            footerSection
        }
        .frame(width: 500, height: 600)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Header

    @ViewBuilder
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Resume Generation?")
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
    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: statusIcon)
                    .font(.system(size: 32))
                    .foregroundColor(statusColor)

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(statusTitle)
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text(statusSubtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            ProgressView(value: job.progress)
                .progressViewStyle(.linear)
                .tint(statusColor)
        }
        .padding()
        .background(statusColor.opacity(0.1))
        .cornerRadius(12)
    }

    @ViewBuilder
    private var progressBreakdown: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Progress Breakdown")
                .font(.headline)
                .foregroundColor(.primary)

            HStack(spacing: 20) {
                progressStat(
                    label: "Completed",
                    value: "\(job.completedSegments)",
                    color: .green
                )

                progressStat(
                    label: "Remaining",
                    value: "\(job.segments.count - job.completedSegments - job.failedSegments)",
                    color: .gray
                )

                if job.failedSegments > 0 {
                    progressStat(
                        label: "Failed",
                        value: "\(job.failedSegments)",
                        color: .red
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func progressStat(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(color)

            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }

    @ViewBuilder
    private var failedSegmentsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.red)

                Text("\(job.failedSegments) segments failed")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.red)
            }

            Text("These segments will be retried when you resume. You can also manually retry or skip failed segments during generation.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color.red.opacity(0.05))
        .cornerRadius(8)
    }

    // MARK: - Footer

    @ViewBuilder
    private var footerSection: some View {
        HStack(spacing: 12) {
            ActionButton(
                title: "Start New",
                style: .secondary,
                action: {
                    dismiss()
                }
            )

            ActionButton(
                title: "Resume",
                style: .primary,
                action: {
                    onResume()
                }
            )
        }
        .padding(20)
    }

    // MARK: - Computed Properties

    private var statusIcon: String {
        switch job.status {
        case .paused:
            return "pause.circle.fill"
        case .failed:
            return "xmark.circle.fill"
        default:
            return "clock.fill"
        }
    }

    private var statusColor: Color {
        switch job.status {
        case .paused:
            return .orange
        case .failed:
            return .red
        default:
            return .blue
        }
    }

    private var statusTitle: String {
        switch job.status {
        case .paused:
            return "Paused"
        case .failed:
            return "Failed"
        default:
            return "In Progress"
        }
    }

    private var statusSubtitle: String {
        let percentage = Int(job.progress * 100)
        return "\(percentage)% complete • \(job.completedSegments) of \(job.segments.count) segments"
    }
}

// MARK: - Previews

#Preview("Paused Job") {
    JobSummaryView(
        book: Book(
            id: BookId(),
            title: "Sample Book",
            author: "Author Name",
            importedAt: Date(),
            sourceFilePath: "/path/to/book.txt",
            chapters: []
        ),
        job: {
            var job = SynthesisJob(
                id: UUID(),
                bookId: BookId(),
                createdAt: Date(),
                status: .paused,
                providerId: "apple-tts",
                voiceId: "samantha",
                settings: [:],
                segments: [],
                costEstimate: nil,
                timeEstimate: nil
            )

            // Add some segments
            var segments: [SynthesisSegment] = []
            for i in 0..<20 {
                var segment = SynthesisSegment(
                    jobId: job.id,
                    chapterId: ChapterId(),
                    order: i,
                    text: "Sample segment text"
                )
                if i < 12 {
                    segment.status = .done
                } else if i == 15 {
                    segment.status = .failed
                }
                segments.append(segment)
            }
            job.segments = segments

            return job
        }(),
        onResume: { print("Resume tapped") }
    )
}

#Preview("Failed Job") {
    JobSummaryView(
        book: Book(
            id: BookId(),
            title: "Sample Book with Long Title for Testing",
            author: "Author Name",
            importedAt: Date(),
            sourceFilePath: "/path/to/book.pdf",
            chapters: []
        ),
        job: {
            var job = SynthesisJob(
                id: UUID(),
                bookId: BookId(),
                createdAt: Date(),
                status: .failed,
                providerId: "openai",
                voiceId: "alloy",
                settings: [:],
                segments: [],
                costEstimate: nil,
                timeEstimate: nil
            )

            var segments: [SynthesisSegment] = []
            for i in 0..<30 {
                var segment = SynthesisSegment(
                    jobId: job.id,
                    chapterId: ChapterId(),
                    order: i,
                    text: "Sample segment text"
                )
                if i < 10 {
                    segment.status = .done
                } else if i < 15 {
                    segment.status = .failed
                    segment.errorMessage = "Network timeout"
                }
                segments.append(segment)
            }
            job.segments = segments

            return job
        }(),
        onResume: { print("Resume tapped") }
    )
}

#Preview("Dark Mode") {
    JobSummaryView(
        book: Book(
            id: BookId(),
            title: "Sample Book",
            author: "Author Name",
            importedAt: Date(),
            sourceFilePath: "/path/to/book.epub",
            chapters: []
        ),
        job: {
            var job = SynthesisJob(
                id: UUID(),
                bookId: BookId(),
                createdAt: Date(),
                status: .paused,
                providerId: "apple-tts",
                voiceId: "samantha",
                settings: [:],
                segments: [],
                costEstimate: nil,
                timeEstimate: nil
            )

            var segments: [SynthesisSegment] = []
            for i in 0..<15 {
                var segment = SynthesisSegment(
                    jobId: job.id,
                    chapterId: ChapterId(),
                    order: i,
                    text: "Sample segment text"
                )
                if i < 8 {
                    segment.status = .done
                }
                segments.append(segment)
            }
            job.segments = segments

            return job
        }(),
        onResume: { print("Resume tapped") }
    )
    .preferredColorScheme(.dark)
}
