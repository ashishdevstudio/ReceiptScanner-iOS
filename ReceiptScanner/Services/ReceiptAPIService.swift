//
//  ReceiptAPIService.swift
//  ReceiptScanner
//
//  Created by Ashish Kanani on 09/12/26.
//

import Foundation
import UIKit

nonisolated enum ReceiptAPIError: LocalizedError {
    case invalidImage
    case invalidResponse
    case serverError(statusCode: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Could not convert selected image to JPEG."
        case .invalidResponse:
            return "Invalid response from backend server."
        case .serverError(let code, let message):
            return "Server Error (\(code)): \(message)"
        }
    }
}

nonisolated protocol ReceiptServiceProtocol: Sendable {
    func processReceipt(imageData: Data) async throws -> ProcessReceiptResponse
    func askReceipts(question: String) async throws -> AskReceiptsResponse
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

        return try await post(path: "process", body: payload)
    }

    func askReceipts(question: String) async throws -> AskReceiptsResponse {
        let payload = AskReceiptsRequest(question: question)
        return try await post(path: "ask", body: payload)
    }

    // Shared JSON POST helper for all endpoints
    private func post<RequestBody: Encodable, ResponseBody: Decodable>(
        path: String,
        body: RequestBody
    ) async throws -> ResponseBody {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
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
}
