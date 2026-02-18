//
//  TextNormalizationService.swift
//  Run&Read Studio
//
//  Created by Claude on 2/18/26.
//

import Foundation

/// Service for normalizing text before TTS synthesis
protocol TextNormalizationService {
    /// Normalize text with the specified preset
    /// - Parameters:
    ///   - text: Raw text to normalize
    ///   - preset: Normalization preset to apply
    /// - Returns: Normalized text
    func normalize(_ text: String, preset: NormalizationPreset) -> String
}

enum NormalizationPreset {
    case narrationFriendly // Optimized for natural speech
    case literal // Minimal changes, preserve original
    case custom(rules: [NormalizationRule])
}

enum NormalizationRule {
    case stripWhitespace
    case normalizePunctuation
    case normalizeQuotes
    case handleHyphenation
    case expandAbbreviations
    case normalizeNumbers
}

// MARK: - Default Implementation

class DefaultTextNormalizationService: TextNormalizationService {
    func normalize(_ text: String, preset: NormalizationPreset) -> String {
        let rules: [NormalizationRule]
        
        switch preset {
        case .narrationFriendly:
            rules = [.stripWhitespace, .normalizePunctuation, .normalizeQuotes, .handleHyphenation]
        case .literal:
            rules = [.stripWhitespace]
        case .custom(let customRules):
            rules = customRules
        }
        
        var normalized = text
        for rule in rules {
            normalized = apply(rule: rule, to: normalized)
        }
        
        return normalized
    }
    
    private func apply(rule: NormalizationRule, to text: String) -> String {
        switch rule {
        case .stripWhitespace:
            return text
                .replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
                .replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            
        case .normalizePunctuation:
            return text
                .replacingOccurrences(of: "…", with: "...")
                .replacingOccurrences(of: "—", with: " -- ")
                .replacingOccurrences(of: "–", with: " - ")
            
        case .normalizeQuotes:
            return text
                .replacingOccurrences(of: "\u{201C}", with: "\"") // Left double quote
                .replacingOccurrences(of: "\u{201D}", with: "\"") // Right double quote
                .replacingOccurrences(of: "\u{2018}", with: "'")  // Left single quote
                .replacingOccurrences(of: "\u{2019}", with: "'")
            
        case .handleHyphenation:
            // Remove end-of-line hyphens
            return text.replacingOccurrences(of: "-\\n", with: "", options: .regularExpression)
            
        case .expandAbbreviations:
            // TODO: Implement abbreviation expansion
            return text
            
        case .normalizeNumbers:
            // TODO: Implement number normalization (e.g., "1st" -> "first")
            return text
        }
    }
}
