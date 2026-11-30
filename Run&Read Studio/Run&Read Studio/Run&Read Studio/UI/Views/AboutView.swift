//
//  AboutView.swift
//  Run&Read Studio
//
//  Created by Junie on 2/26/26.
//

import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("About Run&Read Studio")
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
                VStack(alignment: .leading, spacing: 20) {
                    // App Logo and Name
                    HStack(spacing: 20) {
                        if let image = NSImage(named: "AppIcon") {
                            Image(nsImage: image)
                                .resizable()
                                .frame(width: 80, height: 80)
                                .cornerRadius(16)
                        } else {
                            Image(systemName: "book.closed.fill")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 80, height: 80)
                                .foregroundColor(.accentColor)
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Run&Read Studio")
                                .font(.title)
                                .bold()
                            Text("Version \(Bundle.main.releaseVersionNumber ?? "1.0") (\(Bundle.main.buildVersionNumber ?? "1"))")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 10)
                    
                    // Main Description
                    Text("Run&Read Studio is a powerful desktop companion for the Run&Read ecosystem, designed to bring your digital content to life. Using high-quality text-to-speech engines, our app converts PDFs, EPUBs, and TXT files into engaging audio—perfect for creating your own audiobooks or listening to long-form content.")
                    
                    // Our Mission Section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Our Mission")
                            .font(.title3)
                            .bold()
                        Text("We believe that great literature and valuable information should be accessible to everyone. Run&Read Studio makes it easy to process and listen to your digital library, whether you're at your desk or preparing content for your mobile devices.")
                    }
                    
                    // Curated Library Section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Public Domain Content")
                            .font(.title3)
                            .bold()
                        Text("We encourage the exploration of classic literature through public domain sources like Project Gutenberg. These timeless works are legally free to use and share. We support authors and publishers and encourage users to enjoy content they have legally acquired.")
                        
                        Link(destination: URL(string: "https://gutenberg.org")!) {
                            Label("Visit Project Gutenberg", systemImage: "arrow.up.right.square")
                        }
                    }
                    
                    // Legal Notice Section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Legal & Copyright Notice")
                            .font(.title3)
                            .bold()
                        Text("Run&Read is committed to respecting intellectual property rights. Please use this app only for your personally purchased digital content or for works that are in the public domain.")
                    }
                    
                    // Acknowledgements Section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Acknowledgements")
                            .font(.title3)
                            .bold()

                        Text("MP3 encoding uses LAME through the SwiftLAME package. Both are licensed under the GNU Lesser General Public License, version 2.1. The source code of Run&Read Studio is public, so the app can be rebuilt with a modified version of LAME.")

                        Link(destination: URL(string: "https://lame.sourceforge.io")!) {
                            Label("LAME project", systemImage: "arrow.up.right.square")
                        }
                        Link(destination: URL(string: "https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html")!) {
                            Label("LGPL 2.1 license text", systemImage: "arrow.up.right.square")
                        }
                        Link(destination: URL(string: "https://github.com/sergenes/runandread-studio")!) {
                            Label("Run&Read Studio source code", systemImage: "arrow.up.right.square")
                        }

                        Text("This app also uses these open-source packages:")
                            .padding(.top, 4)

                        ForEach(Self.acknowledgedPackages, id: \.name) { package in
                            Text("\(package.name): \(package.license)")
                                .font(.callout)
                                .foregroundColor(.secondary)
                        }
                    }

                    Divider()
                    
                    // Links and Support
                    VStack(alignment: .leading, spacing: 12) {
                        Link(destination: URL(string: "https://answersolutions.net")!) {
                            Label("Visit our website", systemImage: "house")
                        }
                        
                        Link(destination: URL(string: "https://github.com/sergenes/runandread-audiobook")!) {
                            Label("Open-source tooling on GitHub", systemImage: "code.branch")
                        }
                        
                        Button(action: reportIssue) {
                            Label("Report an Issue", systemImage: "exclamationmark.bubble")
                        }
                        .buttonStyle(.link)
                        
                        Button(action: rateApp) {
                            Label("Rate the App", systemImage: "star")
                        }
                        .buttonStyle(.link)
                    }
                    .padding(.top, 10)
                    
                    Text("Thank you for choosing Run&Read Studio. We hope our app enriches your workflow and makes reading more accessible!")
                        .font(.callout)
                        .foregroundColor(.secondary)
                        .padding(.top, 10)
                    
                    Text("© 2026 Answer Solutions")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 20)
                }
                .padding(30)
            }
        }
        .frame(width: 500, height: 650)
        .background(Color(NSColor.windowBackgroundColor))
    }
    
    private static let acknowledgedPackages: [(name: String, license: String)] = [
        ("ZIPFoundation, © Thomas Zoechling", "MIT License"),
        ("EPUBKit, © Witek Bobrowski", "MIT License"),
        ("SwiftSoup, © Jonathan Hedley and contributors", "MIT License"),
        ("AEXML, © Marko Tadić", "MIT License"),
        ("Zip, © Roy Marmelstein", "MIT License"),
        ("LRUCache, © Nick Lockwood", "MIT License"),
        ("Swift Atomics, © Apple Inc. and the Swift project authors", "Apache License 2.0")
    ]

    private func reportIssue() {
        let subject = "Run&Read Studio Support/Feedback Report"
        let body = """
        
        ==Report Begins==========
        Input here your feedback or the details of the issues you have.
        
        ==Report Ends============
        
        OS Version: \(ProcessInfo.processInfo.operatingSystemVersionString)
        App Version: \(Bundle.main.releaseVersionNumber ?? "1.0") (\(Bundle.main.buildVersionNumber ?? "1"))
        """
        
        let encodedSubject = subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let encodedBody = body.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let mailto = "mailto:support@answersolutions.net?subject=\(encodedSubject)&body=\(encodedBody)"
        
        if let url = URL(string: mailto) {
            NSWorkspace.shared.open(url)
        }
    }
    
    private func rateApp() {
        // Replace with actual App Store URL when available
        if let url = URL(string: "macappstore://apps.apple.com/app/run-read-studio-audiobooks/id6759672375?action=write-review") {
            NSWorkspace.shared.open(url)
        }
    }
}

extension Bundle {
    var releaseVersionNumber: String? {
        return infoDictionary?["CFBundleShortVersionString"] as? String
    }
    var buildVersionNumber: String? {
        return infoDictionary?["CFBundleVersion"] as? String
    }
}

#Preview {
    AboutView()
}
