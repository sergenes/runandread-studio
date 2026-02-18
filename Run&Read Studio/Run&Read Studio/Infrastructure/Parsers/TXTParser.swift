//
//  TXTParser.swift
//  Run&Read Studio
//
//  Parser for plain text files
//

import Foundation
import OSLog

private let logger = Logger.ingestion

class TXTParser: DocumentParser {
    func canParse(url: URL) -> Bool {
        url.pathExtension.lowercased() == "txt"
    }

    func parse(url: URL) async throws -> ImportedDocument {
        logger.info("Parsing TXT file: \(url.lastPathComponent)")

        guard canParse(url: url) else {
            throw ParsingError.unsupportedFormat
        }

        // Start accessing security-scoped resource (required for sandboxed apps)
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            logger.error("Failed to read file at: \(url.path)")
            throw ParsingError.invalidFile
        }

        guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ParsingError.emptyDocument
        }

        // Extract title from filename
        let title = url.deletingPathExtension().lastPathComponent

        // Try to detect chapters by common heading patterns
        let chapters = detectChapters(in: content)

        logger.info("Parsed TXT file: \(chapters.count) chapter(s) detected")

        return ImportedDocument(
            sourceURL: url,
            format: .txt,
            title: title,
            author: nil,
            chapters: chapters,
            startingPageIndex: nil
        )
    }

    private func detectChapters(in text: String) -> [ImportedChapter] {
        let lines = text.components(separatedBy: .newlines)

        // Patterns for chapter headings
        let chapterPatterns = [
            #"^Chapter\s+\d+"#,
            #"^CHAPTER\s+\d+"#,
            #"^Chapter\s+[IVXLCDM]+"#,
            #"^CHAPTER\s+[IVXLCDM]+"#,
            #"^\d+\.\s+"#,
            #"^Part\s+\d+"#,
            #"^PART\s+\d+"#
        ]

        var chapters: [ImportedChapter] = []
        var currentChapterTitle = "Chapter 1"
        var currentChapterText = ""
        var chapterNumber = 1

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Check if line matches chapter pattern
            var isChapterHeading = false
            for pattern in chapterPatterns {
                if let regex = try? NSRegularExpression(pattern: pattern),
                   regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) != nil {
                    isChapterHeading = true
                    break
                }
            }

            if isChapterHeading && !currentChapterText.isEmpty {
                // Save previous chapter
                chapters.append(ImportedChapter(
                    title: currentChapterTitle,
                    text: currentChapterText.trimmingCharacters(in: .whitespacesAndNewlines),
                    order: chapterNumber - 1
                ))

                // Start new chapter
                currentChapterTitle = trimmed.isEmpty ? "Chapter \(chapterNumber + 1)" : trimmed
                currentChapterText = ""
                chapterNumber += 1
            } else {
                currentChapterText += line + "\n"
            }
        }

        // Add final chapter
        if !currentChapterText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            chapters.append(ImportedChapter(
                title: currentChapterTitle,
                text: currentChapterText.trimmingCharacters(in: .whitespacesAndNewlines),
                order: chapterNumber - 1
            ))
        }

        // If no chapters detected, treat entire text as single chapter
        if chapters.isEmpty {
            chapters.append(ImportedChapter(
                title: "Full Text",
                text: text.trimmingCharacters(in: .whitespacesAndNewlines),
                order: 0
            ))
        }

        return chapters
    }
}
