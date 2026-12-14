//
//  AskReceiptsSectionView.swift
//  ReceiptScanner
//
//  Created by Ashish Kanani on 14/12/26.
//

import SwiftUI

struct AskReceiptsSectionView: View {
    @Bindable var viewModel: ReceiptScannerViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ask About Receipts")
                .font(.headline)

            HStack(spacing: 8) {
                TextField("e.g., How much on bike repairs?", text: $viewModel.questionText)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.search)
                    .onSubmit {
                        Task { await viewModel.submitQuestion() }
                    }

                Button {
                    Task { await viewModel.submitQuestion() }
                } label: {
                    if viewModel.isAsking {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "paperplane.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isAsking || viewModel.questionText.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if let error = viewModel.askErrorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            if let result = viewModel.askResponse {
                VStack(alignment: .leading, spacing: 8) {
                    Text(result.answer)
                        .font(.subheadline)

                    if !result.sources.isEmpty {
                        Divider()
                        Text("Matched Sources")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ForEach(result.sources) { source in
                            HStack {
                                Text("[\(source.id)] \(source.merchant)")
                                    .font(.caption)
                                Spacer()
                                Text(source.total, format: .currency(code: "USD"))
                                    .font(.caption.monospacedDigit())
                                Text("(\(Int(source.score * 100))%)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(12)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }
}
