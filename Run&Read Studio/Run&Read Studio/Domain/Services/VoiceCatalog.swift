//
//  VoiceCatalog.swift
//  Run&Read Studio
//
//  Filtering, ordering and labelling rules for system voices
//

import Foundation

enum VoiceCatalog {
    /// Eloquence voices (Eddy, Flo, Grandma...) are robotic screen reader voices
    static let excludedIdentifierPrefixes = ["com.apple.eloquence."]

    static func isNarrationVoice(identifier: String, isNovelty: Bool) -> Bool {
        guard !isNovelty else { return false }
        let lowercased = identifier.lowercased()
        return !excludedIdentifierPrefixes.contains { lowercased.hasPrefix($0) }
    }

    /// 0 = same language and region, 1 = same language, 2 = other language
    static func localeMatchRank(voiceLanguage: String?, preferredLanguage: String) -> Int {
        guard let voiceLanguage else { return 2 }
        let voice = normalized(voiceLanguage)
        let preferred = normalized(preferredLanguage)

        if voice == preferred {
            return 0
        }
        if languageCode(of: voice) == languageCode(of: preferred) {
            return 1
        }
        return 2
    }

    /// Orders voices by locale match, then quality (best first), then name
    static func sorted(_ voices: [Voice], preferredLanguage: String) -> [Voice] {
        voices.sorted { lhs, rhs in
            let lhsMatch = localeMatchRank(voiceLanguage: lhs.language, preferredLanguage: preferredLanguage)
            let rhsMatch = localeMatchRank(voiceLanguage: rhs.language, preferredLanguage: preferredLanguage)
            if lhsMatch != rhsMatch {
                return lhsMatch < rhsMatch
            }

            let lhsQuality = lhs.quality?.rank ?? -1
            let rhsQuality = rhs.quality?.rank ?? -1
            if lhsQuality != rhsQuality {
                return lhsQuality > rhsQuality
            }

            let nameOrder = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            if nameOrder != .orderedSame {
                return nameOrder == .orderedAscending
            }
            return (lhs.language ?? "") < (rhs.language ?? "")
        }
    }

    /// Single-line label for menu pickers: name, quality badge, language.
    /// System voice names often already end in "(Enhanced)" or "(Premium)".
    static func pickerLabel(for voice: Voice) -> String {
        var parts = [voice.name]

        if let quality = voice.quality,
           !voice.name.localizedCaseInsensitiveContains(quality.displayName) {
            parts.append(quality.displayName)
        }
        if let language = voice.language, !language.isEmpty {
            parts.append(language)
        }

        return parts.joined(separator: " · ")
    }

    // MARK: - Language first

    /// A language the user can pick before picking a voice.
    struct Language: Identifiable, Equatable {
        /// Lowercased language code, "en" for en-US and en-GB alike
        let code: String
        let displayName: String
        let voiceCount: Int

        var id: String { code }
    }

    /// "en-US", "en_GB" and "EN" all give "en"
    static func languageCode(of language: String) -> String {
        String(normalized(language).prefix { $0 != "-" })
    }

    /// The languages these voices cover, sorted by name as shown in `locale`.
    /// A voice without a language (multilingual cloud voices) belongs to every
    /// language and is not counted here.
    static func languages(in voices: [Voice], locale: Locale = .current) -> [Language] {
        var counts: [String: Int] = [:]
        for voice in voices {
            guard let language = voice.language, !language.isEmpty else { continue }
            counts[languageCode(of: language), default: 0] += 1
        }
        return counts
            .map { code, count in
                Language(code: code,
                         displayName: locale.localizedString(forLanguageCode: code)?.localizedCapitalized ?? code,
                         voiceCount: count)
            }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    /// Voices that can read `languageCode`: those of that language plus those with no language at all
    static func voices(_ voices: [Voice], inLanguage languageCode: String?) -> [Voice] {
        guard let languageCode, !languageCode.isEmpty else { return voices }
        return voices.filter { voice in
            guard let language = voice.language, !language.isEmpty else { return true }
            return self.languageCode(of: language) == languageCode
        }
    }

    /// The language to start with: the one the user picked before, else the one of the
    /// voice already selected, else the system language, else the first available
    static func initialLanguage(saved: String?, selectedVoice: Voice?, available: [Language],
                                systemLanguage: String) -> String? {
        let codes = Set(available.map(\.code))
        if let voiceLanguage = selectedVoice?.language, !voiceLanguage.isEmpty {
            let code = languageCode(of: voiceLanguage)
            if codes.contains(code) { return code }
        }
        if let saved, codes.contains(saved) { return saved }
        let system = languageCode(of: systemLanguage)
        if codes.contains(system) { return system }
        return available.first?.code
    }

    /// True when at least one voice is better than the preinstalled compact tier
    static func hasHighQualityVoice(_ voices: [Voice]) -> Bool {
        voices.contains { ($0.quality?.rank ?? 0) > Voice.Quality.standard.rank }
    }

    /// Label for a voice once the language is already chosen: name, quality badge and
    /// the region, which is what still tells voices apart ("Daniel · Enhanced · United Kingdom")
    static func pickerLabel(for voice: Voice, withinLanguage: Bool, locale: Locale = .current) -> String {
        guard withinLanguage else { return pickerLabel(for: voice) }
        var parts = [voice.name]
        if let quality = voice.quality,
           quality != .standard,
           !voice.name.localizedCaseInsensitiveContains(quality.displayName) {
            parts.append(quality.displayName)
        }
        if let language = voice.language,
           let region = Locale(identifier: normalized(language)).region?.identifier,
           let regionName = locale.localizedString(forRegionCode: region) {
            parts.append(regionName)
        } else if voice.quality == nil, let description = voice.description, !description.isEmpty {
            parts.append(description)
        }
        return parts.joined(separator: " · ")
    }

    private static func normalized(_ language: String) -> String {
        language.replacingOccurrences(of: "_", with: "-").lowercased()
    }
}
