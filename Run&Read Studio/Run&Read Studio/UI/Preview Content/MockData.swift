//
//  MockData.swift
//  Run&Read Studio
//
//  Mock data for SwiftUI previews
//

import Foundation

enum MockData {
    // MARK: - Books

    static let sampleBook1 = Book(
        id: BookId(),
        title: "The Great Gatsby",
        author: "F. Scott Fitzgerald",
        importedAt: Date().addingTimeInterval(-86400 * 7), // 7 days ago
        sourceFilePath: "/Users/test/Documents/gatsby.epub",
        chapters: sampleChapters,
        generationProfile: nil
    )

    static let sampleBook2 = Book(
        id: BookId(),
        title: "To Kill a Mockingbird",
        author: "Harper Lee",
        importedAt: Date().addingTimeInterval(-86400 * 3), // 3 days ago
        sourceFilePath: "/Users/test/Documents/mockingbird.pdf",
        chapters: [
            Chapter(
                id: ChapterId(),
                bookId: BookId(),
                title: "Chapter 1",
                order: 0,
                rawText: String(repeating: "Sample text. ", count: 500),
                normalizedText: nil
            )
        ],
        generationProfile: sampleGenerationProfile
    )

    static let sampleBook3 = Book(
        id: BookId(),
        title: "1984",
        author: "George Orwell",
        importedAt: Date().addingTimeInterval(-86400 * 14), // 14 days ago
        sourceFilePath: "/Users/test/Documents/1984.txt",
        chapters: [
            Chapter(
                id: ChapterId(),
                bookId: BookId(),
                title: "Part One",
                order: 0,
                rawText: String(repeating: "It was a bright cold day in April, and the clocks were striking thirteen. ", count: 100),
                normalizedText: nil
            )
        ],
        generationProfile: nil
    )

    static let sampleBooks = [sampleBook1, sampleBook2, sampleBook3]

    // MARK: - Chapters

    static let sampleChapters = [
        Chapter(
            id: ChapterId(),
            bookId: BookId(),
            title: "Chapter 1: The Party",
            order: 0,
            rawText: String(repeating: "In my younger and more vulnerable years my father gave me some advice that I've been turning over in my mind ever since. ", count: 50),
            normalizedText: nil
        ),
        Chapter(
            id: ChapterId(),
            bookId: BookId(),
            title: "Chapter 2: The Valley of Ashes",
            order: 1,
            rawText: String(repeating: "About half way between West Egg and New York the motor road hastily joins the railroad. ", count: 40),
            normalizedText: nil
        ),
        Chapter(
            id: ChapterId(),
            bookId: BookId(),
            title: "Chapter 3: Gatsby's Party",
            order: 2,
            rawText: String(repeating: "There was music from my neighbor's house through the summer nights. ", count: 45),
            normalizedText: nil
        )
    ]

    // MARK: - Generation Profile

    static let sampleGenerationProfile = GenerationProfile(
        providerId: "openai",
        voiceId: "alloy",
        voiceRate: 1.0,
        audioFormat: "mp3",
        settings: ["model": "tts-1"]
    )

    // MARK: - Imported Documents

    static let sampleImportedDocument = ImportedDocument(
        sourceURL: URL(fileURLWithPath: "/Users/test/Documents/sample.pdf"),
        format: .pdf,
        title: "Sample Book Title",
        author: "Sample Author",
        chapters: [
            ImportedChapter(
                title: "Table of Contents",
                text: "Chapter 1... 1\nChapter 2... 15\nChapter 3... 42",
                order: 0
            ),
            ImportedChapter(
                title: "Chapter 1: Introduction",
                text: String(repeating: "This is the introduction to our sample book. ", count: 20),
                order: 1
            ),
            ImportedChapter(
                title: "Chapter 2: Main Content",
                text: String(repeating: "Here we dive into the main content of the book. ", count: 30),
                order: 2
            )
        ],
        startingPageIndex: nil
    )
}
