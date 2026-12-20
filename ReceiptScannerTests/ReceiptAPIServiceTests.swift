//
//  ReceiptAPIServiceTests.swift
//  ReceiptScannerTests
//
//  Created by Ashish Kanani on 20/12/26.
//

import Foundation
import Testing
@testable import ReceiptScanner

@Suite("ReceiptAPIService & SSE Parsing", .serialized)
struct ReceiptAPIServiceTests {

    @Test("Maps HTTP 422, 502, 503, and invalidImage to friendly messages and retryability")
    func errorDescriptionsAndRetryability() {
        let mathGuardError = ReceiptAPIError.serverError(
            statusCode: 422,
            message: "Receipt line items exceed total"
        )
        #expect(mathGuardError.isRetryable == false)
        #expect(
            mathGuardError.errorDescription ==
            "Couldn't verify the receipt totals. Try retaking the photo with clearer lighting."
        )

        let schemaError = ReceiptAPIError.serverError(
            statusCode: 502,
            message: "Schema validation failed"
        )
        #expect(schemaError.isRetryable == true)
        #expect(
            schemaError.errorDescription ==
            "The AI returned an incomplete result. Please try scanning again."
        )

        let overloadError = ReceiptAPIError.serverError(
            statusCode: 503,
            message: "Service unavailable"
        )
        #expect(overloadError.isRetryable == true)
        #expect(
            overloadError.errorDescription ==
            "The scanning service is temporarily busy. Please try again in a moment."
        )

        #expect(ReceiptAPIError.invalidImage.isRetryable == false)
    }

    @Test("Parses sources, chunk, and done SSE events in order")
    func parsesValidSSEStream() async throws {
        let ssePayload = """
        event: sources
        data: {"sources":[]}

        event: chunk
        data: {"text":"You spent "}

        event: chunk
        data: {"text":"$30.69."}

        event: done
        data: {}

        """

        let service = makeService(statusCode: 200, body: ssePayload)
        var chunks: [String] = []
        var sawSources = false
        var sawDone = false

        for try await event in service.askReceiptsStream(question: "How much did I spend?") {
            switch event {
            case .sources:
                sawSources = true
            case .chunk(let text):
                chunks.append(text)
            case .done:
                sawDone = true
            }
        }

        #expect(sawSources == true)
        #expect(chunks.joined() == "You spent $30.69.")
        #expect(sawDone == true)
    }

    @Test("Ignores untagged data lines after event reset")
    func ignoresUntaggedDataAfterReset() async throws {
        let ssePayload = """
        event: chunk
        data: {"text":"Hello"}

        data: {"text":"ShouldBeIgnored"}

        event: done
        data: {}

        """

        let service = makeService(statusCode: 200, body: ssePayload)
        var chunks: [String] = []

        for try await event in service.askReceiptsStream(question: "Test reset") {
            if case .chunk(let text) = event {
                chunks.append(text)
            }
        }

        #expect(chunks == ["Hello"])
    }

    @Test("Throws ReceiptAPIError(502) when SSE emits an error event")
    func throwsOnSSEErrorEvent() async {
        let ssePayload = """
        event: error
        data: {"error":"Upstream model timeout"}

        """

        let service = makeService(statusCode: 200, body: ssePayload)

        await #expect(
            throws: ReceiptAPIError.serverError(
                statusCode: 502,
                message: "Upstream model timeout"
            )
        ) {
            for try await _ in service.askReceiptsStream(question: "Trigger error") {}
        }
    }

    @Test("Throws ReceiptAPIError(503) on non-2xx stream status")
    func throwsOnNon2xxStreamStatus() async {
        let service = makeService(statusCode: 503, body: "")

        await #expect(
            throws: ReceiptAPIError.serverError(
                statusCode: 503,
                message: "Stream request failed"
            )
        ) {
            for try await _ in service.askReceiptsStream(question: "Trigger 503") {}
        }
    }

    private func makeService(statusCode: Int, body: String) -> ReceiptAPIService {
        MockURLProtocol.responseStatusCode = statusCode
        MockURLProtocol.responseBody = Data(body.utf8)

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: config)

        return ReceiptAPIService(
            baseURL: URL(string: "https://mock.local/api/receipts")!,
            session: session
        )
    }
}

private final class MockURLProtocol: URLProtocol {
    static var responseStatusCode = 200
    static var responseBody = Data()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: Self.responseStatusCode,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "text/event-stream"]
        )!

        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.responseBody)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
