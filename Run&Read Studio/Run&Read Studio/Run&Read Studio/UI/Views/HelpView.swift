//
//  HelpView.swift
//  Run&Read Studio
//
//  Created by Junie on 2/26/26.
//

import SwiftUI

struct HelpView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Run&Read Studio Help")
                    .font(.title2)
                    .fontWeight(.bold)
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
            .background(Color(NSColor.windowBackgroundColor))
            
            Divider()
            
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    
                    HelpSection(title: "Getting Started", icon: "play.circle.fill") {
                        HelpItem(title: "Importing Books", description: "Click the 'Import' button in the sidebar to add PDF, EPUB, or TXT files. You can also import text directly from your clipboard.")
                        HelpItem(title: "Selecting a Book", description: "Select a book from the library sidebar to view its details and manage audio generation.")
                    }
                    
                    HelpSection(title: "Audio Generation", icon: "waveform.path") {
                        HelpItem(title: "Configure Voice", description: "In the book detail view, click 'Settings' to choose a TTS provider (like Apple, ElevenLabs, or OpenAI) and select a voice.")
                        HelpItem(title: "Generate Audio", description: "Click 'Generate Full Audiobook' to start the synthesis process. You can monitor progress and resume if interrupted.")
                        HelpItem(title: "Preview", description: "Generate a small sample of any page to test your voice settings before committing to a full generation.")
                    }
                    
                    HelpSection(title: "Playback & Export", icon: "headphones") {
                        HelpItem(title: "Listening", description: "Once audio is generated, use the built-in player to listen to your books directly in the app.")
                        HelpItem(title: "Exporting", description: "Click 'Export' to save your generated audio as high-quality MP3 files, organized by chapter.")
                    }
                    
                    HelpSection(title: "Tips", icon: "lightbulb.fill") {
                        HelpItem(title: "Keyboard Shortcuts", description: "Use standard macOS shortcuts for navigation. Press 'Enter' for default actions in dialogs.")
                        HelpItem(title: "Storage Management", description: "Generated audio files can take up significant space. You can delete audio files for individual books in the detail view to free up space while keeping your book settings.")
                    }
                    
                    Divider()
                    
                    VStack(alignment: .center, spacing: 12) {
                        Text("Still need help?")
                            .font(.headline)
                        
                        Text("If you have specific questions or encounter issues, please contact our support team.")
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                        
                        Link(destination: URL(string: "mailto:support@answersolutions.net")!) {
                            Label("Contact Support", systemImage: "envelope")
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                }
                .padding(30)
            }
        }
        .frame(width: 600, height: 700)
        .background(Color(NSColor.windowBackgroundColor))
    }
}

struct HelpSection<Content: View>: View {
    let title: String
    let icon: String
    let content: Content
    
    init(title: String, icon: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(.accentColor)
                    .font(.title3)
                Text(title)
                    .font(.title3)
                    .bold()
            }
            
            VStack(alignment: .leading, spacing: 12) {
                content
            }
            .padding(.leading, 28)
        }
    }
}

struct HelpItem: View {
    let title: String
    let description: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            Text(description)
                .font(.body)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    HelpView()
}
