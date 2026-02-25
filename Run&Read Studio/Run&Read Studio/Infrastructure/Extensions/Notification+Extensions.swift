//
//  Notification+Extensions.swift
//  Run&Read Studio
//
//  Notification names for app-wide events
//

import Foundation

extension Notification.Name {
    /// Posted when a book's audio generation status changes
    static let bookAudioUpdated = Notification.Name("bookAudioUpdated")
}
