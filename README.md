# AI Receipt Tracker — SwiftUI iOS Client

A native **SwiftUI** iOS client built with **Swift 6 concurrency**, **`@Observable` MVVM**, and **Swift Testing**. Users pick receipt photos via `PhotosPicker`, view extracted line items and updated category budgets, and ask natural-language questions against their indexed receipt history.

> **Companion Backend:** [gemini-ts-foundations](https://github.com/ashishdevstudio/gemini-ts-foundations) (TypeScript, Hono, Gemini Vision & RAG API)

---

## Architecture & Highlights

- **Strict Swift Concurrency:** Built with `@MainActor` ViewModels, `Sendable` service protocols (`ReceiptServiceProtocol`), and actor-isolated test doubles (`SwitchableMockService`).
- **Modern SwiftUI State Management:** Uses Observation (`@Observable`, `@State`, `@Bindable`) and native `PhotosPicker` image transfer (`loadTransferable(type: Data.self)`).
- **Dependency-Injected Networking:** `ReceiptAPIService` encapsulates JPEG compression, generic JSON `POST` encoding/decoding, and structured `LocalizedError` mapping (`ReceiptAPIError`).
- **Offline Unit Test Suite:** 7 unit tests written with the **Swift Testing** framework (`@Suite`, `@Test`, `#expect`) covering photo processing, input validation guards, and server error recovery without network calls.

---

## Project Structure

```text
ReceiptScanner/
├── Models/
│   └── ReceiptModels.swift               # Codable request/response DTOs & sample fixtures
├── Services/
│   ├── ReceiptAPIService.swift           # URLSession client & ReceiptServiceProtocol
│   └── MockReceiptService.swift          # Deterministic mock for SwiftUI #Preview
├── ViewModels/
│   └── ReceiptScannerViewModel.swift     # @Observable @MainActor state & async actions
├── Views/
│   ├── ReceiptScannerView.swift          # Main screen: PhotosPicker, line items & budgets
│   └── AskReceiptsSectionView.swift      # Embedded RAG Q&A search card with source badges
└── ReceiptScannerTests/
    └── ReceiptScannerViewModelTests.swift # 7 Swift Testing cases with actor-isolated spies
```

---

## Getting Started

### Prerequisites

- **Xcode 16+** (iOS 17+ Simulator)
- Running instance of [gemini-ts-foundations](https://github.com/ashishdevstudio/gemini-ts-foundations) on `http://localhost:3000`

### Run in Simulator

1. Start the TypeScript backend server (`npx tsx src/server.ts` in `gemini-ts-foundations`).
2. Open `ReceiptScanner.xcodeproj` in Xcode.
3. Select an iOS Simulator target and press **Cmd + R**.

### Run Unit Tests

Press **Cmd + U** in Xcode to execute all 7 Swift Testing cases offline.
