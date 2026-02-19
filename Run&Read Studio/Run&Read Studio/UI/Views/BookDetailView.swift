//
//  BookDetailView.swift
//  Run&Read Studio
//
//  Detailed view of a selected book
//

import SwiftUI

struct BookDetailView: View {
    @Binding var book: Book
    @State private var showingSampleGeneration = false
    @State private var showingProviderSettings = false
    @State private var showingGenerationProgress = false
    @State private var showingJobSummary = false
    @State private var resumableJob: SynthesisJob?
    @State private var expandedChapterId: ChapterId?

    var body: some View {
        mainContent
            .sheet(isPresented: $showingSampleGeneration) {
                sampleGenerationSheet
            }
            .sheet(isPresented: $showingProviderSettings) {
                ProviderSettingsView()
            }
            .sheet(isPresented: $showingGenerationProgress) {
                generationProgressSheet
            }
            .sheet(isPresented: $showingJobSummary) {
                jobSummarySheet
            }
            .task {
                await checkForResumableJob()
            }
    }

    private var mainContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            ttsToolbar
            Divider()
            scrollContent
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.appSurface)
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerView
                Divider()
                voiceConfigSection
                Divider()
                chaptersSection
            }
            .padding(24)
        }
    }

    private var chaptersSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Chapters")
                .font(.headline)

            chaptersList
        }
    }

    private var chaptersList: some View {
        LazyVStack(spacing: 8) {
            ForEach(book.chapters) { chapter in
                makeChapterCard(for: chapter)
            }
        }
    }

    private func makeChapterCard(for chapter: Chapter) -> some View {
        ChapterCard(
            chapter: chapter,
            isExpanded: expandedChapterId == chapter.id,
            onTap: {
                withAnimation {
                    if expandedChapterId == chapter.id {
                        expandedChapterId = nil
                    } else {
                        expandedChapterId = chapter.id
                    }
                }
            }
        )
    }

    private var sampleGenerationSheet: some View {
        SampleGenerationView(book: book) { profile in
            book.generationProfile = profile
        }
    }

    @ViewBuilder
    private var generationProgressSheet: some View {
        if let profile = book.generationProfile {
            GenerationProgressView(
                book: book,
                providerId: profile.providerId,
                voiceId: profile.voiceId,
                settings: profile.settings
            )
        }
    }

    @ViewBuilder
    private var jobSummarySheet: some View {
        if let job = resumableJob {
            JobSummaryView(book: book, job: job) {
                showingJobSummary = false
                showingGenerationProgress = true
            }
        }
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(book.title)
                .font(.largeTitle)
                .fontWeight(.bold)

            if let author = book.author {
                Text(author)
                    .font(.title3)
                    .foregroundColor(.appPrimary.opacity(0.7))
            }

            HStack(spacing: 20) {
                InfoLabel(
                    icon: "doc.text",
                    text: "\(book.chapters.count) chapters"
                )

                InfoLabel(
                    icon: "textformat.size",
                    text: formattedCharacterCount
                )

                InfoLabel(
                    icon: "clock",
                    text: formattedReadingTime
                )
            }
            .font(.subheadline)
            .foregroundColor(.appPrimary.opacity(0.6))
        }
    }

    private var formattedCharacterCount: String {
        let count = book.totalCharacterCount
        if count < 1000 {
            return "\(count) characters"
        } else if count < 1_000_000 {
            return String(format: "%.1fK characters", Double(count) / 1000)
        } else {
            return String(format: "%.1fM characters", Double(count) / 1_000_000)
        }
    }

    private var formattedReadingTime: String {
        let seconds = book.estimatedReadingTimeSeconds
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m estimated"
        } else {
            return "\(minutes)m estimated"
        }
    }

    // MARK: - TTS Toolbar

    private var ttsToolbar: some View {
        HStack(spacing: 12) {
            Image(systemName: "speaker.wave.2")
                .foregroundColor(.accentColor)

            if let profile = book.generationProfile {
                Text("\(profile.providerId) • \(profile.voiceId)")
                    .font(.subheadline)
                    .foregroundColor(.appPrimary)

                Spacer()

                Button("Change") {
                    showingSampleGeneration = true
                }
                .buttonStyle(.borderless)
            } else {
                Text("Setup voice")
                    .font(.subheadline)
                    .foregroundColor(.appPrimary.opacity(0.6))

                Spacer()

                Button("Configure") {
                    showingSampleGeneration = true
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Color.appSurface.opacity(0.5))
    }

    // MARK: - Book's Voice Config Section

    private var voiceConfigSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Book's Voice Config")
                .font(.headline)

            if let profile = book.generationProfile {
                configuredProfileView(profile: profile)
            } else {
                unconfiguredView
            }
        }
    }

    private func configuredProfileView(profile: GenerationProfile) -> some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Provider: \(profile.providerId)")
                        .font(.subheadline)
                        .foregroundColor(.appPrimary)

                    Text("Voice: \(profile.voiceId) • Speed: \(String(format: "%.2fx", profile.voiceRate))")
                        .font(.caption)
                        .foregroundColor(.appPrimary.opacity(0.7))
                }

                Spacer()

                ActionButton(title: "Change", style: .secondary) {
                    showingSampleGeneration = true
                }
                .frame(width: 100)
            }
            .padding()
            .background(Color.appSurface.opacity(0.5))
            .cornerRadius(8)

            // Estimates
            if let estimates = calculateEstimates(for: profile) {
                estimatesView(estimates: estimates)
            }

            // Generate button
            ActionButton(title: "Generate Audiobook", style: .primary) {
                showingGenerationProgress = true
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var unconfiguredView: some View {
        VStack(spacing: 12) {
            Text("Configure TTS settings to generate audio")
                .font(.subheadline)
                .foregroundColor(.appPrimary.opacity(0.7))

            HStack(spacing: 12) {
                ActionButton(title: "Configure Provider", style: .secondary) {
                    showingProviderSettings = true
                }

                ActionButton(title: "Generate Sample", style: .primary) {
                    showingSampleGeneration = true
                }
            }
        }
        .padding()
        .background(Color.appSurface.opacity(0.5))
        .cornerRadius(8)
    }

    private func estimatesView(estimates: BookEstimates) -> some View {
        HStack(spacing: 16) {
            EstimateCard(
                icon: "clock",
                label: "Duration",
                value: estimates.formattedDuration
            )

            EstimateCard(
                icon: "dollarsign.circle",
                label: "Cost",
                value: estimates.formattedCost
            )

            if let wallTime = estimates.formattedWallTime {
                EstimateCard(
                    icon: "hourglass",
                    label: "Time",
                    value: wallTime
                )
            }
        }
    }

    private func calculateEstimates(for profile: GenerationProfile) -> BookEstimates? {
        let estimationService = DefaultEstimationService()

        let duration = estimationService.estimateDuration(
            characterCount: book.totalCharacterCount,
            voiceRate: profile.voiceRate
        )

        // Get cost - only for cloud providers
        let cost: Decimal
        if ProviderManager.shared.isLocalProvider(profile.providerId) {
            cost = 0 // Free for local providers
        } else if let provider = ProviderManager.shared.getCloudProvider(for: profile.providerId) {
            cost = estimationService.estimateCost(
                characterCount: book.totalCharacterCount,
                pricingModel: provider.pricingModel
            )
        } else {
            return nil
        }

        return BookEstimates(
            duration: duration,
            cost: cost,
            wallTime: nil
        )
    }

    // MARK: - Job Management

    private func checkForResumableJob() async {
        let repository = SynthesisJobRepository.shared

        do {
            let resumableJobs = try repository.getResumableJobs(for: book.id)
            if let job = resumableJobs.first {
                resumableJob = job
                showingJobSummary = true
            }
        } catch {
            // Silently fail - no resumable job found
        }
    }
}

struct BookEstimates {
    let duration: Double
    let cost: Decimal
    let wallTime: ClosedRange<TimeInterval>?

    var formattedDuration: String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    var formattedCost: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: cost as NSDecimalNumber) ?? "$0.00"
    }

    var formattedWallTime: String? {
        guard let range = wallTime else { return nil }
        let minHours = Int(range.lowerBound) / 3600
        let maxHours = Int(range.upperBound) / 3600

        if minHours > 0 {
            return "\(minHours)-\(maxHours)h"
        } else {
            let minMins = Int(range.lowerBound) / 60
            let maxMins = Int(range.upperBound) / 60
            return "\(minMins)-\(maxMins)m"
        }
    }
}

private struct EstimateCard: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundColor(.accentColor)
                .font(.title3)

            Text(value)
                .font(.headline)
                .foregroundColor(.appPrimary)

            Text(label)
                .font(.caption)
                .foregroundColor(.appPrimary.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.appSurface.opacity(0.5))
        .cornerRadius(8)
    }
}

private struct InfoLabel: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(text)
        }
    }
}

private struct ChapterCard: View {
    let chapter: Chapter
    let isExpanded: Bool
    let onTap: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Header (always visible)
            Button(action: onTap) {
                HStack(spacing: 12) {
                    // Order indicator
                    Text("\(chapter.order + 1)")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.appPrimary.opacity(0.5))
                        .frame(width: 30)

                    // Chapter info
                    VStack(alignment: .leading, spacing: 4) {
                        Text(chapter.title)
                            .font(.body)
                            .foregroundColor(.appPrimary)

                        Text("\(chapter.characterCount) characters")
                            .font(.caption)
                            .foregroundColor(.appPrimary.opacity(0.6))
                    }

                    Spacer()

                    // Expand/collapse indicator
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.appPrimary.opacity(0.5))
                        .font(.caption)
                }
                .padding(12)
                .background(Color.appSurface)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Expanded content (chapter text)
            if isExpanded {
                Divider()
                    .padding(.horizontal, 12)

                ScrollView {
                    Text(chapter.rawText)
                        .font(.system(.body, design: .serif))
                        .foregroundColor(.appPrimary.opacity(0.8))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                .frame(height: 200) // ~10 lines
                .background(Color.appSurface.opacity(0.5))
            }
        }
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.appPrimary.opacity(0.1), lineWidth: 1)
        )
    }
}

// MARK: - Previews

#Preview("Book Detail") {
    BookDetailView(book: .constant(MockData.sampleBook1))
        .frame(width: 600, height: 700)
}

#Preview("Book with Multiple Chapters") {
    BookDetailView(book: .constant(MockData.sampleBook1))
        .frame(width: 600, height: 700)
}

#Preview("Dark Mode") {
    BookDetailView(book: .constant(MockData.sampleBook2))
        .frame(width: 600, height: 700)
        .preferredColorScheme(.dark)
}
