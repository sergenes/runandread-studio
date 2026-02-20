//
//  PagePlaybackControls.swift
//  Run&Read Studio
//
//  Playback controls for page audio segments
//

import SwiftUI

struct PagePlaybackControls: View {
    let segments: [PageAudioStatus.SegmentInfo]
    @ObservedObject var playbackViewModel: PagePlaybackViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                // Play/Pause button
                Button(action: {
                    if playbackViewModel.isPlaying {
                        playbackViewModel.pause()
                    } else {
                        playbackViewModel.playAllSegments()
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: playbackViewModel.isPlaying ? "pause.fill" : "play.fill")
                            .font(.caption)

                        Text(playbackViewModel.isPlaying ? "Pause" : "Play")
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.accentColor)
                    .cornerRadius(6)
                }
                .buttonStyle(.plain)

                // Stop button (when playing)
                if playbackViewModel.isPlaying {
                    Button(action: {
                        playbackViewModel.stop()
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "stop.fill")
                                .font(.caption)

                            Text("Stop")
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.8))
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }

            // Progress bar (when playing)
            if playbackViewModel.isPlaying {
                ProgressView(value: playbackViewModel.playbackProgress)
                    .tint(.accentColor)
            }
            
            // Error message
            if let error = playbackViewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Previews

#Preview("Playback Controls") {
    let mockSegments = [
        PageAudioStatus.SegmentInfo(
            segmentId: UUID(),
            order: 0,
            text: "Sample text 1",
            status: .done,
            audioFilePath: "/path/to/audio1.m4a",
            duration: 5.0
        ),
        PageAudioStatus.SegmentInfo(
            segmentId: UUID(),
            order: 1,
            text: "Sample text 2",
            status: .done,
            audioFilePath: "/path/to/audio2.m4a",
            duration: 4.5
        ),
        PageAudioStatus.SegmentInfo(
            segmentId: UUID(),
            order: 2,
            text: "Sample text 3",
            status: .done,
            audioFilePath: "/path/to/audio3.m4a",
            duration: 6.0
        )
    ]
    
    PagePlaybackControls(
        segments: mockSegments,
        playbackViewModel: PagePlaybackViewModel()
    )
    .padding()
    .frame(width: 500)
}
