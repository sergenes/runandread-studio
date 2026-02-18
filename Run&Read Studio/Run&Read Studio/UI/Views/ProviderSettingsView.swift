//
//  ProviderSettingsView.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import SwiftUI

struct ProviderSettingsView: View {
    @StateObject private var viewModel = ProviderSettingsViewModel()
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
                    // Provider Selection
                    providerSelectionSection

                    if viewModel.selectedProviderId != nil {
                        // API Key Section
                        apiKeySection

                        // Voice Settings Section
                        voiceSettingsSection

                        // Provider-Specific Settings
                        providerSpecificSettings
                    }
                }
                .padding()
            }
        }
        .frame(width: 600, height: 700)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Provider Selection

    private var providerSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TTS Provider")
                .font(.headline)
                .foregroundColor(.primary)

            Picker("Provider", selection: $viewModel.selectedProviderId) {
                ForEach(viewModel.providers, id: \.providerId) { provider in
                    Text(provider.providerName)
                        .tag(provider.providerId as String?)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: viewModel.selectedProviderId) { oldValue, newValue in
                if let providerId = newValue {
                    viewModel.selectProvider(providerId)
                }
            }

            if let providerId = viewModel.selectedProviderId,
               let provider = viewModel.providers.first(where: { $0.providerId == providerId }) {
                capabilitiesInfo(for: provider)
            }
        }
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
    }

    private func capabilitiesInfo(for provider: TTSProviderAdapter) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 16) {
                Label("Max length: \(provider.capabilities.maxTextLength) chars", systemImage: "textformat.size")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Label("Streaming: \(provider.capabilities.supportsStreaming ? "Yes" : "No")", systemImage: "waveform")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.top, 8)
    }

    // MARK: - API Key Section

    private var apiKeySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("API Key")
                .font(.headline)
                .foregroundColor(.primary)

            HStack {
                SecureField("Enter API key", text: $viewModel.apiKey)
                    .textFieldStyle(.roundedBorder)

                ActionButton(
                    title: viewModel.isValidating ? "Validating..." : "Test",
                    style: .secondary
                ) {
                    Task {
                        await viewModel.validateAPIKey()
                    }
                }
                .disabled(viewModel.apiKey.isEmpty || viewModel.isValidating)
                .frame(width: 100)

                ActionButton(
                    title: "Delete",
                    style: .destructive
                ) {
                    viewModel.deleteAPIKey()
                }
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
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
    }

    // MARK: - Voice Settings

    private var voiceSettingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Voice Settings")
                    .font(.headline)
                    .foregroundColor(.primary)

                Spacer()

                if !viewModel.availableVoices.isEmpty {
                    Text("\(viewModel.availableVoices.count) voices available")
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
                    .disabled(viewModel.isLoadingVoices || !viewModel.validationSuccess)
                }
            }

            if !viewModel.availableVoices.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Voice")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Picker("Voice", selection: $viewModel.selectedVoiceId) {
                        ForEach(viewModel.availableVoices) { voice in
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
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2fx", viewModel.voiceSpeed))
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .monospacedDigit()
                    }

                    Slider(value: $viewModel.voiceSpeed, in: 0.25...4.0, step: 0.25)
                }
            }
        }
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
    }

    // MARK: - Provider-Specific Settings

    @ViewBuilder
    private var providerSpecificSettings: some View {
        if viewModel.selectedProviderId == "openai" {
            openAISettings
        } else if viewModel.selectedProviderId == "elevenlabs" {
            elevenLabsSettings
        }
    }

    private var openAISettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("OpenAI Settings")
                .font(.headline)
                .foregroundColor(.primary)

            VStack(alignment: .leading, spacing: 8) {
                Text("Model")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Picker("Model", selection: $viewModel.openAIModel) {
                    Text("TTS-1 (Faster, $15/1M chars)").tag("tts-1")
                    Text("TTS-1 HD (Higher Quality, $30/1M chars)").tag("tts-1-hd")
                }
                .pickerStyle(.radioGroup)
            }
        }
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
    }

    private var elevenLabsSettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ElevenLabs Settings")
                .font(.headline)
                .foregroundColor(.primary)

            Group {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Stability")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2f", viewModel.elevenLabsStability))
                            .font(.subheadline)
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
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2f", viewModel.elevenLabsSimilarityBoost))
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .monospacedDigit()
                    }
                    Slider(value: $viewModel.elevenLabsSimilarityBoost, in: 0...1, step: 0.05)
                    Text("Higher values enhance voice similarity")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Style")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(String(format: "%.2f", viewModel.elevenLabsStyle))
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .monospacedDigit()
                    }
                    Slider(value: $viewModel.elevenLabsStyle, in: 0...1, step: 0.05)
                    Text("Higher values add more expressiveness")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Divider()

                Toggle("Use Speaker Boost", isOn: $viewModel.elevenLabsUseSpeakerBoost)
                    .font(.subheadline)
            }
        }
        .padding()
        .background(Color.surface)
        .cornerRadius(8)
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
