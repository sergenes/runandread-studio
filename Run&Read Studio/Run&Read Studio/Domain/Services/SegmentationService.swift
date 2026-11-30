//
//  SegmentationService.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

/// Service for splitting text into segments suitable for TTS synthesis
protocol SegmentationService {
    /// Segment text according to provider capabilities
    /// - Parameters:
    ///   - text: Normalized text to segment
    ///   - maxLength: Maximum segment length (from provider capabilities)
    /// - Returns: Array of text segments
    func segment(_ text: String, maxLength: Int) -> [String]
}

// MARK: - Default Implementation

class DefaultSegmentationService: SegmentationService {
    func segment(_ text: String, maxLength: Int) -> [String] {
        var segments: [String] = []
        var currentSegment = ""
        
        // Split by paragraphs first
        let paragraphs = text.components(separatedBy: "\n\n")
        
        for paragraph in paragraphs {
            // If paragraph is short enough, try to add it to current segment
            if currentSegment.count + paragraph.count + 2 <= maxLength {
                if !currentSegment.isEmpty {
                    currentSegment += "\n\n"
                }
                currentSegment += paragraph
            } else {
                // Save current segment if not empty
                if !currentSegment.isEmpty {
                    segments.append(currentSegment)
                    currentSegment = ""
                }
                
                // If paragraph itself is too long, split by sentences
                if paragraph.count > maxLength {
                    let sentences = splitIntoSentences(paragraph)
                    for sentence in sentences {
                        if currentSegment.count + sentence.count + 1 <= maxLength {
                            if !currentSegment.isEmpty {
                                currentSegment += " "
                            }
                            currentSegment += sentence
                        } else {
                            if !currentSegment.isEmpty {
                                segments.append(currentSegment)
                            }
                            currentSegment = sentence
                            
                            // If single sentence is too long, hard split
                            if currentSegment.count > maxLength {
                                let chunks = hardSplit(currentSegment, maxLength: maxLength)
                                segments.append(contentsOf: chunks.dropLast())
                                currentSegment = chunks.last ?? ""
                            }
                        }
                    }
                } else {
                    currentSegment = paragraph
                }
            }
        }
        
        // Add remaining segment
        if !currentSegment.isEmpty {
            segments.append(currentSegment)
        }
        
        return segments
    }
    
    func splitIntoSentences(_ text: String) -> [String] {
        // Simple sentence splitting (can be improved with NLP).
        // Group 1 is the terminal punctuation, which stays with its sentence
        // so the voice keeps sentence pauses and question intonation.
        let pattern = "([.!?]+)\\s+"
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return [text]
        }

        let range = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, range: range)

        var components: [String] = []
        var lastIndex = text.startIndex

        for match in matches {
            if let punctuation = Range(match.range(at: 1), in: text),
               let separator = Range(match.range, in: text) {
                let sentence = String(text[lastIndex..<punctuation.upperBound])
                if !sentence.isEmpty {
                    components.append(sentence)
                }
                lastIndex = separator.upperBound
            }
        }

        // Add remaining text
        if lastIndex < text.endIndex {
            let remaining = String(text[lastIndex...])
            if !remaining.isEmpty {
                components.append(remaining)
            }
        }

        return components
    }

    private func hardSplit(_ text: String, maxLength: Int) -> [String] {
        var chunks: [String] = []
        var remaining = text
        
        while remaining.count > maxLength {
            let endIndex = remaining.index(remaining.startIndex, offsetBy: maxLength)
            chunks.append(String(remaining[..<endIndex]))
            remaining = String(remaining[endIndex...])
        }
        
        if !remaining.isEmpty {
            chunks.append(remaining)
        }
        
        return chunks
    }
}
