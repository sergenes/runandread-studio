//
//  Run_Read_StudioApp.swift
//  Run&Read Studio
//
//  Created by Serge Nes on 2/17/26.
//

import SwiftUI

@main
struct Run_Read_StudioApp: App {
    @State private var showingAbout = false
    @State private var showingHelp = false

    init() {
        // Nothing generates yet, so any job still marked running was interrupted
        SynthesisJobRepository.shared.recoverInterruptedJobs()
    }
    
    var body: some Scene {
        WindowGroup {
            MainView()
                .sheet(isPresented: $showingAbout) {
                    AboutView()
                }
                .sheet(isPresented: $showingHelp) {
                    HelpView()
                }
        }
        .defaultSize(width: 1200, height: 800)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Run&Read Studio") {
                    showingAbout = true
                }
            }
            
            CommandGroup(replacing: .help) {
                Button("Run&Read Studio Help") {
                    showingHelp = true
                }
                .keyboardShortcut("?", modifiers: .command)
            }
        }
    }
}
