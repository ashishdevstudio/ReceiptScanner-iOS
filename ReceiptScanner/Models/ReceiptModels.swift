//
//  ReceiptModels.swift
//  ReceiptScanner
//
//  Created by Ashish Kanani on 09/12/26.
//

import Foundation

nonisolated struct ProcessReceiptRequest: Encodable {
    let imageBase64: String
    let mimeType: String
}

nonisolated struct ReceiptItem: Codable, Identifiable, Equatable {
    var id: String { "\(name)-\(price)" }
    let name: String
    let price: Double
}

nonisolated struct Receipt: Codable, Equatable {
    let merchant: String
    let items: [ReceiptItem]
    let total: Double
}

nonisolated struct ProcessReceiptResponse: Decodable, Equatable {
    let receipt: Receipt
    let summary: String
    let budgets: [String: Double]
}

nonisolated struct APIErrorResponse: Decodable {
    let error: String
}


// Append to Models/ReceiptModels.swift

nonisolated struct AskReceiptsRequest: Codable, Sendable {
    let question: String
}

nonisolated struct ReceiptSource: Codable, Identifiable, Sendable {
    let id: String
    let merchant: String
    let total: Double
    let score: Double
}

nonisolated struct AskReceiptsResponse: Codable, Sendable {
    let answer: String
    let sources: [ReceiptSource]

    static let sample = AskReceiptsResponse(
        answer: "Based on your receipt [rec_01], you spent $154.06 at East Repair Inc. on front and rear brake cables and pedal arms.",
        sources: [
            ReceiptSource(
                id: "rec_01",
                merchant: "East Repair Inc.",
                total: 154.06,
                score: 0.7151
            )
        ]
    )
}

enum AskStreamEvent: Sendable {
    case sources([ReceiptSource])
    case chunk(String)
    case done
}

nonisolated struct AskStreamSourcesPayload: Decodable, Sendable {
    let sources: [ReceiptSource]
}

nonisolated struct AskStreamChunkPayload: Decodable, Sendable {
    let text: String
}

nonisolated struct AskStreamErrorPayload: Decodable, Sendable {
    let error: String
}
