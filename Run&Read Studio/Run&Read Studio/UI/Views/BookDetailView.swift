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
    @State private var showingExport = false
    @State private var resumableJob: SynthesisJob?
    @State private var expandedPageId: PageId?
    @State private var audioStatus: BookAudioStatus?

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
            .sheet(isPresented: $showingExport) {
                ExportView(book: book)
            }
            .task {
                await checkForResumableJob()
                loadAudioStatus()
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
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Pages")
                    .font(.headline)

                Spacer()

                // Starting page selector
                HStack(spacing: 8) {
                    Text("Start from:")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Picker("", selection: Binding(
                        get: { book.startingPageNumber },
                        set: { newValue in
                            book.startingPageNumber = newValue
                            Task {
                                do {
                                    try BookRepository().save(book)
                                } catch {
                                    print("Failed to save starting page: \(error)")
                                }
                            }
                        }
                    )) {
                        ForEach(1...book.pages.count, id: \.self) { pageNum in
                            Text("Page \(pageNum)").tag(pageNum)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 120)
                }
            }

            pagesList
        }
    }

    private var pagesList: some View {
        LazyVStack(spacing: 8) {
            ForEach(book.pages.filter { $0.pageNumber >= book.startingPageNumber }) { page in
                makePageCard(for: page)
            }
        }
    }

    private func makePageCard(for page: Page) -> some View {
        PageCard(
            page: page,
            isExpanded: expandedPageId == page.id,
            onTap: {
                withAnimation {
                    if expandedPageId == page.id {
                        expandedPageId = nil
                    } else {
                        expandedPageId = page.id
                    }
                }
            }
        )
    }

    private var sampleGenerationSheet: some View {
        SampleGenerationView(book: book) { profile in
            book.generationProfile = profile
            // Persist profile to disk immediately
            Task {
                do {
                    try BookRepository().save(book)
                } catch {
                    print("Failed to save generation profile: \(error)")
                }
            }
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
                    text: "\(book.pages.count) pages"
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
            } else {
                Text("No voice selected")
                    .font(.subheadline)
                    .foregroundColor(.appPrimary.opacity(0.6))
            }

            Spacer()

            // Export button (only for completed audiobooks)
            if let status = audioStatus, status.status == .completed {
                Button("Export") {
                    showingExport = true
                }
                .buttonStyle(.borderless)
            }

            Button("Configure Provider") {
                showingProviderSettings = true
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Color.appSurface.opacity(0.5))
    }

    private func loadAudioStatus() {
        audioStatus = BookAudioStatusService.shared.getStatus(for: book.id)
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
            Text("Generate a sample to select voice for this book")
                .font(.subheadline)
                .foregroundColor(.appPrimary.opacity(0.7))

            ActionButton(title: "Generate Sample", style: .primary) {
                showingSampleGeneration = true
            }
            .frame(width: 180)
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

private struct PageCard: View {
    let page: Page
    let isExpanded: Bool
    let onTap: () -> Void

    @StateObject private var playbackViewModel = PagePlaybackViewModel()
    @State private var pageAudioStatus: PageAudioStatus?

    var body: some View {
        VStack(spacing: 0) {
            // Header (always visible)
            Button(action: onTap) {
                HStack(spacing: 12) {
                    // Page number
                    Text("Page \(page.pageNumber)")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.appPrimary.opacity(0.5))
                        .frame(width: 60)

                    // Page info
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Page \(page.pageNumber)")
                            .font(.body)
                            .foregroundColor(.appPrimary)

                        Text("\(page.characterCount) characters")
                            .font(.caption)
                            .foregroundColor(.appPrimary.opacity(0.6))
                    }

                    Spacer()

                    // Generation status indicator
                    if page.hasGeneratedAudio {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.caption)
                    }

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

            // Expanded content (page text + playback controls)
            if isExpanded {
                Divider()
                    .padding(.horizontal, 12)

                // Playback controls (if audio available)
                if let status = pageAudioStatus, status.hasAudio {
                    PagePlaybackControls(
                        segments: status.segments,
                        playbackViewModel: playbackViewModel
                    )
                    .padding(12)

                    Divider()
                        .padding(.horizontal, 12)
                }

                ScrollView {
                    Text(page.text)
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
        .onAppear {
            loadPageAudioStatus()
            playbackViewModel.loadSegments(for: page.bookId, pageNumber: page.pageNumber)
        }
        .onChange(of: isExpanded) { newValue in
            if !newValue {
                playbackViewModel.stop()
            }
        }
    }

    private func loadPageAudioStatus() {
        pageAudioStatus = PageAudioStatusService.shared.getStatus(for: page.bookId, pageNumber: page.pageNumber)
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
