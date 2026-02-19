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

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Header
            headerView

            Divider()

            // TTS Configuration Section
            ttsConfigurationSection

            Divider()

            // Chapter list
            Text("Chapters")
                .font(.headline)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(book.chapters) { chapter in
                        ChapterCard(chapter: chapter)
                    }
                }
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.appSurface)
        .sheet(isPresented: $showingSampleGeneration) {
            SampleGenerationView(book: book) { profile in
                book.generationProfile = profile
            }
        }
        .sheet(isPresented: $showingProviderSettings) {
            ProviderSettingsView()
        }
        .fullScreenCover(isPresented: $showingGenerationProgress) {
            if let profile = book.generationProfile {
                GenerationProgressView(
                    book: book,
                    providerId: profile.providerId,
                    voiceId: profile.voiceId,
                    settings: profile.settings
                )
            }
        }
        .sheet(isPresented: $showingJobSummary) {
            if let job = resumableJob {
                JobSummaryView(book: book, job: job) {
                    showingJobSummary = false
                    showingGenerationProgress = true
                }
            }
        }
        .task {
            await checkForResumableJob()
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

    // MARK: - TTS Configuration Section

    private var ttsConfigurationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Text-to-Speech Configuration")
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

    var body: some View {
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

            // Status indicator (placeholder for M3)
            Image(systemName: "circle")
                .foregroundColor(.gray)
                .font(.caption)
        }
        .padding(12)
        .background(Color.appSurface)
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
