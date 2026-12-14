//
//  ReceiptScannerViewModel.swift
//  ReceiptScanner
//
//  Created by Ashish Kanani on 09/12/26.
//

import Foundation
import Observation
import PhotosUI
import SwiftUI

@Observable
@MainActor
final class ReceiptScannerViewModel {
    var selectedItem: PhotosPickerItem?
    private(set) var isLoading = false
    private(set) var result: ProcessReceiptResponse?
    private(set) var errorMessage: String?

    var questionText = ""
    private(set) var askResponse: AskReceiptsResponse?
    private(set) var isAsking = false
    private(set) var askErrorMessage: String?

    private let service: ReceiptServiceProtocol

    init(service: ReceiptServiceProtocol? = nil) {
        self.service = service ?? ReceiptAPIService()
    }

    func processSelectedPhoto() async {
        guard let selectedItem else { return }

        do {
            guard let imageData = try await selectedItem.loadTransferable(type: Data.self) else {
                errorMessage = ReceiptAPIError.invalidImage.localizedDescription
                return
            }
            await processImageData(imageData)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // Directly testable without needing a real PhotosPickerItem
    func processImageData(_ data: Data) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            result = try await service.processReceipt(imageData: data)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func submitQuestion() async {
        let trimmed = questionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else {
            askErrorMessage = "Enter at least 3 characters."
            return
        }

        isAsking = true
        askErrorMessage = nil
        defer { isAsking = false }

        do {
            askResponse = try await service.askReceipts(question: trimmed)
        } catch {
            askErrorMessage = error.localizedDescription
        }
    }
}
