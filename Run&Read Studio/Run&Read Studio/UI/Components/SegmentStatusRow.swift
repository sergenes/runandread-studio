//
//  SegmentStatusRow.swift
//  Run&Read Studio
//
//  Created by Claude on 2/19/26.
//

import SwiftUI

struct SegmentStatusRow: View {
    let segment: SynthesisSegment
    let onRetry: () -> Void
    let onSkip: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Status indicator
            statusIndicator

            // Segment info
            VStack(alignment: .leading, spacing: 4) {
                Text("Segment \(segment.order + 1)")
                    .font(.system(.body, design: .default))
                    .foregroundColor(.primary)

                Text(segment.text.prefix(60) + (segment.text.count > 60 ? "..." : ""))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                if let error = segment.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                        .lineLimit(2)
                }
            }

            Spacer()

            // Action buttons for failed segments
            if segment.status == .failed {
                HStack(spacing: 8) {
                    Button(action: onRetry) {
                        Label("Retry", systemImage: "arrow.clockwise")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.accentColor)

                    Button(action: onSkip) {
                        Label("Skip", systemImage: "forward.fill")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.secondary)
                }
            }

            // Attempt count
            if segment.attemptCount > 0 {
                Text("\(segment.attemptCount) attempts")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(rowBackground)
        .cornerRadius(6)
    }

    @ViewBuilder
    private var statusIndicator: some View {
        ZStack {
            Circle()
                .fill(statusColor)
                .frame(width: 24, height: 24)

            statusIcon
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white)
        }
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch segment.status {
        case .pending:
            Image(systemName: "circle")
        case .synthesizing:
            ProgressView()
                .controlSize(.mini)
                .tint(.white)
        case .done:
            Image(systemName: "checkmark")
        case .failed:
            Image(systemName: "xmark")
        case .skipped:
            Image(systemName: "forward.fill")
        }
    }

    private var statusColor: Color {
        switch segment.status {
        case .pending:
            return Color.gray.opacity(0.6)
        case .synthesizing:
            return Color.blue
        case .done:
            return Color.green
        case .failed:
            return Color.red
        case .skipped:
            return Color.orange
        }
    }

    private var rowBackground: Color {
        if segment.status == .synthesizing {
            return Color.blue.opacity(0.05)
        } else if segment.status == .failed {
            return Color.red.opacity(0.05)
        } else {
            return Color.clear
        }
    }
}

// MARK: - Previews

#Preview("Pending") {
    SegmentStatusRow(
        segment: SynthesisSegment(
            jobId: UUID(),
            chapterId: ChapterId(),
            order: 0,
            text: "This is a sample text segment for testing the UI."
        ),
        onRetry: {},
        onSkip: {}
    )
    .padding()
    .frame(width: 500)
}

#Preview("Synthesizing") {
    SegmentStatusRow(
        segment: {
            var seg = SynthesisSegment(
                jobId: UUID(),
                chapterId: ChapterId(),
                order: 1,
                text: "Another sample text segment that is currently being synthesized."
            )
            seg.status = .synthesizing
            return seg
        }(),
        onRetry: {},
        onSkip: {}
    )
    .padding()
    .frame(width: 500)
}

#Preview("Done") {
    SegmentStatusRow(
        segment: {
            var seg = SynthesisSegment(
                jobId: UUID(),
                chapterId: ChapterId(),
                order: 2,
                text: "This segment has been completed successfully."
            )
            seg.status = .done
            return seg
        }(),
        onRetry: {},
        onSkip: {}
    )
    .padding()
    .frame(width: 500)
}

#Preview("Failed") {
    SegmentStatusRow(
        segment: {
            var seg = SynthesisSegment(
                jobId: UUID(),
                chapterId: ChapterId(),
                order: 3,
                text: "This segment failed during synthesis and needs attention."
            )
            seg.status = .failed
            seg.attemptCount = 2
            seg.errorMessage = "Network timeout"
            return seg
        }(),
        onRetry: { print("Retry tapped") },
        onSkip: { print("Skip tapped") }
    )
    .padding()
    .frame(width: 500)
}

#Preview("Dark Mode") {
    SegmentStatusRow(
        segment: {
            var seg = SynthesisSegment(
                jobId: UUID(),
                chapterId: ChapterId(),
                order: 4,
                text: "Testing dark mode appearance."
            )
            seg.status = .failed
            seg.errorMessage = "Provider error"
            return seg
        }(),
        onRetry: {},
        onSkip: {}
    )
    .padding()
    .frame(width: 500)
    .preferredColorScheme(.dark)
}
