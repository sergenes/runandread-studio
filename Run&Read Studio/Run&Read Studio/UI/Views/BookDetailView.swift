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
    @State private var showingDeleteConfirmation = false
    @State private var resumableJob: SynthesisJob?
    /// Set only when the user chose to continue the existing job
    @State private var jobToResume: SynthesisJob?
    @State private var expandedPageId: PageId?
    @State private var audioStatus: BookAudioStatus?
    @State private var storageUsage: UInt64?
    @State private var showingRegenerateConfirmation = false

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
            .onChange(of: showingGenerationProgress) { _, newValue in
                // When generation sheet is dismissed, refresh audio status
                if !newValue {
                    jobToResume = nil
                    Task {
                        // Refresh audio status and check for resumable jobs
                        await checkForResumableJob()
                        loadAudioStatus()
                        loadStorageUsage()

                        // Post notification to refresh library
                        NotificationCenter.default.post(name: .bookAudioUpdated, object: nil, userInfo: ["bookId": book.id.value.uuidString])
                    }
                }
            }
            .sheet(isPresented: $showingJobSummary) {
                jobSummarySheet
            }
            .sheet(isPresented: $showingExport) {
                ExportView(book: book)
            }
            .alert("Delete Audio Files?", isPresented: $showingDeleteConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    deleteAudioFiles()
                }
            } message: {
                if let usage = storageUsage, usage > 0 {
                    Text("This will free up \(Book.formatStorageSize(usage)) of storage. Book text and settings will be preserved.")
                } else {
                    Text("This will delete all generated audio files. Book text and settings will be preserved.")
                }
            }
            .alert("Regenerate Audiobook?", isPresented: $showingRegenerateConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Delete & Regenerate", role: .destructive) {
                    regenerateAudiobook()
                }
            } message: {
                if let usage = storageUsage, usage > 0 {
                    Text("This will delete the existing audiobook (\(Book.formatStorageSize(usage))) and generate it again from scratch. This action cannot be undone.")
                } else {
                    Text("This will delete the existing audiobook and generate it again from scratch. This action cannot be undone.")
                }
            }
            .task(id: book.id) {
                await checkForResumableJob()
                loadAudioStatus()
                loadStorageUsage()
            }
            .onChange(of: book.id) { _, _ in
                // Refresh when book changes (user selects different book)
                Task {
                    await checkForResumableJob()
                    loadAudioStatus()
                    loadStorageUsage()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .bookTextUpdated)) { notification in
                // Reload book when text is updated
                if let bookIdString = notification.userInfo?["bookId"] as? String,
                   bookIdString == book.id.value.uuidString {
                    Task {
                        await reloadBook()
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .bookAudioUpdated)) { notification in
                // Reload audio status when audio is updated
                if let bookIdString = notification.userInfo?["bookId"] as? String,
                   bookIdString == book.id.value.uuidString {
                    loadAudioStatus()
                    loadStorageUsage()
                    Task {
                        await checkForResumableJob()
                    }
                }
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
                settings: profile.settings,
                resumingJob: jobToResume
            )
        }
    }

    @ViewBuilder
    private var jobSummarySheet: some View {
        if let job = resumableJob {
            JobSummaryView(book: book, job: job) {
                showingJobSummary = false
                jobToResume = job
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

            // Delete Audio button (only if audio exists)
            if let status = audioStatus, status.status != .noAudio {
                Button("Delete Audio") {
                    showingDeleteConfirmation = true
                }
                .buttonStyle(.borderless)
                .foregroundColor(.red)
                .accessibilityLabel("Delete audio files")
                .accessibilityHint("Removes all generated audio to free up storage")
            }

            // Export button (only for completed audiobooks)
            if let status = audioStatus, status.status == .completed {
                Button("Export") {
                    showingExport = true
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Export audiobook")
                .accessibilityHint("Export to MP3 or RANDR format")
            }

            Button("Configure Provider") {
                showingProviderSettings = true
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Configure TTS provider")
            .accessibilityHint("Set up API keys and voice settings")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Color.appSurface.opacity(0.5))
    }

    private func loadAudioStatus() {
        // Invalidate cache to force fresh status check
        BookAudioStatusService.shared.invalidateCache(for: book.id)
        audioStatus = BookAudioStatusService.shared.getStatus(for: book.id)
    }
    
    private func loadStorageUsage() {
        Task.detached(priority: .utility) {
            let usage = await book.calculateAudioStorageUsage()
            await MainActor.run {
                storageUsage = usage
            }
        }
    }
    
    private func deleteAudioFiles() {
        Task {
            do {
                // Delete all audio files
                try FileSystemManager.shared.deleteAudioFiles(for: book.id)
                
                // Delete all synthesis jobs
                let repository = SynthesisJobRepository.shared
                let jobs = try repository.loadAllJobs(for: book.id)
                for job in jobs {
                    try repository.deleteJob(for: book.id, jobId: job.id)
                }
                
                // Clear resumable job
                resumableJob = nil
                
                // Refresh UI
                loadAudioStatus()
                loadStorageUsage()
                
                // Post notification
                NotificationCenter.default.post(name: .bookAudioUpdated, object: nil, userInfo: ["bookId": book.id.value.uuidString])
                
            } catch {
                // TODO: Show error alert
                print("Failed to delete audio files: \(error)")
            }
        }
    }
    
    private func regenerateAudiobook() {
        Task {
            // First delete existing audio
            do {
                try FileSystemManager.shared.deleteAudioFiles(for: book.id)
                
                let repository = SynthesisJobRepository.shared
                let jobs = try repository.loadAllJobs(for: book.id)
                for job in jobs {
                    try repository.deleteJob(for: book.id, jobId: job.id)
                }
                
                resumableJob = nil
                loadAudioStatus()
                loadStorageUsage()
                
            } catch {
                print("Failed to delete audio files: \(error)")
            }
            
            // Then start generation
            await MainActor.run {
                showingGenerationProgress = true
            }
        }
    }

    // MARK: - Smart Generate Button
    
    private var generateButton: some View {
        Group {
            // Check for resumable job first (highest priority)
            if let job = resumableJob, job.status == .paused {
                ActionButton(title: "Continue Generation", style: .primary) {
                    jobToResume = job
                    showingGenerationProgress = true
                }
                .accessibilityLabel("Continue generation")
                .accessibilityHint("Resume audiobook generation from where it was paused")
            }
            // Check if audio is completed
            else if let status = audioStatus, status.status == .completed {
                ActionButton(title: "Generate Again", style: .destructive) {
                    showingRegenerateConfirmation = true
                }
                .accessibilityLabel("Generate again")
                .accessibilityHint("Delete existing audio and regenerate from scratch")
            }
            // Check if audio is partially generated
            else if let status = audioStatus, status.status == .inProgress {
                ActionButton(title: "Generate Again", style: .destructive) {
                    showingRegenerateConfirmation = true
                }
                .accessibilityLabel("Generate again")
                .accessibilityHint("Delete partial audio and regenerate from scratch")
            }
            // Default: no audio generated yet
            else {
                ActionButton(title: "Generate Audiobook", style: .primary) {
                    showingGenerationProgress = true
                }
                .accessibilityLabel("Generate audiobook")
                .accessibilityHint("Start converting text to speech")
            }
        }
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
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Provider: \(profile.providerId)")
                        .font(.subheadline)
                        .foregroundColor(.appPrimary)

                    Text("Voice: \(profile.voiceId) • Speed: \(String(format: "%.2fx", profile.voiceRate))")
                        .font(.caption)
                        .foregroundColor(.appPrimary.opacity(0.7))
                }

                Spacer()

                Button("Voice Provider") {
                    showingSampleGeneration = true
                }
                .buttonStyle(.bordered)
            }
            .padding()
            .background(Color.appSurface.opacity(0.5))
            .cornerRadius(8)

            // Estimates
            if let estimates = calculateEstimates(for: profile) {
                estimatesView(estimates: estimates)
            }

            // Smart Generate button
            HStack {
                Spacer()
                generateButton
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var unconfiguredView: some View {
        VStack(spacing: 12) {
            Text("Generate a sample to select voice for this book")
                .font(.subheadline)
                .foregroundColor(.appPrimary.opacity(0.7))

            Button("Voice Provider") {
                showingSampleGeneration = true
            }
            .buttonStyle(.borderedProminent)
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

    private func reloadBook() async {
        do {
            let repository = BookRepository()
            let updatedBook = try repository.load(bookId: book.id)
            await MainActor.run {
                book = updatedBook
            }
        } catch {
            print("Failed to reload book: \(error)")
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

    @State private var playbackViewModel = PagePlaybackViewModel()
    @State private var pageAudioStatus: PageAudioStatus?
    @State private var isEditing = false
    @State private var editedText: String = ""
    @State private var isSaving = false
    @State private var saveError: String?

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

                // Edit/Save toolbar
                HStack {
                    Spacer()

                    if isEditing {
                        Button("Cancel") {
                            isEditing = false
                            editedText = page.text
                            saveError = nil
                        }
                        .buttonStyle(.borderless)
                        .disabled(isSaving)

                        Button("Save") {
                            saveEditedText()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isSaving || editedText == page.text)

                        if isSaving {
                            ProgressView()
                                .scaleEffect(0.7)
                                .frame(width: 20, height: 20)
                        }
                    } else {
                        Button("Edit") {
                            isEditing = true
                            editedText = page.text
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                // Error message
                if let error = saveError {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 4)
                }

                // Text content (read-only or editable)
                if isEditing {
                    TextEditor(text: $editedText)
                        .font(.system(.body, design: .serif))
                        .foregroundColor(.appPrimary.opacity(0.8))
                        .frame(height: 200)
                        .padding(8)
                        .background(Color.appSurface.opacity(0.5))
                        .cornerRadius(4)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.accentColor, lineWidth: 2)
                        )
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                } else {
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
        }
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.appPrimary.opacity(0.1), lineWidth: 1)
        )
        .onAppear {
            loadPageAudioStatus()
            playbackViewModel.loadSegments(for: page.bookId, pageNumber: page.pageNumber)
            editedText = page.text
        }
        .onChange(of: isExpanded) { _, newValue in
            if !newValue {
                playbackViewModel.stop()
                isEditing = false
                saveError = nil
            }
        }
    }

    private func loadPageAudioStatus() {
        pageAudioStatus = PageAudioStatusService.shared.getStatus(for: page.bookId, pageNumber: page.pageNumber)
    }

    private func saveEditedText() {
        guard editedText != page.text else { return }

        isSaving = true
        saveError = nil

        Task {
            do {
                // Load the full book
                let repository = BookRepository()
                var book = try repository.load(bookId: page.bookId)

                // Find and update the page
                if let index = book.pages.firstIndex(where: { $0.id == page.id }) {
                    book.pages[index].text = editedText

                    // Save the updated book
                    try repository.save(book)

                    // Update UI
                    await MainActor.run {
                        isSaving = false
                        isEditing = false

                        // Post notification to refresh the view
                        NotificationCenter.default.post(name: .bookTextUpdated, object: nil, userInfo: ["bookId": book.id.value.uuidString, "pageId": page.id.value.uuidString])
                    }
                } else {
                    throw NSError(domain: "PageCard", code: 1, userInfo: [NSLocalizedDescriptionKey: "Page not found in book"])
                }
            } catch {
                await MainActor.run {
                    isSaving = false
                    saveError = "Failed to save: \(error.localizedDescription)"
                }
            }
        }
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
