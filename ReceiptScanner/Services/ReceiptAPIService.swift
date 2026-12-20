//
//  ReceiptAPIService.swift
//  ReceiptScanner
//
//  Created by Ashish Kanani on 09/12/26.
//


import Foundation
import UIKit

nonisolated enum ReceiptAPIError: LocalizedError, Equatable {
    case invalidImage
    case invalidResponse
    case serverError(statusCode: Int, message: String)

    var isRetryable: Bool {
        switch self {
        case .serverError(let code, _):
            return code == 408 || code == 429 || code >= 500
        case .invalidResponse:
            return true
        case .invalidImage:
            return false
        }
    }

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Could not convert selected image to JPEG."
        case .invalidResponse:
            return "Invalid response from backend server."
        case .serverError(let code, let message):
            switch code {
            case 422:
                return "Couldn't verify the receipt totals. Try retaking the photo with clearer lighting."
            case 502:
                return "The AI returned an incomplete result. Please try scanning again."
            case 503, 504:
                return "The scanning service is temporarily busy. Please try again in a moment."
            default:
                return "Server Error (\(code)): \(message)"
            }
        }
    }
}

nonisolated protocol ReceiptServiceProtocol: Sendable {
    func processReceipt(imageData: Data) async throws -> ProcessReceiptResponse
    func askReceipts(question: String) async throws -> AskReceiptsResponse
    func askReceiptsStream(question: String) -> AsyncThrowingStream<AskStreamEvent, Error>
}

nonisolated struct ReceiptAPIService: ReceiptServiceProtocol {
    private let baseURL: URL
    private let session: URLSession

    init(
        baseURL: URL = URL(string: "http://localhost:3000/api/receipts")!,
        session: URLSession = .shared
    ) {
        self.baseURL = baseURL
        self.session = session
    }

    func processReceipt(imageData: Data) async throws -> ProcessReceiptResponse {
        guard let uiImage = UIImage(data: imageData),
              let jpegData = uiImage.jpegData(compressionQuality: 0.8) else {
            throw ReceiptAPIError.invalidImage
        }

        let payload = ProcessReceiptRequest(
            imageBase64: jpegData.base64EncodedString(),
            mimeType: "image/jpeg"
        )

        // Covers backend retry + fallback window (~60s worst case)
        return try await post(path: "process", body: payload, timeoutInterval: 75)
    }

    func askReceipts(question: String) async throws -> AskReceiptsResponse {
        let payload = AskReceiptsRequest(question: question)
        return try await post(path: "ask", body: payload, timeoutInterval: 30)
    }

    // Shared JSON POST helper for all endpoints
    private func post<RequestBody: Encodable, ResponseBody: Decodable>(
        path: String,
        body: RequestBody,
        timeoutInterval: TimeInterval
    ) async throws -> ResponseBody {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = timeoutInterval
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ReceiptAPIError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let serverMessage = (try? JSONDecoder().decode(APIErrorResponse.self, from: data))?.error
                ?? "Server error (\(httpResponse.statusCode))"
            throw ReceiptAPIError.serverError(statusCode: httpResponse.statusCode, message: serverMessage)
        }

        return try JSONDecoder().decode(ResponseBody.self, from: data)
    }

    func askReceiptsStream(question: String) -> AsyncThrowingStream<AskStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let url = baseURL.appendingPathComponent("ask/stream")
                    var request = URLRequest(url: url)
                    request.httpMethod = "POST"
                    request.timeoutInterval = 45
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                    request.httpBody = try JSONEncoder().encode(AskReceiptsRequest(question: question))

                    let (bytes, response) = try await session.bytes(for: request)

                    guard let httpResponse = response as? HTTPURLResponse else {
                        throw ReceiptAPIError.invalidResponse
                    }
                    guard (200...299).contains(httpResponse.statusCode) else {
                        throw ReceiptAPIError.serverError(
                            statusCode: httpResponse.statusCode,
                            message: "Stream request failed"
                        )
                    }

                    let decoder = JSONDecoder()
                    var currentEvent = ""

                    for try await line in bytes.lines {
                        if Task.isCancelled { break }

                        if line.isEmpty {
                            currentEvent = ""
                        } else if line.hasPrefix("event:") {
                            currentEvent = line.dropFirst("event:".count).trimmingCharacters(in: .whitespaces)
                        } else if line.hasPrefix("data:") {
                            let rawData = line.dropFirst("data:".count).trimmingCharacters(in: .whitespaces)
                            defer { currentEvent = "" }
                            guard let jsonData = rawData.data(using: .utf8) else { continue }

                            switch currentEvent {
                            case "sources":
                                let payload = try decoder.decode(AskStreamSourcesPayload.self, from: jsonData)
                                continuation.yield(.sources(payload.sources))
                            case "chunk":
                                let payload = try decoder.decode(AskStreamChunkPayload.self, from: jsonData)
                                continuation.yield(.chunk(payload.text))
                            case "done":
                                continuation.yield(.done)
                                continuation.finish()
                                return
                            case "error":
                                let payload = try? decoder.decode(AskStreamErrorPayload.self, from: jsonData)
                                throw ReceiptAPIError.serverError(
                                    statusCode: 502,
                                    message: payload?.error ?? "Streaming error from server"
                                )
                            default:
                                break
                            }
                        }
                    }

                    continuation.finish()
                } catch {
                    if !Task.isCancelled {
                        continuation.finish(throwing: error)
                    } else {
                        continuation.finish()
                    }
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}
