//
//  ReceiptScannerView.swift
//  ReceiptScanner
//
//  Created by Ashish Kanani on 09/12/26.
//

import PhotosUI
import SwiftUI

struct ReceiptScannerView: View {
    @State private var viewModel: ReceiptScannerViewModel

    @MainActor
    init(viewModel: ReceiptScannerViewModel? = nil) {
        _viewModel = State(initialValue: viewModel ?? ReceiptScannerViewModel())
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PhotosPicker(selection: $viewModel.selectedItem, matching: .images) {
                        Label("Select Receipt Photo", systemImage: "doc.text.viewfinder")
                            .font(.headline)
                    }
                    .disabled(viewModel.isLoading)
                }

                // 1. Mount the Q&A subview without double card borders
                Section {
                    AskReceiptsSectionView(viewModel: viewModel)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                if viewModel.isLoading {
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Scanning receipt & updating budget...")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let errorMessage = viewModel.errorMessage {
                    Section("Error") {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }

                if let result = viewModel.result {
                    Section("AI Agent Summary") {
                        Text(result.summary)
                            .font(.subheadline)
                    }

                    Section("Extracted Receipt — \(result.receipt.merchant)") {
                        ForEach(result.receipt.items) { item in
                            HStack {
                                Text(item.name)
                                Spacer()
                                Text(item.price, format: .currency(code: "USD"))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        HStack {
                            Text("Total")
                                .bold()
                            Spacer()
                            Text(result.receipt.total, format: .currency(code: "USD"))
                                .bold()
                        }
                    }

                    Section("Updated Monthly Budgets") {
                        ForEach(result.budgets.keys.sorted(), id: \.self) { category in
                            HStack {
                                Text(category.capitalized)
                                Spacer()
                                Text(result.budgets[category] ?? 0, format: .currency(code: "USD"))
                                    .monospacedDigit()
                            }
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("AI Receipt Tracker")
            .onChange(of: viewModel.selectedItem) { _, _ in
                Task { await viewModel.processSelectedPhoto() }
            }
        }
    }
}
