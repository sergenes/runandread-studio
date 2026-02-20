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
        pages: samplePages,
        generationProfile: nil
    )

    static let sampleBook2 = Book(
        id: BookId(),
        title: "To Kill a Mockingbird",
        author: "Harper Lee",
        importedAt: Date().addingTimeInterval(-86400 * 3), // 3 days ago
        sourceFilePath: "/Users/test/Documents/mockingbird.pdf",
        pages: [
            Page(
                id: PageId(),
                bookId: BookId(),
                pageNumber: 1,
                text: String(repeating: "Sample text. ", count: 500),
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
        pages: [
            Page(
                id: PageId(),
                bookId: BookId(),
                pageNumber: 1,
                text: String(repeating: "It was a bright cold day in April, and the clocks were striking thirteen. ", count: 100),
                normalizedText: nil
            )
        ],
        generationProfile: nil
    )

    static let sampleBooks = [sampleBook1, sampleBook2, sampleBook3]

    // MARK: - Pages

    static let samplePages = [
        Page(
            id: PageId(),
            bookId: BookId(),
            pageNumber: 1,
            text: String(repeating: "In my younger and more vulnerable years my father gave me some advice that I've been turning over in my mind ever since. ", count: 20),
            normalizedText: nil
        ),
        Page(
            id: PageId(),
            bookId: BookId(),
            pageNumber: 2,
            text: String(repeating: "About half way between West Egg and New York the motor road hastily joins the railroad. ", count: 20),
            normalizedText: nil
        ),
        Page(
            id: PageId(),
            bookId: BookId(),
            pageNumber: 3,
            text: String(repeating: "There was music from my neighbor's house through the summer nights. ", count: 20),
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
        fullText: String(repeating: "This is sample text for our imported document. ", count: 100),
        startingCharacterIndex: nil
    )
}
