# AI Receipt Tracker — SwiftUI iOS Client

A native **SwiftUI** iOS client built with **Swift 6 concurrency**, **`@Observable` MVVM**, real-time **SSE streaming**, and **Swift Testing**. Users pick receipt photos via `PhotosPicker`, view extracted line items and updated category budgets, and ask natural-language questions with live token-by-token responses and source citations.

> **Companion Backend:** [gemini-ts-foundations](https://github.com/ashishdevstudio/gemini-ts-foundations) (TypeScript, Hono, Gemini Vision, RAG & SSE API)

## Demo

<p align="center">
  <img src="docs/demo.gif" alt="AI Receipt Tracker iOS Demo" width="320" />
</p>

---

## Architecture & Highlights

- **Strict Swift Concurrency:** Built with `@MainActor` ViewModels, `Sendable` service protocols (`ReceiptServiceProtocol`), and actor-isolated test doubles (`SwitchableMockService`).
- **Real-Time SSE Streaming:** Uses `URLSession.bytes` wrapped in `AsyncThrowingStream` to consume `sources`, incremental `chunk` tokens, and `done` events from `POST /api/receipts/ask/stream`.
- **Resilient Error & Retry UX:**
  - Keeps partial streamed answers and matched source badges visible if a stream drops mid-response.
  - Shows an inline warning banner with a **Retry** button (`retryLastQuestion()`) directly beneath the partial text; double-submit guards prevent duplicate streams.
  - Resets `PhotosPickerItem` after each attempt so re-picking the exact same receipt photo after recovering from a network error works immediately.
- **Modern SwiftUI State Management:** Uses Observation (`@Observable`, `@State`, `@Bindable`) and native `PhotosPicker` image transfer (`loadTransferable(type: Data.self)`).
- **Dependency-Injected Networking:** `ReceiptAPIService` encapsulates JPEG compression, generic JSON `POST` encoding/decoding, SSE parsing, and structured `LocalizedError` mapping (`ReceiptAPIError`).
- **Offline Unit Test Suite:** **10 unit tests** written with the **Swift Testing** framework (`@Suite`, `@Test`, `#expect`) covering photo processing, input validation guards, mid-stream failure preservation, and retry behavior without network calls.

---

## Project Structure

```text
ReceiptScanner/
├── Models/
│   └── ReceiptModels.swift               # Codable DTOs, AskStreamEvent & sample fixtures
├── Services/
│   ├── ReceiptAPIService.swift           # URLSession / URLSession.bytes SSE client & protocol
│   └── MockReceiptService.swift          # Deterministic mock for SwiftUI #Preview
├── ViewModels/
│   └── ReceiptScannerViewModel.swift     # @Observable @MainActor state, streaming & retry actions
├── Views/
│   ├── ReceiptScannerView.swift          # Main screen: PhotosPicker, line items & budgets
│   └── AskReceiptsSectionView.swift      # Embedded RAG Q&A card, live stream, sources & Retry UX
└── ReceiptScannerTests/
    └── ReceiptScannerViewModelTests.swift # 10 Swift Testing cases with actor-isolated spies
```

---

## Known Limits

- **Simulator / localhost target:** Connects to `http://localhost:3000` by default; running on a physical device requires pointing `ReceiptAPIService` to your Mac's LAN IP or a deployed backend.
- **No authentication or local cache:** Receipts and Q&A depend on the running backend with no sign-in flow or offline SwiftData storage.
- **Single-turn Q&A:** Submitting a new question replaces the previous answer and source list rather than keeping a chat thread.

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

Press **Cmd + U** in Xcode to execute all 10 Swift Testing cases offline.
