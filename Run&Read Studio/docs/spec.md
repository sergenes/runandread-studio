# Run&Read Studio — Product & Architecture Specification

> **Note:** This is the original specification document written before development began. It served as the primary context document provided to Claude (AI) for each milestone. Not every section was implemented exactly as written — see the milestone summary documents for what was actually built and any deviations made.

**Goal:** a macOS SwiftUI app (MVVM + Swift Concurrency) that lets users import `EPUB`, `PDF`, or `TXT` and create audiobooks using **built-in local TTS** (Apple's AVSpeechSynthesizer - free, offline, no API keys required) as the default option, with optional premium cloud providers (OpenAI, ElevenLabs, etc.) for higher quality. Includes sampling, cost/time estimation, resumable generation, playback, and export (`mp3` + `randr`).

Non-goals (v1): editing text like a full ebook editor, full DAW features, cloud sync/multi-device, social sharing, advanced local models (MLX-Audio reserved for v2).

---

## 1) Guiding Principles

### Domain-Driven Design (DDD)
- Use a clear ubiquitous language: *Book, Chapter, Segment, Voice, Provider, Job, Export*.
- Keep domain logic provider-agnostic; providers are adapters.
- Treat audiobook generation as a long-running, resumable *workflow* with explicit state.

### Functional/“Functional Core, Imperative Shell”
- Pure transformations where possible:
  - parsing → canonical text model
  - text normalization → segments
  - estimation → deterministic math
- Side effects at the edges:
  - file I/O, network calls, audio encoding, persistence
- Domain services return immutable “results” + next actions; app layer orchestrates.

---

## 2) Product Scope (v1)

### Key user stories
1) Import a book (EPUB/PDF/TXT) → see it in Library with metadata.
2) Allow the user to choose the starting point within the book
   (Ebooks and PDFs often begin with sections that don't need to be read aloud by text-to-speech, such as the table of contents, title page, copyright notice, dedication, etc.)
3) **Use built-in Apple TTS immediately (free, no setup)** or optionally configure premium cloud providers.
4) Choose TTS provider + voice + settings.
5) Generate a short sample (e.g., 30–60s) → play it.
6) See estimate for total duration and processing time (**cost shown only for paid providers**).
7) Start generation → see progress and per-chapter/segment status.
8) Pause and resume later *from the exact position*.
9) When done, play the audiobook in-app.
10) Export to `mp3` and `randr` (app-native bundle).
11) Configure provider API keys for premium providers (persist securely).

---

## 3) System Overview (Architecture)

### Layers
- **UI (SwiftUI)**: screens, navigation, accessibility, user interaction.
- **Presentation (MVVM + Swift Concurrency)**: ViewModels, state, bindings, UI-friendly models.
- **Application Layer**: use cases / orchestration (import, sample, estimate, generate, pause/resume, export).
- **Domain Layer (DDD)**: entities/value objects, domain services, policies/state machines.
- **Infrastructure**: persistence, file storage, TTS provider adapters, audio encoding, telemetry/logging.

### Concurrency model
- Use structured concurrency (`async/await`) end-to-end for operations and orchestration.
- Use Observation (`@Observable`) for UI-facing state; keep UI mutations on `@MainActor`.
- Model progress/events as `AsyncSequence` (e.g., `AsyncStream`) and task cancellation (pause/resume/cancel).

---

## 4) Bounded Contexts (DDD)

### A) Library Context
Purpose: manage imported books, metadata, and user library state.
- Entities: `Book`, `SourceDocument`, `CoverArt`
- Value Objects: `BookId`, `Title`, `Author`, `ImportDate`
- Services: `LibraryIndexingService` (optional, v1 minimal)

### B) Ingestion Context
Purpose: import file → extract text → canonical structure.
- Entities: `ParsedBook`, `Chapter`
- Value Objects: `ChapterId`, `ChapterTitle`, `ChapterOrder`
- Policies:
  - text extraction strategy (EPUB vs PDF vs TXT)
  - chapter splitting rules (EPUB toc, PDF heuristics, TXT heuristics)

### C) TTS / Synthesis Context
Purpose: turn text segments into audio segments via provider.
- Entities: `SynthesisJob`, `SynthesisSegment`, `VoiceSelection`
- Value Objects:
  - `ProviderId`, `VoiceId`, `AudioFormat`, `SampleSpec`, `RateLimitPolicy`
  - `SegmentText`, `TokenCount`, `CharCount`, `EstimatedSeconds`
- Domain Services:
  - `TextNormalizationService` (quotes, hyphenation, whitespace, reading rules)
  - `SegmentationService` (max length, sentence boundaries, per-provider limits)
  - `EstimationService` (duration + cost + time)
  - `ResumptionPolicy` (what constitutes “done”, retry rules)

### D) Playback Context
Purpose: play generated audio as a book experience.
- Entities: `PlaybackSession`, `Bookmark`
- Value Objects: `PlaybackPosition` (book/chapter/segment/time)

### E) Settings & Credentials Context
Purpose: provider selection, API keys, preferences.
- Entities: `ProviderConfiguration`
- Value Objects: `APIKeyRef` (opaque keychain handle), `DefaultProvider`

### F) Export Context
Purpose: produce `mp3` and `randr` deliverables.
- Entities: `ExportJob`, `ExportArtifact`
- Value Objects: `ExportFormat`, `OutputPath`

---

## 5) Core Domain Model (v1)

### Entities (suggested)
- `Book`
  - `id`, `title`, `author?`, `importedAt`, `source`, `chapters[]`
  - `generationProfile` (selected provider/voice/settings)
- `Chapter`
  - `id`, `bookId`, `title`, `order`, `rawText`, `normalizedText`
- `SynthesisJob`
  - `id`, `bookId`, `createdAt`, `status`, `provider`, `voice`, `settings`
  - `segments[]`, `progress`, `costEstimate`, `timeEstimate`
- `SynthesisSegment`
  - `id`, `jobId`, `chapterId`, `order`, `text`, `status`
  - `audioAssetRef?`, `attemptCount`, `providerRequestId?`
- `AudioAsset`
  - file reference, duration, codec, checksum
- `ExportJob`
  - `id`, `bookId`, `format`, `status`, `artifactRef?`

### Value objects (suggested)
- `JobStatus`: `draft | ready | running | paused | completed | failed | canceled`
- `SegmentStatus`: `pending | synthesizing | done | failed | skipped`
- `ProviderPricingModel` (per-character, per-token, per-minute; provider-specific)
- `Estimate`: `expectedDuration`, `expectedCost`, `expectedWallTimeRange`

### State machine (Job)
```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> ready: hasText + providerConfigured
  ready --> running: start
  running --> paused: pause
  paused --> running: resume
  running --> completed: allSegmentsDone
  running --> failed: unrecoverableError
  paused --> failed: abortWithError
  failed --> ready: adjustSettings/retry
  completed --> [*]
```

### Resumability strategy (must-have)
- Persist `SynthesisJob` and every `SynthesisSegment` state.
- Each segment produces a stable `AudioAsset` file named deterministically (jobId/segmentId).
- Resume = scan segments, enqueue only `pending/failed` according to retry policy.
- Keep a “last successful position” for UI and for fast restart.

---

## 6) Provider Abstraction (TTS)

### Dual Provider Architecture

**Local Providers** (Free, Offline, Default)
- **Apple TTS (AVSpeechSynthesizer)** - v1 default, built-in, no setup required
- **Future local models** (v2+): MLX-Audio, other open-source engines
- **Protocol**: `LocalProviderAdapter` for offline synthesis
- **No API keys**: Immediately available to all users
- **Audio format**: `.m4a` (AAC) for storage efficiency

**Cloud Providers** (Premium, Optional)
- **OpenAI TTS**, **ElevenLabs**, **Deepgram**, etc.

```bash
# OpenAI TTS
curl https://api.openai.com/v1/audio/speech \
  -H "Authorization: Bearer $OPENAI_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gpt-4o-mini-tts",
    "input": "Today is a wonderful day to build something people love!",
    "voice": "coral",
    "instructions": "Speak in a cheerful and positive tone."
  }' \
  --output speech.mp3

# ElevenLabs TTS
curl -X POST "https://api.elevenlabs.io/v1/text-to-speech/VOICE_ID?output_format=mp3_44100_128" \
  -H "xi-api-key: $ELEVENLABS_API_KEY" \
  -H "Content-Type: application/json" \
  -H "Accept: audio/mpeg" \
  -d '{
    "text": "Hello! This is a test of ElevenLabs text-to-speech API.",
    "model_id": "eleven_v3"
  }' \
  --output output.mp3
```

- **Protocol**: `TTSProviderAdapter` (existing)
- **Requires API keys**: User-provided, stored securely in Keychain
- **Higher quality**: Premium voices and features

### Provider adapter contract (conceptual)

**LocalProviderAdapter** (new for v1):
- Capabilities:
  - max text length (typically unlimited for local)
  - supported formats (`.m4a` default)
  - system voices (enhanced/premium quality filter)
  - pitch/rate/volume controls
- Operations:
  - `synthesize(text, voice, settings)` -> audio file URL + duration
  - `fetchVoices()` -> list of system voices (filtered to enhanced quality)
  - `isAvailable()` -> always true (built-in)
- Settings:
  - Voice selection from system voices
  - Rate (0.5x to 2.0x speaking speed)
  - Pitch adjustment (-1.0 to 1.0)
  - Volume (0.0 to 1.0)
- Segmentation:
  - Uses SegmentationService to chunk at 3000-4000 chars
  - Consistent with cloud provider approach

**TTSProviderAdapter** (cloud providers):
- Capabilities:
  - max text length, supported formats, voice list, streaming vs non-streaming
  - pricing model inputs (chars/tokens/minutes)
- Operations:
  - `synthesize(text, voice, settings)` -> audio bytes/asset + usage metrics (chars/tokens)
  - `fetchVoices()` (optional)
  - `validateCredentials()` -> async validation
- **Per-provider settings UI**:
  - voice selection dropdown
  - speed/rate slider
  - format options (if applicable)
  - provider-specific advanced settings

### Credentials
- **Local providers**: No credentials needed
- **Cloud providers**: Store API keys in macOS Keychain
- Persist only references/identifiers in app database
- Provide Settings UX for validation (test call or "fetch voices")
- First-time voice download disclaimer for enhanced Apple voices

---

## 7) Ingestion (EPUB/PDF/TXT)

### Canonical representation after import
- `Book` with ordered `Chapters`, each with `rawText`.

### Parsing rules (v1 baseline)
- EPUB:
  - Use open-source EPUB library (project will be open-sourced).
  - Use Table of Contents if present; fall back to HTML spine order.
  - Allow user to skip front matter (TOC, copyright, dedication, etc.).
- PDF:
  - Use open-source PDF library (project will be open-sourced).
  - Heuristic extraction + optional "reflow" mode; warn that PDFs vary widely.
  - Provide a "preview extracted text" step for user confirmation.
  - Allow user to skip front matter pages.
- TXT:
  - Single chapter by default; optional split by headings (regex/heuristics).

### Text normalization (v1 baseline — inspired by reference project)
- Strip repeated whitespace, normalize punctuation, preserve paragraph breaks.
- Handle out-of-dictionary words (proper nouns, special terms) via preprocessing.
- Support quote normalization, hyphenation handling, reading rules.
- Optional rule presets: "Narration-friendly", "Literal" (minimal changes).
- Consider grapheme-to-phoneme fallback for OOD words (v1 minimal; v2 advanced).

---

## 8) Segmentation Strategy (for stable audio + retries)

Goals: avoid provider limits, keep segments short for retries, preserve natural boundaries.
- Segment by sentence/paragraph boundaries.
- Hard cap by provider text limit.
- Include small overlap? (optional v1: no overlap; v1 keep segments clean for stitching)
- **Chunking strategy**: normalize text first (Step 1 from reference), then split into segments suitable for TTS API limits.

Persist:
- segment order, chapter association, and the exact text used for synthesis (immutability).

---

## 9) Estimation (Sample + Full Book)

### Sample flow
- User selects:
  - excerpt location (start / chosen chapter / manual selection)
  - sample duration target (e.g., 30–60 seconds) or sample text length
  - provider + voice + settings
- App generates sample audio and captures:
  - provider-reported usage (chars/tokens) **[cloud providers only]**
  - actual audio duration
  - actual latency (wall time)

### Full estimate

**For Local Providers (Apple TTS):**
- **Duration**: Use formula `totalSeconds = (characterCount × 0.08) / voiceRate`
  - 80ms per character baseline
  - Adjusted by voice rate setting (0.5x to 2.0x)
- **Cost**: Not shown (free, always)
- **Processing time**: Based on text length and playback speed
  - "Real-time synthesis" or "X minutes estimated"
  - **Disclaimer**: "First-time use of enhanced voices may require download"

**For Cloud Providers:**
- Use sample metrics + full text stats:
  - total chars/tokens per segment/chapter
  - predicted audio duration from sample speaking rate
  - predicted cost from provider pricing and measured usage ratio
  - predicted wall time from throughput (sample latency) + concurrency/rate limits
- **Text reading time estimation**: use formula `totalSeconds = (characterCount × SECONDS_PER_CHARACTER) / voiceRate`
  - Default: **80ms per character** (0.08 seconds/char)
  - Adjust by `voiceRate` setting (speed multiplier)

Display as:
- duration estimate (hh:mm) **[always shown]**
- cost estimate (USD) **[cloud providers only]**
- time-to-complete estimate (range) **[shown based on provider type]**

---

## 10) Generation Pipeline (Workflow)

### Orchestration (application layer)
- Build segments (if not built) from normalized text.
- Create job in `ready` state after validation:
  - provider configured and API key present
  - segments exist
- Start job:
  - schedule N concurrent segment tasks (N configurable; capped by provider)
  - capture progress updates to UI
- Pause:
  - stop scheduling new segments
  - cancel in-flight tasks in a safe manner
  - persist state; leave already completed segments intact
- Resume:
  - continue from next pending segment

### Error handling & retries
- Segment-level failures should not kill the whole job immediately.
- Retry with backoff; allow user to:
  - retry failed segments
  - skip segments (with warnings)
  - edit settings and retry (e.g., change voice or provider)

### Progress signals
- Progress = doneSegments / totalSegments + current throughput estimate.
- Status panel:
  - current chapter/segment
  - estimated remaining time
  - last error message (actionable)

---

## 11) Storage & Persistence

### Data persistence strategy
- **No SwiftData or Core Data**: avoid complex database frameworks.
- **UserDefaults** for:
  - UI state (window size, last viewed book, sort order)
  - User preferences (default provider, concurrency settings)
- **Keychain** for:
  - API keys and tokens (secure storage)
- **File-based storage** for book data:
  - Each book has a folder structure next to the imported file (or in App Support if sandboxed)
  - Book metadata, progress, and settings stored as JSON/plist files
  - Audio segments stored as individual mp3 files
  - Manifest files for chapter/segment mapping

### File storage structure
```
Books/
  <book-id>/
    metadata.json          # title, author, import date, source path
    status.json            # progress, last position, completion %
    tts-config.json        # provider, voice, speed, settings
    chapters/
      chapter-01.txt       # extracted text
      chapter-02.txt
    audio/
      segment-001.mp3
      segment-002.mp3
      manifest.json        # segment order, timestamps, checksums
    merged/
      chapter-01.mp3       # final stitched audio
      audiobook.mp3        # complete audiobook
      timestamps.json      # chapter/segment timing data
```

### Library index
- On launch, scan Books directory and load all `metadata.json` + `status.json` files.
- Build in-memory library index (or cache as JSON).
- Re-scan on demand or when changes detected (file system events).

### Security-scoped file access (macOS sandbox)
- Keep security-scoped bookmarks to re-open source files later (if needed).
- Always copy generated audio into app-owned storage.

### Benefits of file-based approach
- Simplicity: no ORM complexity, no migrations.
- Transparency: users can inspect/backup files directly.
- Portability: easy to sync/share book folders.
- Resumability: natural checkpoint structure.

---

## 12) UI/UX: Screens + Flows (SwiftUI)

### Screens (v1) — UI Design

#### Library View (clear and simple)
- **List view** of books as **plain cards**:
  - **Title** (prominent)
  - **Author** (if available)
  - **Size/pages** or character count
  - **Approximate reading time** (using 80ms/char formula)
  - **Approximate playback time** (if audio exists)
  - **Conversion progress indicator** (0-100%)
  - **Status indicator** (color/icon):
    - Text only (not converted)
    - Ready to convert (configured but not started)
    - Partly converted (in progress / paused)
    - Audio available (complete)
  - **Playback controls** (play/stop) **only when book is selected** in list
- **No thumbnail images** for books (optional: use status icon/color instead)
- Import button, search/sort controls

#### Book Detail View (page-based selection)
- **Text presented as paginated view** (virtual pages)
  - Allow user to **select starting page** for TTS synthesis or playback
  - Visual indicator of which pages have been converted
- **Chapter list** (collapsible sidebar or tabs)
- **Provider/voice selection panel**
- **Sample + estimate panel**
- **Generate button + progress bar**

#### Starting Point Selection
- After import, allow user to choose **first page to convert/play**
  - Skip front matter: TOC, title page, copyright, dedication
  - Visual preview of pages with navigation
  - Confirm starting point before TTS generation

#### Provider Settings View (dual sections)
- **Free Provider Section** (always available):
  - **Apple TTS (Built-in)**
  - Voice selection (enhanced quality voices only)
  - Rate slider (0.5x to 2.0x)
  - Pitch adjustment (-1.0 to 1.0)
  - Volume control (0.0 to 1.0)
  - First-time download disclaimer for enhanced voices

- **Premium Providers Section** (requires API key):
  - **Provider selection**: OpenAI TTS, ElevenLabs, etc.
  - **API key input** + validation button
  - **Voice selection** dropdown (fetched from provider)
  - **Speed/rate slider**
  - **Format options** (mp3, wav, etc.)
  - **Advanced settings** (provider-specific)
  - **Test synthesis** button (generates short sample)

#### Other Screens
- Import flow: choose file → parsing preview (especially for PDF) → confirm metadata (title/author) → select starting point
- Sample player sheet: play/pause; waveform optional; "use these settings" CTA
- Generation progress view: global progress bar + chapter/segment breakdown, pause/resume, errors + actions (retry/skip)
- Player: play/pause, seek, chapter navigation, bookmark/continue listening
- Export: choose format (mp3 / randr), export progress + destination picker
- Settings: provider configs and API keys, defaults (voice, segmentation size, concurrency), storage management

### Primary navigation
- Sidebar: Library, Settings
- Main: Library list → Book detail → subviews (sample/progress/player/export)

---

## 13) ViewModel Plan (MVVM + Swift Concurrency)

Guideline: ViewModels depend on use cases; use cases depend on domain/infrastructure via protocols.

Suggested ViewModels:
- `LibraryViewModel` (books list, import actions)
- `ImportViewModel` (parsing preview, metadata confirmation)
- `BookDetailViewModel` (profile selection, sample/estimate, start/pause/resume)
- `ProviderSettingsViewModel` (keys, voices, validation)
- `GenerationViewModel` (job progress stream, errors, actions)
- `PlayerViewModel` (playback session, bookmarking)
- `ExportViewModel` (artifact creation and status)

Concurrency patterns:
- UI state via `@Observable` view models (`@MainActor`).
- Progress/events via `AsyncStream` (or other `AsyncSequence`) consumed in `Task`s.
- Debounce/throttle via task cancellation + `Task.sleep`.

--- 

## 14) `randr` Format (v1)

Define an app-native bundle to support:
- book metadata (title, author, etc.)
- chapter list with timestamps
- segment audio assets + manifest (order, checksums, durations)
- synthesis profile snapshot (provider + voice + settings)
- resume/bookmark info (optional)

**Implemented format** (as of Milestone 4):
- ZIP archive with `.randr` extension containing:
  - `audio.mp3` — full audiobook audio in MP3 format
  - `book.json` — metadata + segment timestamps
- `book.json` structure: `title`, `author`, `language`, `rate`, `voice`, `model`, `book_source`, `text[]`
- Each `text` entry: `start_time_ms`, `end_time_ms`, `text`
- Multi-part exports: `BookName_part1.randr`, `BookName_part2.randr`, etc.
- Compatible with the Run&Read iOS/Android mobile apps.

---

## 15) Telemetry, Privacy, and Debuggability

v1 essentials:
- Local logs for job runner and provider responses (sanitized; never log API keys).
- “Export diagnostic bundle” (optional) to share with support (no keys, no user text unless opted in).
- Clear privacy messaging: text is sent to the chosen provider; local storage locations.

---

## 16) Version 2 (Local Models: Apple + MLX-Audio)

### Objectives
- Add offline / local synthesis pipeline:
  - “Apple interface” (system/local frameworks) for text/audio tasks where applicable
  - `mlx-audio` path for local models
- Extend provider abstraction to support:
  - local providers with no API key
  - hardware capability checks (RAM, GPU, model size)
  - model download/management UI

### Architecture impact
- Add `LocalProviderAdapter` implementations.
- Add “Model Management” context:
  - model catalog, download, verify, storage limits
- Estimation changes:
  - time estimate depends on device performance profile.

---

## 17) Milestones (Recommended Execution Plan)

See separate file: `milestones.md`

---

## 18) Decisions Made

- **Data persistence** (decided): **No SwiftData/Core Data**. Use UserDefaults for UI state, Keychain for secrets, and file-based storage for book data.
- **Pricing models** (decided): **static pricing for v1**; v2 may add dynamic fetching.
- **EPUB/PDF parsing libraries** (decided): **use open-source libraries** (project will be open-sourced).
- Audio stitching strategy:
  - Approach: merge individual audio clips into single file per chapter or per book
  - Generate timestamped manifest alongside merged audio (for seeking/bookmarks)
  - Handle small silences between segments (optional gap insertion)
- Time estimation model:
  - simple throughput vs queue simulation with rate limits
- **`randr` format**: ZIP archive with `audio.mp3` + `book.json` (timestamps in ms). See section 14 for details.

---

## 19) Related Projects

This macOS app is part of a broader Run&Read ecosystem:
- **[runandread-audiobook](https://github.com/sergenes/runandread-audiobook)** — Python-based audiobook generation pipeline (the inspiration for this app's workflow: import → sample/estimate → generate with resume → play/export)
- **[runandread-ios](https://github.com/answersolutionsapps/runandread-ios)** — iOS/iPadOS companion player
- **[runandread-android](https://github.com/answersolutionsapps/runandread-android)** — Android companion player

The macOS Studio app is designed for content creation; the mobile apps are designed for playback on the go.

---

## 20) Build Instructions

To build the project from the command line:

```bash
xcodebuild build \
  -scheme "Run&Read Studio" \
  -configuration Debug \
  -destination "generic/platform=macOS"
  -quiet
  
  
xcodebuild build \
  -scheme "Run&Read Studio" \
  -configuration Debug \
  -destination "generic/platform=macOS" \
  -quiet \
  2>&1 | grep -E "^(.*/[^:]+:[0-9]+:[0-9]+: )?error:"  
```

Full command line invocation:
```bash
/Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild build \
  -scheme "Run&Read Studio" \
  -configuration Debug \
  -destination generic/platform=macOS
```

---

## 21) SwiftUI Preview Guidelines

**IMPORTANT**: All SwiftUI views and components MUST include preview providers for rapid development and design iteration.

### Requirements

1. **Every UI component and view** must have at least one `#Preview` macro
2. **Multiple preview variants** should be provided to showcase different states:
   - Default state
   - Dark mode variant
   - Different data states (empty, populated, loading, error)
   - Component variants (different styles, sizes, configurations)

### Preview Structure

Use the modern `#Preview` macro (available in macOS 14+):

```swift
#Preview("Descriptive Name") {
    YourView()
        .frame(width: 400, height: 300) // Set appropriate size
}

#Preview("Dark Mode") {
    YourView()
        .frame(width: 400, height: 300)
        .preferredColorScheme(.dark)
}
```

### Mock Data for Previews

- Create a centralized `MockData.swift` file in `UI/Preview Content/`
- Define sample entities, view models, and test data
- Make mock data realistic and representative of actual use cases
- Include edge cases (long text, empty values, extreme values)

Example:
```swift
enum MockData {
    static let sampleBook = Book(
        id: BookId(),
        title: "Sample Book Title",
        author: "Sample Author",
        // ... other fields
    )

    static let sampleBooks = [sampleBook1, sampleBook2, sampleBook3]
}
```

### ViewModels in Previews

When previewing views that require ViewModels:
- Initialize ViewModels with mock dependencies
- Pre-populate with test data for meaningful previews
- Use closure-based initialization for setup:

```swift
#Preview("Library with Books") {
    LibraryView(
        viewModel: {
            let vm = LibraryViewModel(...)
            vm.books = MockData.sampleBooks
            return vm
        }()
    )
}
```

### Best Practices

1. **Descriptive names**: Use clear, descriptive names for each preview variant
2. **Appropriate sizing**: Set explicit frame sizes for components to avoid layout issues
3. **Light & Dark modes**: Always provide both light and dark mode previews
4. **State variations**: Show loading, empty, error, and success states where applicable
5. **Component variants**: For components with multiple styles (buttons, cards), show all variants
6. **MARK comments**: Use `// MARK: - Previews` to separate preview code from implementation

### Example: Complete Preview Section

```swift
// MARK: - Previews

#Preview("Default State") {
    BookCard(
        book: MockData.sampleBook,
        isSelected: false,
        onSelect: {}
    )
    .padding()
    .frame(width: 400)
}

#Preview("Selected State") {
    BookCard(
        book: MockData.sampleBook,
        isSelected: true,
        onSelect: {}
    )
    .padding()
    .frame(width: 400)
}

#Preview("Dark Mode") {
    BookCard(
        book: MockData.sampleBook,
        isSelected: false,
        onSelect: {}
    )
    .padding()
    .frame(width: 400)
    .preferredColorScheme(.dark)
}
```

### Benefits

- **Rapid iteration**: See changes instantly without running the app
- **Design validation**: Verify UI matches specifications
- **State exploration**: Easily test all component states
- **Documentation**: Previews serve as living documentation
- **Regression prevention**: Visual bugs are caught early
