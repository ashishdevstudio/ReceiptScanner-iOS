# AI Receipt Tracker — SwiftUI iOS Client

A native **SwiftUI** iOS client built with **Swift 6 concurrency**, **`@Observable` MVVM**, real-time **SSE streaming**, and **Swift Testing**. Users pick receipt photos via `PhotosPicker`, view extracted line items and updated category budgets, and ask natural-language questions with live token-by-token responses and source citations.

> **Companion Backend:** [gemini-ts-foundations](https://github.com/ashishdevstudio/gemini-ts-foundations) (TypeScript, Hono, Gemini Vision, RAG & SSE API)

---

## Demo

<p align="center">
  <img src="docs/demo.gif" alt="AI Receipt Tracker iOS Demo" width="320" />
</p>

---

## Backend Benchmarks & UX Context

Metrics from the companion [gemini-ts-foundations](https://github.com/ashishdevstudio/gemini-ts-foundations#benchmarks) eval suite (`gemini-3.5-flash-lite` primary):

- **Accuracy:** **93.3%** dev (`n = 15`) · **85.7%** frozen held-out (`n = 7`) at **~$0.00013–$0.00014/scan**
- **Client resilience:** Typical scans finish in ~2–5s with occasional ~10–15s retry spikes, so `ReceiptAPIService` uses `75s` / `30s` / `45s` timeouts (`process` / `ask` / `ask/stream`) and maps backend guardrails (`422`, `502`, `503`) to clear retryable states.

---

## Architecture & Highlights

- **Strict Swift Concurrency:** Built with `@MainActor` ViewModels, `Sendable` service protocols (`ReceiptServiceProtocol`), and actor-isolated test doubles (`SwitchableMockService`).
- **Real-Time SSE Streaming:** Uses `URLSession.bytes` wrapped in `AsyncThrowingStream` to consume `sources`, incremental `chunk` tokens, and `done` events from `POST /api/receipts/ask/stream`.
- **Resilient Error & Retry UX:**
  - Keeps partial streamed answers and matched source badges visible if a stream drops mid-response.
  - Shows an inline warning banner with a **Retry** button (`retryLastQuestion()`) directly beneath the partial text; double-submit guards prevent duplicate streams.
  - Resets `PhotosPickerItem` after each attempt so re-picking the exact same receipt photo after recovering from a network error works immediately.
- **Modern SwiftUI State Management:** Uses Observation (`@Observable`, `@State`, `@Bindable`) and native `PhotosPicker` image transfer (`loadTransferable(type: Data.self)`).
- **Dependency-Injected Networking:** `ReceiptAPIService` encapsulates JPEG compression, generic JSON `POST` encoding/decoding, explicit request timeouts, SSE frame-reset parsing, and guardrail-aware `LocalizedError` mapping (`ReceiptAPIError` with `isRetryable` and friendly copy for `422`, `502`, `503`/`504`).
- **Offline Unit Test Suite:** **15 unit tests** written with the **Swift Testing** framework (`@Suite`, `@Test`, `#expect`)—10 ViewModel state-transition tests and 5 `ReceiptAPIService` / SSE parsing tests—using actor-isolated spies and a mocked `URLProtocol` with no network calls.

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
    ├── ReceiptScannerTests.swift          # 10 ViewModel tests with actor-isolated spies
    └── ReceiptAPIServiceTests.swift       # 5 Swift Testing cases for ReceiptAPIError & SSE parsing
```

---

## Backend Benchmarks & Latency

Powered by [gemini-ts-foundations](https://github.com/ashishdevstudio/gemini-ts-foundations) (`gemini-3.5-flash-lite` primary, `gemini-3.5-flash` fallback):

- **Dev set (`n = 15`):** **93.3%** composite accuracy (14/15), **~$0.000131/scan** (~$0.13 / 1k scans)
- **Held-out set (`n = 7`, frozen):** **85.7%** composite accuracy (6/7), **$0.000139/scan** (~$0.14 / 1k scans)
- **UX note:** Scans typically complete in ~2–5s, with occasional ~10–15s spikes during retries/fallbacks. Client request timeouts are set to **75s** for `process` (covering backend retry + fallback), **30s** for `ask`, and **45s** for `ask/stream` so requests aren't canceled mid-retry.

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

Press **Cmd + U** in Xcode to execute all 15 Swift Testing cases offline.
