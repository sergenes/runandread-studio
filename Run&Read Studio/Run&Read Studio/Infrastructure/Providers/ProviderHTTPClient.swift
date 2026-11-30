//
//  ProviderHTTPClient.swift
//  Run&Read Studio
//
//  Shared request handling for cloud TTS providers
//

import Foundation
import OSLog

/// Sends cloud TTS requests and turns HTTP failures into `ProviderError`
enum ProviderHTTPClient {
    /// Long inputs are synthesized before the first byte arrives, so the
    /// default 60 second timeout is too short for a full-size segment.
    static let requestTimeout: TimeInterval = 300

    static func send(_ request: URLRequest, providerName: String) async throws -> Data {
        var request = request
        request.timeoutInterval = requestTimeout

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ProviderError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let message = errorMessage(from: data)
            let retryAfter = httpResponse.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init)
            Logger.tts.error("\(providerName) API error \(httpResponse.statusCode): \(message ?? "no details")")
            throw ProviderError.apiError(
                statusCode: httpResponse.statusCode,
                message: message,
                retryAfter: retryAfter
            )
        }

        return data
    }

    /// Extracts the human readable message from the error bodies used by
    /// OpenAI (`error.message`), ElevenLabs (`detail.message`) and Deepgram (`err_msg`).
    static func errorMessage(from data: Data) -> String? {
        guard !data.isEmpty else { return nil }

        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            for key in ["error", "detail"] {
                if let nested = object[key] as? [String: Any], let message = nested["message"] as? String {
                    return message
                }
                if let message = object[key] as? String {
                    return message
                }
            }
            for key in ["err_msg", "message"] {
                if let message = object[key] as? String {
                    return message
                }
            }
        }

        guard let text = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        return String(text.prefix(200))
    }
}

// MARK: - Errors

enum ProviderError: LocalizedError {
    case noAPIKey
    case invalidResponse
    case apiError(statusCode: Int, message: String? = nil, retryAfter: TimeInterval? = nil)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .noAPIKey:
            return "No API key configured for this provider"
        case .invalidResponse:
            return "Invalid response from provider"
        case .apiError(let code, let message, _):
            let summary: String
            switch code {
            case 401, 403:
                summary = "The provider rejected the API key (status: \(code))"
            case 429:
                summary = "Provider rate limit or quota reached (status: 429)"
            default:
                summary = "Provider API error (status: \(code))"
            }
            if let message, !message.isEmpty {
                return "\(summary): \(message)"
            }
            return summary
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        }
    }
}
