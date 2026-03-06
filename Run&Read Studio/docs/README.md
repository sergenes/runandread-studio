# Run&Read Studio — Documentation Index

This folder contains the full development documentation for Run&Read Studio, from initial product specification through every milestone. It captures the real process used to design and build the app — including the original spec, milestone plans, implementation summaries, and even the prompts used to drive AI-assisted development.

---

## Why this documentation exists

Run&Read Studio was developed using an AI-assisted workflow where each milestone was planned, implemented, and summarized collaboratively with Claude (Anthropic). These docs preserve that process in full — they are valuable both as project documentation and as an example of how to structure a non-trivial SwiftUI app using AI assistance.

---

## Documents

### Product & Architecture

| File | Description |
|------|-------------|
| [`spec.md`](spec.md) | Initial product specification and architecture plan. Covers goals, domain model, provider abstraction, ingestion strategy, UI/UX design, and the full bounded context breakdown. Start here to understand the architecture. |
| [`milestones.md`](milestones.md) | Complete development roadmap with all milestones (M0–M6+) and their task lists. Shows what was planned vs. what was delivered. |

### Milestone Implementation Summaries

Each milestone summary documents what was built, key decisions made, known limitations, and what comes next.

| File | Milestone | Description |
|------|-----------|-------------|
| [`milestone_0_summary.md`](milestone_0_summary.md) | M0: Foundations | Domain model, persistence layer, provider abstraction, Keychain/UserDefaults wrappers, logging |
| [`milestone_1_summary.md`](milestone_1_summary.md) | M1: Import & Library | EPUB/PDF/TXT import, Library UI, starting point selection |
| [`milestone_2_summary.md`](milestone_2_summary.md) | M2: TTS & Sampling | Apple TTS as free default, OpenAI and ElevenLabs integration, sample generation, cost estimation |
| [`milestone_3_summary.md`](milestone_3_summary.md) | M3: Generation Pipeline | Resumable synthesis, page-based architecture, real-time progress UI, error handling |
| [`milestone_3_5_summary.md`](milestone_3_5_summary.md) | M3.5: UI Polish & Resume Fix | Audio generation indicators, page-level playback, resume bug fix |
| [`milestone_4_summary.md`](milestone_4_summary.md) | M4: Playback & Export | In-app audio player, stitching service, MP3/M4A/RANDR export |
| [`milestone_5_summary.md`](milestone_5_summary.md) | M5: Quality & Hardening | Progress bar fixes, storage display, delete audio, VoiceOver basics, error messages |
| [`feat_5_1_summary.md`](feat_5_1_summary.md) | Feat 5.1: Clipboard Import | Import text directly from the macOS clipboard |

### Task & Feature Plans

These documents capture planning artifacts for individual features or refactoring efforts.

| File | Description |
|------|-------------|
| [`task_3_6_delete_feature_plan.md`](task_3_6_delete_feature_plan.md) | Design plan for the book delete feature (with confirmation dialog, active-job protection). Includes implementation summary. |
| [`m4_1_refactoring.md`](m4_1_refactoring.md) | Plan for migrating from Combine to Swift Concurrency (async/await + Observation framework). |
| [`testing_scenarios_m3.md`](testing_scenarios_m3.md) | Manual testing scenarios and acceptance criteria for Milestone 3 generation pipeline. |

### Bug Fixes

| File | Description |
|------|-------------|
| [`bug_feb25.md`](bug_feb25.md) | Root cause analysis and fix for cloud TTS export failure (segment file format/extension mismatch). |

### App Store & Release

| File | Description |
|------|-------------|
| [`appstore.md`](appstore.md) | App Store listing copy: app name, subtitle, promotional text, description, keywords. |
| [`release.md`](release.md) | Release process: archive, submit for review, and tag the release in git. |

### Development Process

| File | Description |
|------|-------------|
| [`prompts.md`](prompts.md) | The actual prompts used to drive AI-assisted development for each milestone. Valuable reference for developers who want to adopt a similar workflow. |

---

## Development Timeline

```
M0  Foundations & Domain Model
 |
M1  Import & Library Management
 |
M2  TTS Integration & Sampling          <- Apple TTS as free default added here
 |
M3  Full Generation Pipeline            <- Core audiobook generation
 |
M3.5 UI Polish & Resume Fix
 |
Task 3.6 Book Delete Feature
 |
M4  Playback & Export                   <- In-app player + RANDR export
 |
M4.1 (Planned) Combine → Swift Concurrency refactor
 |
M5  Quality, Hardening & Polish
 |
Feat 5.1 Clipboard Import
 |
M5.2 Additional Features (in progress)
 |
M6  (Planned) Local open-source TTS models (MLX, Kokoro-82M)
```

---

## Architecture at a Glance

The project follows **Domain-Driven Design (DDD)** with a **"Functional Core, Imperative Shell"** approach:

```
Run&Read Studio/
├── Domain/
│   ├── Entities/         Book, Page, SynthesisJob, SynthesisSegment, AudioAsset...
│   ├── ValueObjects/     BookId, JobStatus, SegmentStatus, Estimate...
│   ├── Protocols/        TTSProviderAdapter, LocalProviderAdapter, DocumentParser
│   └── Services/         GenerationPipeline, EstimationService, AudioStitchingService...
├── Infrastructure/
│   ├── Persistence/      FileSystemManager, BookRepository, SynthesisJobRepository...
│   ├── Providers/        AppleTTSProvider, OpenAIProvider, ElevenLabsProvider...
│   ├── Parsers/          EPUBParser, PDFParser, TXTParser
│   └── Security/         KeychainManager
└── UI/
    ├── ViewModels/        LibraryViewModel, GenerationProgressViewModel, PlayerViewModel...
    ├── Views/             LibraryView, BookDetailView, GenerationProgressView, PlayerView...
    └── Components/        BookCard, ActionButton, AudioPlayerView, SegmentStatusRow...
```

**Key design decisions:**
- No SwiftData or Core Data — file-based JSON persistence throughout
- Apple TTS (AVSpeechSynthesizer) as the free, offline default provider
- Resumable generation: every segment state is persisted; resume = re-enqueue pending/failed only
- Page-based abstraction (not chapters) for consistent behavior across EPUB, PDF, and TXT
- RANDR export format: ZIP archive with `audio.mp3` + `book.json` manifest (timestamps in ms)
