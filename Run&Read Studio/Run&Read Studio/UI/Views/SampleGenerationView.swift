//
//  SampleGenerationView.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import SwiftUI

struct SampleGenerationView: View {
    @State private var viewModel: SampleGenerationViewModel
    @State private var providerViewModel = ProviderSettingsViewModel()
    @Environment(\.dismiss) private var dismiss

    let onApplySettings: (GenerationProfile) -> Void

    init(book: Book, onApplySettings: @escaping (GenerationProfile) -> Void) {
        _viewModel = State(initialValue: SampleGenerationViewModel(book: book))
        self.onApplySettings = onApplySettings
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Generate Sample & Estimate")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
            }
            .padding()
            .background(Color.surface)

            Divider()

            // Content
            ScrollView {
                VStack(spacing: 24) {
                    // Provider Selection
                    providerSection

                    // Excerpt Selection
                    excerptSection

                    // Generate Button
                    generateSection

                    // Sample Playback
                    if let sample = viewModel.generatedSample {
                        samplePlaybackSection(sample: sample)
                    }

                    // Estimates
                    if viewModel.estimatedDuration != nil {
                        estimatesSection
                    }

                    // Apply Settings
                    if viewModel.generatedSample != nil {
                        applySettingsSection
                    }
                }
                .padding()
            }
        }
        .frame(width: 700, height: 800)
        .background(Color(nsColor: .windowBackgroundColor))
        .task {
            // Sync with provider settings
            if let providerId = providerViewModel.selectedProviderId {
                viewModel.selectedProviderId = providerId
            }
        }
        .onChange(of: providerViewModel.selectedProviderId) { oldValue, newValue in
            viewModel.selectedProviderId = newValue
        }
        .onChange(of: providerViewModel.selectedVoiceId) { oldValue, newValue in
            viewModel.selectedVoiceId = newValue
        }
        .onChange(of: providerViewModel.voiceSpeed) { oldValue, newValue in
            viewModel.voiceSpeed = newValue
        }
    }

    // MARK: - Provider Section

    private var providerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TTS Provider")
                .font(.headline)
                .foregroundColor(.primary)

            Picker("Provider", selection: $providerViewModel.selectedProviderId) {
                ForEach(providerViewModel.allProviders, id: \.providerId) { provider in
                    Text(provider.providerName).tag(provider.providerId as String?)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: providerViewModel.selectedProviderId) { oldValue, newValue in
                if let providerId = newValue {
                    providerViewModel.selectProvider(providerId)
                }
            }

            // Voice Selection
            if !providerViewModel.availableVoices.isEmpty {
                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Voice")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Picker("Voice", selection: $providerViewModel.selectedVoiceId) {
                        ForEach(providerViewModel.availableVoices) { voice in
                            Text(voice.name).tag(voice.id as String?)
                        }
                    }
                    .pickerStyle(.menu)
                }
            } else {
                HStack {
                    Text(providerViewModel.canLoadVoices ? "No voices loaded yet" : "Configure provider settings first")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Spacer()

                    ActionButton(
                        title: providerViewModel.isLoadingVoices ? "Loading..." : "Load Voices",
                        style: .secondary
                    ) {
                        Task {
                            await providerViewModel.loadVoices()
                        }
                    }
                    .disabled(providerViewModel.isLoadingVoices || !providerViewModel.canLoadVoices)
                }
            }

            // Speed Slider
            if !providerViewModel.availableVoices.isEmpty {
                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Speed")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2fx", providerViewModel.voiceSpeed))
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .monospacedDigit()
                    }

                    Slider(value: $providerViewModel.voiceSpeed, in: 0.25...4.0, step: 0.25)
                }
            }
        }
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
    }

    // MARK: - Excerpt Section

    private var excerptSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Sample Excerpt")
                .font(.headline)
                .foregroundColor(.primary)

            VStack(alignment: .leading, spacing: 8) {
                Text("Location")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Picker("Location", selection: $viewModel.selectedExcerptLocation) {
                    Text("Start of Book").tag(ExcerptLocation.bookStart)

                    ForEach(viewModel.book.pages.indices, id: \.self) { index in
                        Text("Page \(index + 1)")
                            .tag(ExcerptLocation.page(index))
                    }
                }
                .pickerStyle(.menu)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Target Duration")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(Int(viewModel.targetDuration))s")
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .monospacedDigit()
                }

                Slider(value: $viewModel.targetDuration, in: 30...120, step: 15)

                Text("Sample will be approximately \(Int(viewModel.targetDuration)) seconds")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
    }

    // MARK: - Generate Section

    private var generateSection: some View {
        VStack(spacing: 12) {
            ActionButton(
                title: viewModel.isGenerating ? "Generating..." : "Generate Sample",
                style: .primary
            ) {
                // Update settings from provider view model
                viewModel.providerSettings = providerViewModel.currentSettings()

                Task {
                    await viewModel.generateSample()
                }
            }
            .frame(width: 200)
            .disabled(viewModel.isGenerating || viewModel.selectedProviderId == nil || viewModel.selectedVoiceId == nil)

            // Progress indicator
            if let progress = viewModel.generationProgress {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text(progress)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
    }

    // MARK: - Sample Playback Section

    private func samplePlaybackSection(sample: GeneratedSample) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Sample Audio")
                .font(.headline)
                .foregroundColor(.primary)

            AudioPlayerView(
                audioData: sample.audioData,
                title: "Sample from \(viewModel.book.title)"
            )
            .background(Color.surface.opacity(0.5))
            .cornerRadius(8)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Sample Text")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Spacer()

                    Text("\(sample.text.count) characters")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                ScrollView {
                    Text(sample.text)
                        .font(.body)
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(Color.surface.opacity(0.5))
                        .cornerRadius(4)
                }
                .frame(height: 120)
            }
        }
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
    }

    // MARK: - Estimates Section

    private var estimatesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Full Book Estimates")
                .font(.headline)
                .foregroundColor(.primary)

            VStack(spacing: 12) {
                if let duration = viewModel.estimatedDuration {
                    estimateRow(
                        icon: "clock",
                        label: "Audio Duration",
                        value: viewModel.formattedDuration(duration)
                    )
                }

                if let cost = viewModel.estimatedCost {
                    estimateRow(
                        icon: "dollarsign.circle",
                        label: "Estimated Cost",
                        value: viewModel.formattedCost(cost)
                    )
                }

                if let wallTime = viewModel.estimatedWallTime {
                    estimateRow(
                        icon: "hourglass",
                        label: "Processing Time",
                        value: viewModel.formattedTimeRange(wallTime)
                    )
                }
            }
        }
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
    }

    private func estimateRow(icon: String, label: String, value: String) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.accentColor)
                .frame(width: 24)

            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()

            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.surface.opacity(0.5))
        .cornerRadius(6)
    }

    // MARK: - Apply Settings Section

    private var applySettingsSection: some View {
        VStack(spacing: 12) {
            Text("These settings will be used for full book generation")
                .font(.caption)
                .foregroundColor(.secondary)

            ActionButton(
                title: "Use These Settings",
                style: .primary
            ) {
                let profile = viewModel.applySettingsToBook()
                onApplySettings(profile)
                dismiss()
            }
        }
        .padding()
        .background(Color.accentColor.opacity(0.1))
        .cornerRadius(8)
    }
}

// MARK: - Previews

#Preview("Sample Generation") {
    SampleGenerationView(
        book: MockData.sampleBook1,
        onApplySettings: { _ in }
    )
}

#Preview("Dark Mode") {
    SampleGenerationView(
        book: MockData.sampleBook1,
        onApplySettings: { _ in }
    )
    .preferredColorScheme(.dark)
}
