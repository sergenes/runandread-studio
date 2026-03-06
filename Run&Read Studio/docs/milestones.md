# Run&Read Studio — Development Milestones

This document outlines the development milestones for Run&Read Studio v1 and v2.

## Status Overview

| Milestone | Status | Summary |
|-----------|--------|---------|
| M0: Foundations | ✅ Complete | Domain model, persistence, provider abstraction, logging |
| M1: Import & Library | ✅ Complete | EPUB/PDF/TXT import, Library UI, starting point selection |
| M2: TTS & Sampling | ✅ Complete | Apple TTS default, OpenAI/ElevenLabs, sample generation |
| M3: Generation Pipeline | ✅ Complete | Resumable synthesis, page architecture, progress UI |
| M3.5: UI Polish & Resume Fix | ✅ Complete | Audio indicators, page playback, resume bug fix |
| Task 3.6: Delete Books | ✅ Complete | Confirmation dialog, safe deletion with active-job check |
| M4: Playback & Export | ✅ Complete | In-app player, stitching, MP3/M4A/RANDR export |
| M4.1: Combine → Swift Concurrency | Planned | See `m4_1_refactoring.md` |
| M5: Quality & Hardening | ✅ Complete | Progress fixes, storage display, delete audio, VoiceOver |
| Feat 5.1: Clipboard Import | ✅ Complete | Import text directly from macOS clipboard |
| M5.2: Additional Features | Partially Complete | Editable pages, sample history, Deepgram provider, UI fixes |
| M6: Local Open-Source TTS | Planned | MLX-Audio, Kokoro-82M on Apple Silicon |

---

---

## Milestone 0: Foundations & Architecture Setup

**Goal**: Establish technical foundation, domain model, and project structure.

### Tasks
- [x] Set up Xcode project with SwiftUI + MVVM + Swift Concurrency architecture
- [x] **Data persistence strategy** (decided):
  - **No SwiftData or Core Data**
  - UserDefaults for UI state and preferences
  - Keychain for API keys/tokens
  - File-based storage for book data (JSON/plist + audio files)
- [x] Define domain model entities and value objects:
  - Book, Chapter, SynthesisJob, SynthesisSegment, AudioAsset, ExportJob
  - JobStatus, SegmentStatus, ProviderPricingModel, Estimate
- [x] Design file layout and storage structure:
  - Books folder structure: `<book-id>/metadata.json`, `status.json`, `tts-config.json`, `chapters/`, `audio/`, `merged/`
  - Each book's folder contains all related data (text, audio, manifests)
  - Library index loaded on launch by scanning book folders
- [x] Implement file-based persistence layer:
  - JSON/plist encoders/decoders for metadata and status
  - File system utilities for book folder management
  - Library indexer (scan Books directory on launch)
- [x] Implement provider abstraction protocol (`TTSProviderAdapter`)
  - Define interfaces for multi-provider support (external + local for v2)
  - Capabilities, operations, credentials management
- [x] Set up Keychain wrapper for secure API key storage
- [x] Set up UserDefaults wrapper for UI state and preferences
- [x] Implement basic logging and telemetry infrastructure
- [x] Create domain services interfaces:
  - `TextNormalizationService`
  - `SegmentationService`
  - `EstimationService`
  - `ResumptionPolicy`

### Deliverables
- Project structure with domain, application, infrastructure, and UI layers ✅
- Core domain model implemented ✅
- File-based persistence layer ready (no database) ✅
- Provider abstraction ready for adapter implementations ✅
- Keychain and UserDefaults wrappers implemented ✅

---

## Milestone 1: Import & Library Management

**Goal**: Enable users to import books and view them in a library.

### Tasks
- [x] Implement Library Context:
  - `Book`, `SourceDocument` entities
  - Library indexing service (minimal v1)
- [x] Build Library UI (SwiftUI):
  - List view with plain cards
  - Display: title, author, size/pages, reading time estimate, status indicator
  - Import button, search/sort controls
  - No playback controls yet (comes in M4)
- [x] Implement TXT import first (simplest format):
  - File picker integration
  - Text extraction
  - Metadata input (title, author)
  - Persist to file system
- [x] Add EPUB import:
  - Integrate open-source EPUB library (EPUBKit + SwiftSoup)
  - Extract TOC and chapters
  - Allow user to skip front matter
- [x] Add PDF import:
  - Integrate open-source PDF library (PDFKit)
  - Text extraction with preview
  - Heuristic chapter detection
  - Allow user to skip front matter pages
- [x] Implement **Starting Point Selection** UI:
  - Paginated text view
  - User can select first page for conversion/playback
- [x] Status indicators:
  - Text only (not converted)
  - Ready to convert (configured but not started)
  - Partly converted (in progress/paused)
  - Audio available (complete)

### Deliverables
- Functional Library view
- TXT, EPUB, PDF import working
- Books persisted with extracted text
- Starting point selection feature

---

## Milestone 2: TTS Sampling & Estimation

**Goal**: Allow users to use **built-in Apple TTS immediately (free, offline)** as the default provider, or configure premium cloud providers for higher quality. Enable sample generation and cost/time estimates.

### Tasks

#### Local Provider Foundation
- [ ] **Define `LocalProviderAdapter` protocol**:
  - Protocol for offline/local TTS providers
  - Operations: `synthesize()`, `fetchVoices()`, `isAvailable()`
  - Settings: rate, pitch, volume adjustments
  - Audio output to `.m4a` file format
- [ ] **Implement Apple TTS Provider** (`AppleTTSProvider`):
  - Use `AVSpeechSynthesizer` from AVFoundation
  - Fetch system voices (filter to **enhanced/premium quality** only)
  - Support rate adjustment (0.5x to 2.0x)
  - Support pitch adjustment (-1.0 to 1.0)
  - Support volume control (0.0 to 1.0)
  - Synthesize to `.m4a` file using `AVAudioFile` or `write(_:toBufferCallback:)`
  - **Handle segmentation**: Use SegmentationService for 3000-4000 char chunks
  - Return audio file URL + duration (no cost/token metrics)
- [ ] **Update ProviderManager**:
  - Register Apple TTS as **default provider** (available immediately, no API key)
  - Support both `LocalProviderAdapter` and `TTSProviderAdapter` protocols
  - Provide `isLocal: Bool` property for provider differentiation
  - Set Apple TTS as default in `defaultProviderId` preference

#### Cloud Provider Foundation (Existing)
- [ ] Implement Settings & Credentials Context:
  - Provider configuration entity ✅ (completed in M2 v1)
  - API key management (Keychain integration) ✅
- [ ] Implement first cloud TTS provider adapter (OpenAI) ✅:
  - synthesize() operation ✅
  - fetchVoices() operation ✅
  - Usage metrics capture ✅
- [ ] Add second cloud TTS provider adapter (ElevenLabs) ✅

#### Provider Settings UI (Revised)
- [ ] **Build dual-section Provider Settings UI**:
  - **Free Provider Section**:
    - Apple TTS (Built-in) - always visible, no API key needed
    - Voice picker (enhanced voices only)
    - Rate slider (0.5x to 2.0x with live value display)
    - Pitch slider (-1.0 to 1.0 with live value display)
    - Volume slider (0.0 to 1.0 with live value display)
    - **Disclaimer**: "Enhanced voices may require first-time download"
  - **Premium Providers Section** (collapsed by default):
    - Provider selection: OpenAI, ElevenLabs
    - API key input + validation + test button
    - Voice selection (fetched from provider)
    - Speed/rate slider
    - Format options
    - Provider-specific advanced settings
- [ ] **Update `ProviderSettingsViewModel`**:
  - Handle local vs cloud provider selection
  - No API key management for local providers
  - Show/hide cost-related settings based on provider type

#### Sample Generation (Updated)
- [ ] **Update Sample Generation feature**:
  - User selects provider (local or cloud)
  - User selects excerpt location (start/chapter/manual)
  - User selects sample duration (30-60s)
  - User chooses voice + settings (based on provider type)
  - **For local provider**: Generate immediately, no network delay
  - **For cloud provider**: Generate via API, capture metrics
  - Capture metrics: duration, latency (chars/tokens only for cloud)
- [ ] **Implement Sample Player UI** ✅:
  - Play/pause controls ✅
  - Progress slider with seek ✅
  - "Use these settings" CTA button ✅
- [ ] Implement **Text Normalization Service** ✅ (from M0):
  - Strip whitespace, normalize punctuation ✅
  - Handle out-of-dictionary words ✅
  - Quote normalization, hyphenation, reading rules ✅
  - Optional presets: "Narration-friendly", "Literal" ✅

#### Estimation (Updated)
- [ ] **Update Estimation Service for local providers**:
  - **Duration estimate**: Same formula `totalSeconds = (characterCount × 0.08) / voiceRate`
  - **Cost estimate**: Return `nil` or `$0.00` for local providers (not displayed)
  - **Processing time**: "Real-time synthesis" or estimate based on text length
  - **No sample needed** for basic estimates with local provider
- [ ] **Update Estimation Service for cloud providers** ✅:
  - Text reading time formula ✅
  - Audio duration prediction from sample speaking rate ✅
  - Static cost estimation based on provider pricing ✅
  - Wall-time prediction from throughput + concurrency ✅
- [ ] **Display estimates in Book Detail view** (conditional):
  - Duration estimate (hh:mm) - **always shown**
  - Cost estimate - **only shown for cloud providers**
  - Time-to-complete estimate - **shown differently for local vs cloud**
  - **Local**: "Real-time processing" or "~X minutes"
  - **Cloud**: Time range with concurrency estimate

#### Integration & Testing
- [ ] **Update SampleGenerationView**:
  - Support local provider selection (no API key prompt)
  - Adjust UI for local vs cloud provider context
  - Show appropriate disclaimers (voice download for local)
- [ ] **Update BookDetailView**:
  - Show generation profile for both local and cloud providers
  - Conditional estimate display (cost only for cloud)
  - Highlight when using free local provider
- [ ] **Test end-to-end**:
  - Import book → Select Apple TTS → Generate sample → Play → Apply settings
  - Import book → Configure OpenAI → Generate sample → See cost estimate
  - Verify voice filtering (enhanced only)
  - Verify .m4a file output for local provider
  - Verify segmentation for long chapters (local provider)

### Deliverables
- **Apple TTS (local) working as default provider** - free, offline, no setup
- Provider configuration and API key management for premium providers ✅
- Sample generation and playback for both local and cloud providers
- Accurate duration/cost/time estimates (conditional display)
- Dual-section Provider Settings UI (Free vs Premium)
- Multiple TTS providers supported (1 local + 2 cloud minimum)

---

## Milestone 3: Full Generation (Resumable Synthesis)

**Goal**: Enable full audiobook generation with pause/resume capability.

### Tasks

#### Core Generation (Completed ✅)
- [x] Implement **Segmentation Service**:
  - Text normalization (from M2)
  - **Chunking strategy** (inspired by reference project):
    - Normalize text first
    - Split into segments at sentence/paragraph boundaries
    - Hard cap by provider text limit
    - Clean segments for audio stitching (no overlap in v1)
  - Persist segment metadata (order, chapter association, exact text)
- [x] Implement Synthesis Context:
  - `SynthesisJob`, `SynthesisSegment`, `VoiceSelection` entities
  - Job state machine (draft → ready → running → paused/completed/failed)
  - Segment status tracking (pending → synthesizing → done/failed/skipped)
- [x] Implement Generation Pipeline (Application Layer):
  - Build segments from normalized text
  - Create job in `ready` state
  - Start job: schedule N concurrent segment tasks
  - Pause: stop scheduling, cancel in-flight tasks safely, persist state
  - Resume: continue from next pending segment
- [x] Implement **resumability**:
  - Persist job and segment states to database
  - Store audio assets with deterministic naming (jobId/segmentId)
  - Resume = scan segments, enqueue only pending/failed
  - Retry policy for failed segments (backoff, max attempts)
- [x] Build Generation Progress UI:
  - Global progress bar
  - Chapter/segment breakdown view
  - Pause/Resume buttons
  - Current throughput estimate
  - Estimated remaining time
- [x] Implement error handling:
  - Segment-level failures don't kill job
  - Display actionable error messages
  - Allow user to: retry failed segments, skip segments, edit settings
- [x] Audio asset management:
  - Store individual segment audio files
  - Track checksums and durations
  - Prepare for stitching in M4

#### UI Improvements (Completed ✅)
- [x] Add TTS configuration toolbar at top of BookDetailView
- [x] Move "Configure Provider" to toolbar (global settings)
- [x] Rename section to "Book's Voice Config" (book-specific)
- [x] Make chapter cards clickable with expand/collapse
- [x] Display full chapter text in scrollable area
- [x] Only one chapter expanded at a time

#### Phase 1: Critical Bug Fixes ✅
- [x] Fix "Generate Sample" button size (too large)
- [x] Fix pause/resume button flickering in GenerationProgressView
- [x] Add "Close" button when generation is paused/completed
- [x] Persist `generationProfile` to disk immediately after sample generation
- [x] Fix resumable job detection on app restart (ensure profile is saved)
- [x] Ensure job state is properly saved when pausing

#### Phase 2: Replace Chapters with Pages ✅
- [x] Create Page entity to replace Chapter entity:
  - `Page`: id, bookId, pageNumber, text, characterCount, hasGeneratedAudio
  - Remove Chapter and ChapterId entities entirely
- [x] Implement pagination logic during book import:
  - Split text into pages (~2000 chars per page)
  - Split at paragraph boundaries for clean breaks
  - Store in `Book.pages` array
- [x] Update Book entity:
  - Replace `chapters: [Chapter]` with `pages: [Page]`
  - Update character count calculations
- [x] Update BookDetailView for pages:
  - Show pages instead of chapters with lazy loading
  - Expandable page cards with text preview
  - Green checkmark for pages with generated audio
  - Page number display (1, 2, 3...)
- [x] Add page selection for generation start point:
  - "Start from page:" picker/dropdown
  - Allow skipping front matter, TOC, etc.
  - Default to page 1
- [x] Update SynthesisSegment to track page mapping:
  - Add `pageNumber: Int` field
  - Map segments to their source pages
  - Mark pages as generated when all segments complete
- [x] Update GenerationProgressView:
  - Show "Page X of Y" instead of "Segment X of Y"
  - Group segments by page in the list
  - Update progress indicators per page
- [x] Update all import flows (TXT, EPUB, PDF):
  - Use pagination instead of chapter detection
  - Consistent page breaks across formats

### Deliverables
- Resumable audiobook generation working ✅
- Robust error handling and retry logic ✅
- Progress tracking with pause/resume ✅ (bugs to fix)
- Segment audio files persisted ✅
- Page-based UI with granular control (in progress)
- Generation profile persistence (in progress)
- Reliable pause/resume functionality (in progress)

---

## Milestone 3.5: UI/UX Polish & Resume Fix

**Goal**: Fine-tune UI/UX for better user feedback and fix pause/resume functionality after app restart.

### Tasks

#### Feature 1: Audio Generation Indicators

**1.1 Book-Level Indicators (Library View)**
- [ ] Add audio generation status calculation to `Book` entity:
  - Compute progress percentage based on completed segments vs total segments
  - Track status: `noAudio`, `inProgress`, `completed`
- [ ] Update `BookCard` component:
  - Replace simple status indicator with badge showing progress percentage
  - Display "X% Generated" badge with progress color (orange for in-progress, green for complete)
  - Show partial progress indicator below book info
- [ ] Implement `BookAudioStatus` service:
  - Query `SynthesisJobRepository` to get latest job for book
  - Calculate completion percentage from job segments
  - Cache status to avoid repeated file system queries

**1.2 Page-Level Indicators (Book Detail View)**
- [ ] Update `Page` entity:
  - Implement `hasGeneratedAudio` property by checking segments
  - Add `audioSegmentIds` property to track which segments belong to page
- [ ] Create `PageAudioStatus` service:
  - Query segments for a specific page number
  - Return list of segments with their status and audio file paths
- [ ] Update `PageCard` component:
  - Add checkmark icon for pages with completed audio
  - Show segment count indicator (e.g., "3 segments")
  - When expanded, display horizontal segment list with playback controls

**1.3 Page Playback Controls**
- [ ] Create `PagePlaybackViewModel`:
  - Load audio segments for selected page
  - Play segments sequentially or individually
  - Track current playback position
  - Provide play/pause/stop controls
- [ ] Create `SegmentPlaybackControl` component:
  - Horizontal list of segment buttons (Segment 1, 2, 3...)
  - Play button for each segment
  - Progress indicator for currently playing segment
  - Visual highlight for active segment
- [ ] Integrate into `PageCard`:
  - Show playback controls only when page is expanded
  - Display "Play All" button to play all segments sequentially
  - Individual segment buttons for granular playback

#### Feature 2: Resume Functionality Fix

**2.1 Investigation & Root Cause Analysis**
- [x] Review `GenerationPipeline.resumeJob()` implementation
- [x] Review `SynthesisJobRepository` save/load logic
- [x] Identify where job state persistence fails on app restart
- [x] **Root Cause Identified**:
  - Job is saved to disk correctly
  - Resume detection works (shows dialog)
  - Bug: Pipeline doesn't load existing segments' status properly
  - All segments reset to "pending" even if some were completed

**2.2 Fix Resume Logic**
- [ ] Update `GenerationPipeline.resumeJob()`:
  - Load job from disk via repository
  - Restore segment statuses (completed, failed, pending)
  - Skip segments that are already completed
  - Only process pending/failed segments
  - Preserve completed segment audio file paths
- [ ] Update `GenerationPipeline.startJob()`:
  - Save job state immediately after creating it
  - Save job state after each segment completion
  - Ensure atomic writes to prevent corruption
- [ ] Add persistence checkpoints:
  - Save job after every N segments (e.g., every 5 segments)
  - Save immediately on pause
  - Save on app backgrounding (use `scenePhase` observer)

**2.3 State Persistence Improvements**
- [ ] Update `SynthesisJob` to include more state:
  - Add `lastProcessedSegmentIndex` field
  - Add `resumeCount` to track how many times job was resumed
  - Add `lastUpdatedAt` timestamp
- [ ] Implement auto-save mechanism:
  - Save job state every 30 seconds during generation
  - Save immediately when user pauses
  - Save when app enters background
- [ ] Add resume validation:
  - Verify segment audio files exist before marking as completed
  - Re-generate missing audio files
  - Handle corrupted job files gracefully

#### Feature 3: Bug Fixes (Milestone 3 Phase 1)

**3.1 UI Bugs**
- [ ] Fix "Generate Sample" button size in `SampleGenerationView`
  - Reduce button padding/height to match other buttons
  - Review button style and make consistent with app design
- [ ] Fix pause/resume button flickering in `GenerationProgressView`:
  - Already attempted in `GenerationProgressViewModel.swift:195-208`
  - Review state management logic
  - Ensure `isPaused` state doesn't toggle unnecessarily
  - Add debouncing if needed
- [ ] Add "Close" button when generation is paused/completed:
  - Show in `GenerationProgressView` sheet
  - Allow user to dismiss the progress view
  - Save state before closing

**3.2 Persistence Bugs**
- [ ] Fix `generationProfile` not persisting after sample generation:
  - Verify `BookRepository.save()` is called after profile update
  - Check if profile is included in JSON encoding
  - Ensure file write completes before returning
- [ ] Fix resumable job detection on app restart:
  - Verify `SynthesisJobRepository.getResumableJobs()` works correctly
  - Check if job status is properly saved as `.paused`
  - Ensure dialog appears with correct resume options

#### Feature 4: Testing & Validation

**4.1 Manual Testing**
- [ ] Test book-level audio indicators:
  - Import book → Generate partial audio → Verify badge shows progress
  - Complete generation → Verify badge shows 100% / "Complete"
  - Restart app → Verify status persists
- [ ] Test page-level indicators and playback:
  - Expand page with audio → Verify segments shown
  - Click segment button → Verify audio plays
  - Play all segments → Verify sequential playback
- [ ] Test resume functionality:
  - Start generation → Pause → Close app
  - Reopen app → Verify resume dialog appears
  - Click resume → Verify generation continues from correct segment
  - Verify no duplicate segments generated
- [ ] Test edge cases:
  - Pause during segment synthesis
  - Force quit app during generation
  - Delete audio files manually and resume
  - Resume with different provider settings

**4.2 Code Review**
- [ ] Review all persistence code paths
- [ ] Ensure error handling is robust
- [ ] Add logging for debugging resume issues
- [ ] Verify thread safety (MainActor usage)

### Deliverables
- Book cards show audio generation progress badges
- Pages show audio indicators and playback controls when expanded
- Users can play individual segments or all segments for a page
- Resume functionality works correctly after app restart
- No segment duplication when resuming
- All Phase 1 bugs from Milestone 3 are fixed
- Stable, polished user experience for audio generation

---

## Milestone 4: Playback & Export

**Goal**: Enable in-app playback and export to mp3/randr formats.

### Tasks
- [x] Implement **Audio Stitching**:
  - Merge individual audio clips into single file (per chapter or per book)
  - Generate timestamped JSON manifest alongside merged audio (`manifest.json`)
  - Handle small silences between segments (optional gap insertion)
- [x] Implement Playback Context:
  - `PlaybackSession`, `Bookmark` entities
  - `PlaybackPosition` value object (book/page/segment/time)
- [x] Build Player UI:
  - Play/pause, seek controls
  - Chapter navigation
  - Bookmark/continue listening
  - Display current position
- [x] Update Library UI with playback controls:
  - **Show play/stop buttons only when book is selected**
  - Display approximate playback time
  - Display conversion progress (0-100%)
- [x] Implement Export Context:
  - `ExportJob`, `ExportArtifact` entities
  - User can split concatenated audio and randr into parts (part1, part2, ...) for large audiobooks
  - Export to .m4a (concatenated audio)
  - Export to mp3 (concatenated audio)
  - Export to **RANDR format**:
    - Book metadata + TTS configuration snapshot
    - Audio (`audio.mp3`) + timestamped manifest (`book.json`)
    - Timestamps in milliseconds; each segment has `start_time_ms`, `end_time_ms`, `text`
    - Part metadata for multi-part exports (`part_number`, `total_parts`)
- [x] Build Export UI:
  - Number of parts selection with time/size estimate per part
  - Format selection (m4a / mp3 / randr)
  - Export progress indicator
  - Destination picker (save dialog)

### Deliverables
- In-app playback working ✅
- Export to concatenated .m4a, mp3, and randr formats ✅
- Library view shows playback controls when selected ✅
- Audio stitching with timestamped manifest ✅

---

## Milestone 4.1: Swift Concurrency Refactor (Remove Combine)

**Goal**: Replace Combine usage with Swift Concurrency (async/await) + Observation (`@Observable`) while keeping all existing behavior unchanged.

**Reference plan**: `m4_1_refactoring.md`

### Tasks
- [ ] Inventory Combine usage and decide migrations:
  - `ObservableObject` + `@Published`
  - `AnyCancellable` storage
  - `.sink`/`.debounce` pipelines
  - manual `objectWillChange.send()`
- [ ] Migrate services to Observation / async sequences:
  - `ProviderManager`
  - `GenerationPipeline`
  - `AudioPlayerService`
- [ ] Migrate ViewModels and component helpers off Combine.
- [ ] Replace progress/event wiring with `AsyncStream` (or shared `@Observable` state) and task cancellation.
- [ ] Update SwiftUI views to bind via Observation patterns (replace `@StateObject`/`@ObservedObject` where needed).
- [ ] Remove all `import Combine` from the app target.
- [ ] Regression testing pass (manual):
  - Library (load/select/search/sort/persist)
  - Provider settings (local vs cloud, API keys, validation)
  - Sample generation + sample playback
  - Generation (start/pause/resume/cancel, progress/ETA)
  - Playback (seek/chapters/bookmarks/persistence)
  - Export (m4a/mp3/randr + splitting)

### Guardrails
- [ ] All existing features work exactly as they do now (no behavior changes).
- [ ] If bugs/discrepancies/improvements are discovered during refactor, ask for confirmation before changing behavior.

### Deliverables
- App builds and runs with no Combine usage in app code.
- All Milestone 0-4 features behave the same as before the refactor.

---

## Milestone 5: Quality, Hardening & Polish (High Priority)

**Goal**: Fix critical UX issues and improve core user experience.

### Tasks
- [x] **Fix progress bar freezing bug**:
  - Fixed in GenerationPipeline (explicit MainActor updates, forced new job instances)
  - Fixed in AudioStitchingService (throttled progress updates to ~10/sec)
  - Fixed in ExportViewModel (removed unnecessary Task.detached nesting)
- [x] **Add storage usage display**:
  - Storage usage displayed on book cards in Library view
  - Shows audio file size only (segments + stitched); calculated asynchronously
- [x] **Add "Delete Audio" action**:
  - "Delete Audio" button in Book Detail toolbar (visible only when audio exists)
  - Confirmation dialog showing storage space to be freed
  - Preserves book metadata and text, only deletes audio files
- [x] **Create empty states**:
  - Empty Library view with import CTA
  - Free provider (Apple TTS) always available in settings — no true empty state needed
- [x] **Add basic VoiceOver labels**:
  - BookCard, BookDetailView, GenerationProgressView, LibraryView all have accessibility labels/hints
- [x] **Improve error messages**:
  - GenerationError, ParsingError, ExportError all implement LocalizedError
  - Each error has `errorDescription` (what went wrong) + `recoverySuggestion` (how to fix it)

### Deliverables
- Progress bar updates smoothly during generation
- Users can see storage usage per book
- Users can delete audio to reclaim space
- Empty states guide new users
- Basic VoiceOver support for accessibility
- Clear, helpful error messages throughout the app

---

## Milestone 5.1: Extended Polish & Documentation

**Goal**: Additional quality improvements and user documentation.

### Tasks
- [ ] **Performance optimization**:
  - Reduce memory footprint for large books (lazy loading, pagination)
  - Optimize segment processing for better responsiveness
- [ ] **Storage management**:
  - Implement cache cleanup (delete temporary segment files after stitching)
  - Strategy for segment cleanup vs preservation
- [ ] **Full accessibility**:
  - Complete VoiceOver support for all UI elements
  - Full keyboard navigation with visible focus indicators
  - High contrast mode support
- [ ] **UI polish**:
  - Animations and transitions between views
  - Loading states (import, sample generation, export)
  - Polish existing empty states
- [ ] **Diagnostics and logging**:
  - Implement "Export diagnostic bundle" feature (sanitized logs)
  - Include system info, recent errors, sanitized metadata
- [ ] **Documentation**:
  - User guide (in-app help)
  - Provider setup guides
  - Troubleshooting FAQ
- [ ] **EPUB/PDF parsing improvements**:
  - Handle edge cases (malformed files, large files, corrupted data)
  - Better error recovery and user feedback

### Deliverables
- Optimized performance for large books
- Complete accessibility support
- Comprehensive user documentation
- Diagnostic tools for troubleshooting

---

## Milestone 5.2: Make app more useful 1

**Goal**: Add missing functionality

### Tasks
- [ ] **Task 5.2.1** feat: Make text/pages editable:
  - User wants to edit text parts (the pages): to add text e.g. Book name and author in the beginning, or custom welcome/firewall message in case the book is a present, or inject the clues for children to verify if they were actually listened to the book. 
  - Add an Edit / Save button to each opened page, make sure updated text is saved and will be used to generate audio.
- [ ] **Task 5.2.2** feat: Save all testing voice examples, in 'Generate Sample & Estimate' Dialog:
  - User wants to compare generated samples, so we need to keep all of them with voice properties and present them with playback controls (in a scrollable list?)
  - Let the user choose the 'Use These Settings' - button disabled until the user checks /selects the generated sample
  - Additional update, now after User selects the settings and closes the 'Generate Sample & Estimate' Dialog, there is no way to select another voice /provider if the user changes their mind, let's fix it and have the 'Generate Sample' button also after the user already done it (maybe chose the different more appropriate name 'Voice Provider?'')
- [ ] **Task 5.2.3** feat: Add Deepgram as the fourth TTS provider:
  - https://developers.deepgram.com/docs/text-to-speech
  - Look for the API/endpoint on the internet and incorporate it into the app so it works exactly like OpenAI and ElevenLabs
- [ ] **Task 5.2.4** feat: Add voice features to selection combobox (Mail, female, mature, enthusiastic, etc. ):
  - Look for the OpenAI voices properties on the internet.
  - Currently, the eleven labs voices are having the voice features details next to the voice name; we should add it to the OpenAI voices 
- [ ] **Task 5.2.5** fix: UI status doesn't update after book generation is completed:
  - Make sure the book cards in library and book detail status are updated after generation has completed, and all controls and badges uppear for freshly (Export) - now the user needs to close/open the app to see the changes
---

## Version 2: Local TTS Models (Apple + MLX-Audio)

**Goal**: Add offline synthesis using local TTS models.

### Objectives
- Support offline/local synthesis pipeline
- Integrate native Apple APIs for TTS where applicable
- Integrate MLX-Audio for local model inference
- Extend provider abstraction to support local providers

### Tasks
- [ ] Research and prototype local TTS options:
  - Native Apple TTS (AVSpeechSynthesizer, etc.)
  - MLX-Audio model integration
  - Performance benchmarking on various Mac hardware
- [ ] Extend provider abstraction:
  - Add `LocalProviderAdapter` implementations
  - Support providers with no API key requirement
  - Add hardware capability checks (RAM, GPU, model size)
- [ ] Implement Model Management Context:
  - Model catalog (available models, sizes, quality)
  - Model download service
  - Model verification (checksums)
  - Storage limits and cleanup
- [ ] Build Model Management UI:
  - Browse available models
  - Download/delete models
  - Display storage usage
  - Select default local model
- [ ] Update Estimation Service for local models:
  - Time estimates depend on device performance profile
  - Benchmark on first use, cache results
  - No cost estimates for local models
- [ ] Update per-provider settings for local models:
  - Model selection (instead of voice selection)
  - Speed/rate controls
  - Quality settings (if applicable)
- [ ] Testing with local models:
  - Performance testing on various hardware
  - Audio quality comparison
  - Long-running job stability
- [ ] Documentation for local models:
  - Model recommendations
  - Hardware requirements
  - Performance expectations

### Deliverables
- Offline TTS synthesis working
- Model management UI functional
- Local providers integrated alongside external providers
- User can choose between external and local TTS

---

## Milestone 6: High-Quality Local Open-Source TTS (MLX, Kokoro)

**Goal**: Integrate advanced open-source TTS models (like Kokoro-82M) using the MLX-Audio framework for high-quality, free, on-device synthesis optimized for Apple Silicon.

### Objectives
- Achieve near-premium audio quality with zero API costs.
- Leverage Apple's MLX framework for efficient inference on M-series processors.
- Support popular open-weights models like Kokoro-82M.

### Tasks
- [ ] **MLX-Audio Integration**:
  - Integrate `mlx-audio` as a local dependency or via Swift-Python bridge.
  - Implement inference engine for Kokoro-82M and similar small transformer models.
- [ ] **Model Packaging**:
  - Optimized weight storage for macOS application bundle.
  - Support for external model downloads to keep initial app size small.
- [ ] **Advanced Normalization**:
  - Integrate `espeak-ng` or equivalent phonemizer for Kokoro (handling names and OOD words).
  - Proper G2P (Grapheme-to-Phoneme) conversion logic.
- [ ] **Performance Tuning**:
  - Optimize for Unified Memory architecture.
  - Support for quantization (4-bit/8-bit) to reduce RAM footprint.
- [ ] **Local Synthesis UI**:
  - Real-time generation feedback for local models.
  - Hardware status monitoring (thermal throttling, memory usage).

### Deliverables
- Kokoro-82M synthesis working natively on Apple Silicon.
- High-quality offline alternative to OpenAI/ElevenLabs.
- Automatic handling of phoneme conversion for improved pronunciation.

---

## Future Enhancements (Post-v6)

Ideas for future versions:
- Cloud sync / multi-device support
- Social features (share audiobooks, reviews)
- Advanced editing (edit text before synthesis, re-synthesize specific segments)
- DAW-like features (adjust timing, add pauses, sound effects)
- Voice cloning support (ElevenLabs, other providers)
- Batch processing (queue multiple books)
- Advanced text preprocessing (auto-correct OCR errors, smart formatting)
- Integration with ebook platforms (Calibre, Apple Books)
- Export to additional formats (M4B, Audible)
