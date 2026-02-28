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
                Text("Voice Provider")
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

            // Main Content (scrollable)
            ScrollView {
                VStack(spacing: 20) {
                    // Provider & Voice Selection (compact)
                    providerSection

                    // Sample Text Editor (compact)
                    sampleTextSection

                    // Generate Button
                    generateSection

                    // Generated Samples List
                    if !viewModel.generatedSamples.isEmpty {
                        samplesListSection
                    }
                }
                .padding()
            }

            // Static Footer (always visible at bottom)
            if viewModel.estimatedDuration != nil || viewModel.selectedSampleIndex != nil {
                Divider()
                footerSection
            }
        }
        .frame(width: 650, height: 750)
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
        VStack(alignment: .leading, spacing: 16) {
            // Provider picker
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

            // Voice and Speed in a horizontal layout
            if !providerViewModel.availableVoices.isEmpty {
                HStack(spacing: 16) {
                    // Voice Selection
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Voice")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Picker("Voice", selection: $providerViewModel.selectedVoiceId) {
                            ForEach(providerViewModel.availableVoices) { voice in
                                if let d = voice.description {
                                    Text("\(voice.name) - \(d)").tag(voice.id as String?)
                                } else {
                                    Text("\(voice.name)").tag(voice.id as String?)
                                }
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity)
                    }

                    
                }
                // Speed Slider
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Speed")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2fx", providerViewModel.voiceSpeed))
                            .font(.caption)
                            .foregroundColor(.primary)
                            .monospacedDigit()
                    }

                    Slider(value: $providerViewModel.voiceSpeed, in: 0.25...4.0, step: 0.05)
                }
            } else {
                HStack {
                    Text(providerViewModel.canLoadVoices ? "No voices loaded yet" : "Configure provider settings first")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()

                    Button(providerViewModel.isLoadingVoices ? "Loading..." : "Load Voices") {
                        Task {
                            await providerViewModel.loadVoices()
                        }
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                    .disabled(providerViewModel.isLoadingVoices || !providerViewModel.canLoadVoices)
                }
            }
        }
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
    }

    // MARK: - Sample Text Section

    private var sampleTextSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sample Text")
                .font(.caption)
                .foregroundColor(.secondary)

            TextEditor(text: $viewModel.sampleText)
                .font(.system(.body, design: .serif))
                .frame(height: 100)
                .padding(8)
                .background(Color.surface)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                )

            Text("\(viewModel.sampleText.count) characters")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Generate Section

    private var generateSection: some View {
        VStack(spacing: 8) {
            Button(action: {
                // Update settings from provider view model
                viewModel.providerSettings = providerViewModel.currentSettings()

                Task {
                    await viewModel.generateSample()
                }
            }) {
                HStack(spacing: 6) {
                    if viewModel.isGenerating {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "waveform")
                    }
                    Text(viewModel.isGenerating ? "Generating..." : "Generate Sample")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.isGenerating || viewModel.selectedProviderId == nil || viewModel.selectedVoiceId == nil)

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
    }

    // MARK: - Samples List Section

    private var samplesListSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Samples")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.secondary)

            VStack(spacing: 8) {
                ForEach(Array(viewModel.generatedSamples.enumerated()), id: \.offset) { index, sample in
                    sampleCard(sample: sample, index: index)
                }
            }
        }
    }

    private func sampleCard(sample: GeneratedSample, index: Int) -> some View {
        let isSelected = viewModel.selectedSampleIndex == index

        return Button(action: {
            viewModel.selectSample(at: index)
        }) {
            HStack(spacing: 10) {
                // Large checkmark
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .accentColor : .secondary)
                    .font(.system(size: 22))

                VStack(spacing: 6) {
                    // Header row
                    HStack(spacing: 8) {
                        Text(sample.voice.name)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)

                        Spacer()

                        Text(sample.providerType.providerName)
                            .font(.caption)
                            .foregroundColor(.secondary)

                        if let cost = sample.cost {
                            Text("•")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Text(viewModel.formattedCost(cost))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    // Compact Audio Player
                    CompactAudioPlayerView(
                        audioData: sample.audioData
                    )
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.accentColor.opacity(0.08) : Color.surface)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Compact Audio Player

    private struct CompactAudioPlayerView: View {
        let audioData: Data

        @State private var player = AudioPlayer()

        var body: some View {
            HStack(spacing: 8) {
                // Play/Pause Button (small)
                Button(action: {
                    if player.isPlaying {
                        player.pause()
                    } else {
                        if player.currentTime >= player.duration {
                            player.seek(to: 0)
                        }
                        player.play()
                    }
                }) {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                .disabled(!player.isReady)

                if player.isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.7)
                }

                if player.isReady {
                    VStack(spacing: 2) {
                        // Progress slider
                        Slider(
                            value: Binding(
                                get: { player.currentTime },
                                set: { player.seek(to: $0) }
                            ),
                            in: 0...max(player.duration, 0.1)
                        )
                        .disabled(!player.isReady)

                        // Time labels
                        HStack {
                            Text(formatTime(player.currentTime))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .monospacedDigit()

                            Spacer()

                            Text(formatTime(player.duration))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .monospacedDigit()
                        }
                    }
                }
            }
            .onAppear {
                player.loadAudio(data: audioData)
            }
            .onDisappear {
                player.stop()
            }
        }

        private func formatTime(_ seconds: Double) -> String {
            let minutes = Int(seconds) / 60
            let secs = Int(seconds) % 60
            return String(format: "%d:%02d", minutes, secs)
        }
    }

    // MARK: - Footer Section (Static)

    private var footerSection: some View {
        VStack(spacing: 12) {
            // Estimates row (compact)
            if let duration = viewModel.estimatedDuration {
                HStack(spacing: 20) {
                    HStack(spacing: 6) {
                        Image(systemName: "clock")
                            .foregroundColor(.secondary)
                            .imageScale(.small)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Duration")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Text(viewModel.formattedDuration(duration))
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                        }
                    }

                    if let cost = viewModel.estimatedCost {
                        HStack(spacing: 6) {
                            Image(systemName: "dollarsign.circle")
                                .foregroundColor(.secondary)
                                .imageScale(.small)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Cost")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(viewModel.formattedCost(cost))
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.primary)
                            }
                        }
                    }

                    Spacer()
                }
                .padding(.horizontal)
            }

            // Action button
            Button(action: {
                let profile = viewModel.applySettingsToBook()
                onApplySettings(profile)
                dismiss()
            }) {
                Text(viewModel.selectedSampleIndex != nil ? "Use These Settings" : "Select a Sample")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.selectedSampleIndex == nil)
            .padding(.horizontal)
        }
        .padding(.vertical, 12)
        .background(Color.surface.opacity(0.8))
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
