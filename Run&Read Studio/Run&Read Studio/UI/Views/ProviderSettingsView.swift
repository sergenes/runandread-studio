//
//  ProviderSettingsView.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import SwiftUI

struct ProviderSettingsView: View {
    @State private var viewModel = ProviderSettingsViewModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("TTS Provider Settings")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                Spacer()

                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
            .background(Color.surface)

            Divider()

            // Content
            ScrollView {
                VStack(spacing: 24) {
                    // Free Provider Section (Always visible)
                    freeProviderSection

                    // Premium Providers Section (Collapsible)
                    premiumProvidersSection
                }
                .padding()
            }
        }
        .frame(width: 600, height: 700)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Free Provider Section

    private var freeProviderSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Free Provider")
                    .font(.headline)
                    .foregroundColor(.primary)

                Spacer()

                Text("No API Key Required")
                    .font(.caption)
                    .foregroundColor(.green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(4)
            }

            VStack(alignment: .leading, spacing: 16) {
                // Provider name (Apple TTS)
                if let provider = viewModel.localProviders.first {
                    HStack {
                        Image(systemName: "speaker.wave.2.fill")
                            .foregroundColor(.accentColor)
                        Text(provider.providerName)
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Spacer()
                        Text("Built-in • Offline")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.surface.opacity(0.5))
                    .cornerRadius(8)
                }

                Divider()

                // Voice Selection
                if !viewModel.localVoices.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Voice")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        Picker("Voice", selection: $viewModel.selectedLocalVoiceId) {
                            ForEach(viewModel.localVoices) { voice in
                                VStack(alignment: .leading) {
                                    Text(voice.name)
                                    if let lang = voice.language {
                                        Text(lang)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .tag(voice.id as String?)
                            }
                        }
                        .pickerStyle(.menu)
                    }

                    Divider()

                    // Rate Slider
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Speaking Rate")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(String(format: "%.2fx", viewModel.localVoiceRate))
                                .font(.subheadline)
                                .foregroundColor(.primary)
                                .monospacedDigit()
                        }

                        Slider(value: Binding(
                            get: { Double(viewModel.localVoiceRate) },
                            set: { viewModel.localVoiceRate = Float($0) }
                        ), in: 0.5...2.0, step: 0.05)
                    }

                    Divider()

                    // Pitch Slider
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Pitch")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(String(format: "%.2f", viewModel.localVoicePitch))
                                .font(.subheadline)
                                .foregroundColor(.primary)
                                .monospacedDigit()
                        }

                        Slider(value: Binding(
                            get: { Double(viewModel.localVoicePitch) },
                            set: { viewModel.localVoicePitch = Float($0) }
                        ), in: -1.0...1.0, step: 0.05)
                    }

                    Divider()

                    // Volume Slider
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Volume")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(String(format: "%.2f", viewModel.localVoiceVolume))
                                .font(.subheadline)
                                .foregroundColor(.primary)
                                .monospacedDigit()
                        }

                        Slider(value: Binding(
                            get: { Double(viewModel.localVoiceVolume) },
                            set: { viewModel.localVoiceVolume = Float($0) }
                        ), in: 0.0...1.0, step: 0.05)
                    }

                    Divider()

                    // Disclaimer
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle")
                            .foregroundColor(.secondary)
                        Text("Enhanced voices may require download on first use")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding()
            .background(Color.surface)
            .cornerRadius(8)
        }
    }

    // MARK: - Premium Providers Section

    private var premiumProvidersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Section Header (Collapsible)
            Button(action: {
                withAnimation {
                    viewModel.premiumSectionExpanded.toggle()
                }
            }) {
                HStack {
                    Text("Premium Providers")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Spacer()

                    Text("Requires API Key")
                        .font(.caption)
                        .foregroundColor(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(4)

                    Image(systemName: viewModel.premiumSectionExpanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.secondary)
                }
            }
            .buttonStyle(.plain)

            // Expanded Content
            if viewModel.premiumSectionExpanded {
                VStack(alignment: .leading, spacing: 16) {
                    // Provider Selection
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Provider")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        Picker("Provider", selection: Binding(
                            get: { viewModel.selectedProviderType == .cloud ? viewModel.selectedProviderId : nil },
                            set: { if let id = $0 { viewModel.selectCloudProvider(id) } }
                        )) {
                            ForEach(viewModel.cloudProviders, id: \.providerId) { provider in
                                Text(provider.providerName).tag(provider.providerId as String?)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    Divider()

                    // API Key Section
                    apiKeySection

                    // Voice Settings (if validated)
                    if viewModel.validationSuccess {
                        Divider()
                        cloudVoiceSettingsSection
                    }

                    // Provider-Specific Settings
                    if viewModel.validationSuccess {
                        Divider()
                        providerSpecificSettings
                    }
                }
                .padding()
                .background(Color.surface)
                .cornerRadius(8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // MARK: - API Key Section

    private var apiKeySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("API Key")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                if viewModel.hasStoredKey {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .help("API key is stored")
                }
            }

            HStack {
                if viewModel.isAPIKeyReadOnly {
                    TextField("", text: $viewModel.apiKey)
                        .textFieldStyle(.roundedBorder)
                        .disabled(true)
                } else {
                    SecureField("Enter API key", text: $viewModel.apiKey)
                        .textFieldStyle(.roundedBorder)
                }

                ActionButton(
                    title: viewModel.isValidating ? "Validating..." : "Test",
                    style: .secondary
                ) {
                    Task {
                        await viewModel.validateAPIKey()
                    }
                }
                .disabled(viewModel.apiKey.isEmpty || viewModel.isValidating || viewModel.isAPIKeyReadOnly)
                .frame(width: 100)

                ActionButton(
                    title: "Delete",
                    style: .destructive
                ) {
                    viewModel.confirmDeleteAPIKey()
                }
                .disabled(!viewModel.hasStoredKey)
                .frame(width: 80)
            }

            if let message = viewModel.validationMessage {
                HStack(spacing: 6) {
                    Image(systemName: viewModel.validationSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundColor(viewModel.validationSuccess ? .green : .red)
                    Text(message)
                        .font(.caption)
                        .foregroundColor(viewModel.validationSuccess ? .green : .red)
                }
            }

            Text("Your API key is stored securely in the macOS Keychain.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .alert("Delete API Key", isPresented: $viewModel.showDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                viewModel.deleteAPIKey()
            }
        } message: {
            Text("Are you sure you want to delete this API key? This action cannot be undone.")
        }
    }

    // MARK: - Cloud Voice Settings

    private var cloudVoiceSettingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Voice Settings")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Spacer()

                if !viewModel.cloudVoices.isEmpty {
                    Text("\(viewModel.cloudVoices.count) voices available")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    ActionButton(
                        title: viewModel.isLoadingVoices ? "Loading..." : "Load Voices",
                        style: .secondary
                    ) {
                        Task {
                            await viewModel.loadVoices()
                        }
                    }
                    .disabled(viewModel.isLoadingVoices)
                }
            }

            if !viewModel.cloudVoices.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Voice")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Picker("Voice", selection: $viewModel.selectedCloudVoiceId) {
                        ForEach(viewModel.cloudVoices) { voice in
                            VStack(alignment: .leading) {
                                Text(voice.name)
                                if let description = voice.description {
                                    Text(description)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .tag(voice.id as String?)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Speed")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2fx", viewModel.cloudVoiceSpeed))
                            .font(.caption)
                            .foregroundColor(.primary)
                            .monospacedDigit()
                    }

                    Slider(value: $viewModel.cloudVoiceSpeed, in: 0.25...4.0, step: 0.25)
                }
            }
        }
    }

    // MARK: - Provider-Specific Settings

    @ViewBuilder
    private var providerSpecificSettings: some View {
        if viewModel.selectedProviderId == "openai" {
            openAISettings
        } else if viewModel.selectedProviderId == "elevenlabs" {
            elevenLabsSettings
        } else if viewModel.selectedProviderId == "deepgram" {
            deepgramSettings
        }
    }

    private var openAISettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("OpenAI Settings")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)

            VStack(alignment: .leading, spacing: 8) {
                Text("Model")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Picker("Model", selection: $viewModel.openAIModel) {
                    Text("TTS-1 (Faster, $15/1M chars)").tag("tts-1")
                    Text("TTS-1 HD (Higher Quality, $30/1M chars)").tag("tts-1-hd")
                }
                .pickerStyle(.radioGroup)
            }
        }
    }

    private var elevenLabsSettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ElevenLabs Settings")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)

            Group {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Stability")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2f", viewModel.elevenLabsStability))
                            .font(.caption)
                            .foregroundColor(.primary)
                            .monospacedDigit()
                    }
                    Slider(value: $viewModel.elevenLabsStability, in: 0...1, step: 0.05)
                    Text("Higher values make speech more consistent but less expressive")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Similarity Boost")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2f", viewModel.elevenLabsSimilarityBoost))
                            .font(.caption)
                            .foregroundColor(.primary)
                            .monospacedDigit()
                    }
                    Slider(value: $viewModel.elevenLabsSimilarityBoost, in: 0...1, step: 0.05)
                    Text("Higher values enhance voice similarity")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Divider()

                Toggle("Use Speaker Boost", isOn: $viewModel.elevenLabsUseSpeakerBoost)
                    .font(.caption)
            }
        }
    }

    private var deepgramSettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Deepgram Settings")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)

            VStack(alignment: .leading, spacing: 8) {
                Text("Encoding")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Picker("Encoding", selection: $viewModel.deepgramEncoding) {
                    Text("MP3").tag("mp3")
                    Text("Linear PCM").tag("linear16")
                    Text("Opus").tag("opus")
                }
                .pickerStyle(.segmented)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Sample Rate")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Picker("Sample Rate", selection: $viewModel.deepgramSampleRate) {
                    Text("16 kHz").tag(16000)
                    Text("24 kHz").tag(24000)
                    Text("48 kHz").tag(48000)
                }
                .pickerStyle(.segmented)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Bitrate")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Picker("Bitrate", selection: $viewModel.deepgramBitrate) {
                    Text("64 kbps").tag(64000)
                    Text("128 kbps").tag(128000)
                    Text("192 kbps").tag(192000)
                    Text("256 kbps").tag(256000)
                }
                .pickerStyle(.segmented)
            }
        }
    }
}

// MARK: - Previews

#Preview("Provider Settings") {
    ProviderSettingsView()
}

#Preview("Dark Mode") {
    ProviderSettingsView()
        .preferredColorScheme(.dark)
}
