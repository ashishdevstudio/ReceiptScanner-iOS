//
//  MockReceiptService.swift
//  ReceiptScanner
//
//  Created by Ashish Kanani on 09/12/26.
//

import Foundation

struct MockReceiptService: ReceiptServiceProtocol {
    let outcome: Result<ProcessReceiptResponse, Error>
    var askOutcome: Result<AskReceiptsResponse, Error> = .success(.sample)
    var simulatedDelay: Duration = .zero

    func processReceipt(imageData: Data) async throws -> ProcessReceiptResponse {
        if simulatedDelay > .zero {
            try await Task.sleep(for: simulatedDelay)
        }
        return try outcome.get()
    }
    
    // Add inside MockReceiptService in Services/MockReceiptService.swift
    func askReceipts(question: String) async throws -> AskReceiptsResponse {
        if simulatedDelay > .zero {
            try await Task.sleep(for: simulatedDelay)
        }
        return try askOutcome.get()
    }
    
    func askReceiptsStream(question: String) -> AsyncThrowingStream<AskStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    let response = try await askReceipts(question: question)
                    continuation.yield(.sources(response.sources))

                    let words = response.answer.split(separator: " ")
                    for (index, word) in words.enumerated() {
                        try await Task.sleep(for: .milliseconds(35))
                        let piece = index == 0 ? String(word) : " \(word)"
                        continuation.yield(.chunk(piece))
                    }

                    continuation.yield(.done)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }
}

// Reusable sample fixtures for #Preview and @Test
extension ProcessReceiptResponse {
    nonisolated static let sample = ProcessReceiptResponse(
        receipt: Receipt(
            merchant: "East Repair Inc.",
            items: [
                ReceiptItem(name: "Front and rear brake cables", price: 100.00),
                ReceiptItem(name: "New set of pedal arms", price: 30.00),
                ReceiptItem(name: "Labor 3hrs", price: 15.00)
            ],
            total: 154.06
        ),
        summary: "I've logged the $154.06 expense from East Repair Inc. under transport. Your updated remaining transport budget is $95.94.",
        budgets: [
            "groceries": 350.00,
            "dining": 150.00,
            "transport": 95.94
        ]
    )
    
}
