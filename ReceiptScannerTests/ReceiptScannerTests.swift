//
//  ReceiptScannerTests.swift
//  ReceiptScannerTests
//
//  Created by Ashish Kanani on 09/12/26.
//

import Foundation
import Testing
@testable import ReceiptScanner // Replace with your Xcode target's module name

@Suite("ReceiptScannerViewModel State Transitions")
@MainActor
struct ReceiptScannerViewModelTests {
    
    @Test("Starts in a clean idle state")
    func initialState() {
        let service = MockReceiptService(outcome: .success(.sample))
        let viewModel = ReceiptScannerViewModel(service: service)
        
        #expect(viewModel.isLoading == false)
        #expect(viewModel.result == nil)
        #expect(viewModel.errorMessage == nil)
    }
    
    @Test("Populates result and resets isLoading on successful scan")
    func processReceiptSuccess() async {
        let service = MockReceiptService(outcome: .success(.sample))
        let viewModel = ReceiptScannerViewModel(service: service)
        
        await viewModel.processImageData(Data([0x01, 0x02]))
        
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.result == .sample)
        #expect(viewModel.result?.receipt.merchant == "East Repair Inc.")
        #expect(viewModel.result?.budgets["transport"] == 95.94)
    }
    
    @Test("Captures localized error message when backend returns 422")
    func processReceiptServerError() async {
        let expectedError = ReceiptAPIError.serverError(
            statusCode: 422,
            message: "Receipt line items exceed total"
        )
        let service = MockReceiptService(outcome: .failure(expectedError))
        let viewModel = ReceiptScannerViewModel(service: service)
        
        await viewModel.processImageData(Data([0x01, 0x02]))
        
        #expect(viewModel.isLoading == false)
        #expect(viewModel.result == nil)
        #expect(viewModel.errorMessage == "Couldn't verify the receipt totals. Try retaking the photo with clearer lighting.")
    }
    
    @Test("Clears previous error when a subsequent retry succeeds")
    func retryClearsPreviousError() async {
        // 1. First attempt fails
        let failingService = MockReceiptService(
            outcome: .failure(ReceiptAPIError.invalidResponse)
        )
        let viewModel = ReceiptScannerViewModel(service: failingService)
        await viewModel.processImageData(Data([0x01]))
        #expect(viewModel.errorMessage != nil)
        
        // 2. Simulate user retrying after fixing issue (using a switchable mock)
        let switchableService = SwitchableMockService()
        let retryViewModel = ReceiptScannerViewModel(service: switchableService)
        
        await switchableService.setOutcome(.failure(ReceiptAPIError.invalidResponse))
        await retryViewModel.processImageData(Data([0x01]))
        #expect(retryViewModel.errorMessage != nil)
        
        await switchableService.setOutcome(.success(.sample))
        await retryViewModel.processImageData(Data([0x01]))
        
        #expect(retryViewModel.errorMessage == nil)
        #expect(retryViewModel.result == .sample)
    }
    
    @Test("Asking a valid question trims input and stores grounded answer + sources")
    func submitQuestionSuccess() async {
        let spyService = SwitchableMockService()
        let viewModel = ReceiptScannerViewModel(service: spyService)
        viewModel.questionText = "  How much on bicycle repairs?  "
        
        await viewModel.submitQuestion()
        
        let recordedQuestion = await spyService.lastAskedQuestion
        #expect(recordedQuestion == "How much on bicycle repairs?")
        #expect(viewModel.isAsking == false)
        #expect(viewModel.askErrorMessage == nil)
        #expect(viewModel.askResponse?.answer == AskReceiptsResponse.sample.answer)
        #expect(viewModel.askResponse?.sources.count == 1)
        #expect(viewModel.askResponse?.sources.first?.id == "rec_01")
    }
    
    @Test("Questions shorter than 3 non-whitespace characters fail locally without calling API")
    func submitQuestionShortInputGuard() async {
        let spyService = SwitchableMockService()
        let viewModel = ReceiptScannerViewModel(service: spyService)
        viewModel.questionText = "  hi  "
        
        await viewModel.submitQuestion()
        
        let recordedQuestion = await spyService.lastAskedQuestion
        #expect(recordedQuestion == nil)
        #expect(viewModel.isAsking == false)
        #expect(viewModel.askResponse == nil)
        #expect(viewModel.askErrorMessage == "Enter at least 3 characters.")
    }
    
    @Test("Server error on Q&A sets askErrorMessage and clears after successful retry")
    func submitQuestionServerErrorAndRetry() async {
        let switchableService = SwitchableMockService()
        await switchableService.setAskOutcome(
            .failure(ReceiptAPIError.serverError(statusCode: 500, message: "Internal server error"))
        )
        let viewModel = ReceiptScannerViewModel(service: switchableService)
        viewModel.questionText = "What did I buy at East Repair?"
        
        // First attempt fails
        await viewModel.submitQuestion()
        #expect(viewModel.isAsking == false)
        #expect(viewModel.askResponse == nil)
        #expect(viewModel.askErrorMessage == "Server Error (500): Internal server error")
        
        // Retry succeeds and clears previous error
        await switchableService.setAskOutcome(.success(.sample))
        await viewModel.submitQuestion()
        #expect(viewModel.isAsking == false)
        #expect(viewModel.askErrorMessage == nil)
        #expect(viewModel.askResponse?.sources.first?.merchant == "East Repair Inc.")
    }
    
    @Test("Preserves partial streamed text and surfaces error on mid-stream failure")
    func submitQuestionMidStreamFailure() async {
        let switchableService = SwitchableMockService()
        await switchableService.setStreamFailureAfterChunk(
            partialText: "You spent $154.06 ",
            error: ReceiptAPIError.serverError(statusCode: 502, message: "Stream interrupted")
        )
        let viewModel = ReceiptScannerViewModel(service: switchableService)
        viewModel.questionText = "Total bike cost?"
        
        await viewModel.submitQuestion()
        
        #expect(viewModel.isAsking == false)
        #expect(viewModel.askResponse?.answer == "You spent $154.06 ")
        #expect(viewModel.askResponse?.sources.count == 1)
        #expect(viewModel.askErrorMessage == "The AI returned an incomplete result. Please try scanning again.")
    }
    
    @Test("retryLastQuestion re-runs the saved question and clears partial text + error")
    func retryLastQuestionAfterMidStreamFailure() async {
        let switchableService = SwitchableMockService()
        await switchableService.setStreamFailureAfterChunk(
            partialText: "You spent $154.06 ",
            error: ReceiptAPIError.serverError(statusCode: 502, message: "Stream interrupted")
        )
        let viewModel = ReceiptScannerViewModel(service: switchableService)
        viewModel.questionText = "Total bike cost?"
        
        // First attempt breaks mid-stream
        await viewModel.submitQuestion()
        #expect(viewModel.lastSubmittedQuestion == "Total bike cost?")
        #expect(viewModel.askResponse?.answer == "You spent $154.06 ")
        #expect(viewModel.askErrorMessage == "The AI returned an incomplete result. Please try scanning again.")
        
        // Mutate the input to prove retryLastQuestion uses the saved question
        viewModel.questionText = "unsent draft"
        
        // Clear the stream failure so retry succeeds cleanly
        await switchableService.clearStreamFailure()
        await switchableService.setAskOutcome(.success(.sample))
        await viewModel.retryLastQuestion()
        
        let recordedQuestion = await switchableService.lastAskedQuestion
        #expect(recordedQuestion == "Total bike cost?")
        #expect(viewModel.questionText == "Total bike cost?")
        #expect(viewModel.isAsking == false)
        #expect(viewModel.askErrorMessage == nil)
        #expect(viewModel.askResponse?.answer == AskReceiptsResponse.sample.answer)
        #expect(viewModel.askResponse?.sources.first?.id == "rec_01")
    }
    
    @Test("retryLastQuestion is a no-op when no question was previously submitted")
    func retryLastQuestionNoOpWithoutHistory() async {
        let spyService = SwitchableMockService()
        let viewModel = ReceiptScannerViewModel(service: spyService)
        
        await viewModel.retryLastQuestion()
        
        let recordedQuestion = await spyService.lastAskedQuestion
        #expect(recordedQuestion == nil)
        #expect(viewModel.isAsking == false)
        #expect(viewModel.askResponse == nil)
        #expect(viewModel.askErrorMessage == nil)
    }
}

// Actor-isolated mock for tests that mutate outcomes across multiple calls
private actor SwitchableMockService: ReceiptServiceProtocol {
    private var outcome: Result<ProcessReceiptResponse, Error> = .success(.sample)
    private var askOutcome: Result<AskReceiptsResponse, Error> = .success(.sample)
    private(set) var lastAskedQuestion: String?
    private var streamFailure: (partialText: String, error: Error)?
    
    func setOutcome(_ newOutcome: Result<ProcessReceiptResponse, Error>) {
        outcome = newOutcome
    }
    
    func setAskOutcome(_ newOutcome: Result<AskReceiptsResponse, Error>) {
        askOutcome = newOutcome
    }
    
    func setStreamFailureAfterChunk(partialText: String, error: Error) {
        streamFailure = (partialText, error)
    }
    
    func processReceipt(imageData: Data) async throws -> ProcessReceiptResponse {
        try outcome.get()
    }
    
    func askReceipts(question: String) async throws -> AskReceiptsResponse {
        lastAskedQuestion = question
        return try askOutcome.get()
    }
    
    func clearStreamFailure() {
        streamFailure = nil
    }
    
    nonisolated func askReceiptsStream(question: String) -> AsyncThrowingStream<AskStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            Task {
                if let failure = await getStreamFailure(for: question) {
                    continuation.yield(.sources(AskReceiptsResponse.sample.sources))
                    continuation.yield(.chunk(failure.partialText))
                    continuation.finish(throwing: failure.error)
                    return
                }
                
                do {
                    let response = try await askReceipts(question: question)
                    continuation.yield(.sources(response.sources))
                    
                    let words = response.answer.split(separator: " ")
                    for (index, word) in words.enumerated() {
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
    
    private func getStreamFailure(for question: String) -> (partialText: String, error: Error)? {
        lastAskedQuestion = question
        return streamFailure
    }
}
