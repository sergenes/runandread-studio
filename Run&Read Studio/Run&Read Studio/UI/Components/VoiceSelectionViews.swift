//
//  VoiceSelectionViews.swift
//  Run&Read Studio
//
//  Language first, then a voice of that language. Used in provider settings and in the sample sheet.
//

import SwiftUI
import AppKit

/// Picker for the narration language. Hidden when the provider's voices cover one language only.
struct VoiceLanguagePicker: View {
    @Bindable var viewModel: ProviderSettingsViewModel

    var body: some View {
        if viewModel.showsLanguagePicker {
            Picker("Language", selection: Binding(
                get: { viewModel.selectedVoiceLanguage },
                set: { viewModel.selectVoiceLanguage($0) }
            )) {
                ForEach(viewModel.voiceLanguages) { language in
                    Text("\(language.displayName) (\(language.voiceCount))")
                        .tag(language.code as String?)
                }
            }
            .pickerStyle(.menu)
        }
    }
}

/// Picker for a voice of the chosen language, best first.
struct FilteredVoicePicker: View {
    @Bindable var viewModel: ProviderSettingsViewModel

    var body: some View {
        Picker("Voice", selection: $viewModel.selectedVoiceId) {
            ForEach(viewModel.filteredVoices) { voice in
                Text(VoiceCatalog.pickerLabel(for: voice, withinLanguage: viewModel.showsLanguagePicker))
                    .tag(voice.id as String?)
            }
        }
        .pickerStyle(.menu)
    }
}

/// Tells the user how to get Enhanced and Premium system voices.
/// Prominent when the chosen language has only the preinstalled voices, a quiet line otherwise.
struct BetterVoicesHint: View {
    let languageName: String
    let isNeeded: Bool

    /// Apple renamed the section in macOS 26.
    private var settingsPath: String {
        if #available(macOS 26.0, *) {
            return "System Settings > Accessibility > Read & Speak"
        }
        return "System Settings > Accessibility > Spoken Content"
    }

    private var steps: String {
        "Open \(settingsPath), click the System voice menu and choose Manage Voices. Download a voice marked Enhanced or Premium. It appears here as soon as the download finishes."
    }

    var body: some View {
        if isNeeded {
            VStack(alignment: .leading, spacing: 8) {
                Label("\(languageName) has only standard voices installed", systemImage: "waveform.badge.exclamationmark")
                    .font(.subheadline.weight(.semibold))
                Text("Enhanced and Premium voices are free and sound much closer to a human narrator. \(steps)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Accessibility Settings") {
                    openAccessibilitySettings()
                }
                .controlSize(.small)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.12))
            .cornerRadius(8)
        } else {
            DisclosureGroup("How to add more voices") {
                VStack(alignment: .leading, spacing: 8) {
                    Text(steps)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Open Accessibility Settings") {
                        openAccessibilitySettings()
                    }
                    .controlSize(.small)
                }
                .padding(.top, 4)
            }
            .font(.caption)
        }
    }

    private func openAccessibilitySettings() {
        // No public link goes straight to the voices list, so this opens the Accessibility pane.
        if let url = URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
