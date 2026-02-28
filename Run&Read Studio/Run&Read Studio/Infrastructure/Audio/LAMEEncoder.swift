//
//  LAMEEncoder.swift
//  Run&Read Studio
//
//  Swift wrapper for LAME MP3 encoder
//

import Foundation
import OSLog
import SwiftLAME

/// Swift wrapper for LAME MP3 encoder
class LAMEEncoder {
    private let logger = Logger.tts
    
    /// Encodes a WAV file to MP3 using LAME
    /// - Parameters:
    ///   - sourceURL: Path to input WAV file
    ///   - destinationURL: Path to output MP3 file
    ///   - bitrate: MP3 bitrate in kbps (default: 192)
    ///   - quality: LAME quality setting 0-9, where 0 is best (default: 2)
    ///   - progressHandler: Optional handler for progress updates (0.0 to 1.0)
    func encode(
        sourceURL: URL,
        destinationURL: URL,
        bitrate: Int = 192,
        quality: Int = 2,
        progressHandler: ((Double) -> Void)? = nil
    ) async throws {
        logger.info("Encoding MP3 using SwiftLAME: \(sourceURL.path) -> \(destinationURL.path)")

        let lameQuality = Self.mapQuality(quality)
        let configuration = LameConfiguration(
            sampleRate: .default,
            bitrateMode: .constant(Int32(bitrate)),
            quality: lameQuality
        )

        do {
            let encoder = try SwiftLameEncoder(
                sourceUrl: sourceURL,
                configuration: configuration,
                destinationUrl: destinationURL
            )
            
            // Set up a periodic progress update during encoding
            // Since SwiftLameEncoder doesn't have a progress callback, we'll use a timer
            // to provide updates so the UI doesn't look frozen.
            let progressTask = Task.detached {
                var progress = 0.0
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_000_000_000) // 1.0s (reduced frequency)
                    if progress < 0.95 {
                        progress += 0.05 // Faster increment
                        // Dispatch to MainActor to avoid blocking
                        await MainActor.run {
                            progressHandler?(progress)
                        }
                    }
                }
            }

            // Run encoding on a detached task to avoid blocking
            try await Task.detached(priority: .userInitiated) {
                try await encoder.encode(priority: .userInitiated)
            }.value
            
            progressTask.cancel()
            
            // Final progress update on MainActor
            await MainActor.run {
                progressHandler?(1.0)
            }
            logger.info("LAME encoding completed successfully")
        } catch {
            logger.error("SwiftLAME failed: \(String(describing: error))")
            throw LAMEEncoderError.encodingFailed(underlying: error)
        }
    }

    private static func mapQuality(_ quality: Int) -> LameQuality {
        // LAME uses 0 (best) ... 9 (worst). SwiftLAME exposes a smaller set, so approximate.
        let clamped = max(0, min(9, quality))
        switch clamped {
        case 0:
            return .best
        case 1, 2:
            return .nearBest
        case 3, 4, 5, 6:
            return .standard
        case 7, 8:
            return .ok
        default:
            return .worst
        }
    }
}

enum LAMEEncoderError: LocalizedError {
    case encodingFailed(underlying: Error)
    
    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "LAME encoding failed"
        }
    }

    var failureReason: String? {
        switch self {
        case .encodingFailed(let underlying):
            return underlying.localizedDescription
        }
    }
}
