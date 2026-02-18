# Run&Read Studio — Development Milestones

This document outlines the development milestones for Run&Read Studio v1 and v2.

---

## Milestone 0: Foundations & Architecture Setup

**Goal**: Establish technical foundation, domain model, and project structure.

### Tasks
- [ ] Set up Xcode project with SwiftUI + MVVM + Combine architecture
- [ ] **Data persistence strategy** (decided):
  - **No SwiftData or Core Data**
  - UserDefaults for UI state and preferences
  - Keychain for API keys/tokens
  - File-based storage for book data (JSON/plist + audio files)
- [ ] Define domain model entities and value objects:
  - Book, Chapter, SynthesisJob, SynthesisSegment, AudioAsset, ExportJob
  - JobStatus, SegmentStatus, ProviderPricingModel, Estimate
- [ ] Design file layout and storage structure:
  - Books folder structure: `<book-id>/metadata.json`, `status.json`, `tts-config.json`, `chapters/`, `audio/`, `merged/`
  - Each book's folder contains all related data (text, audio, manifests)
  - Library index loaded on launch by scanning book folders
- [ ] Implement file-based persistence layer:
  - JSON/plist encoders/decoders for metadata and status
  - File system utilities for book folder management
  - Library indexer (scan Books directory on launch)
- [ ] Implement provider abstraction protocol (`TTSProviderAdapter`)
  - Define interfaces for multi-provider support (external + local for v2)
  - Capabilities, operations, credentials management
- [ ] Set up Keychain wrapper for secure API key storage
- [ ] Set up UserDefaults wrapper for UI state and preferences
- [ ] Implement basic logging and telemetry infrastructure
- [ ] Create domain services interfaces:
  - `TextNormalizationService`
  - `SegmentationService`
  - `EstimationService`
  - `ResumptionPolicy`

### Deliverables
- Project structure with domain, application, infrastructure, and UI layers
- Core domain model implemented
- File-based persistence layer ready (no database)
- Provider abstraction ready for adapter implementations
- Keychain and UserDefaults wrappers implemented

---

## Milestone 1: Import & Library Management

**Goal**: Enable users to import books and view them in a library.

### Tasks
- [ ] Implement Library Context:
  - `Book`, `SourceDocument` entities
  - Library indexing service (minimal v1)
- [ ] Build Library UI (SwiftUI):
  - List view with plain cards
  - Display: title, author, size/pages, reading time estimate, status indicator
  - Import button, search/sort controls
  - No playback controls yet (comes in M4)
- [ ] Implement TXT import first (simplest format):
  - File picker integration
  - Text extraction
  - Metadata input (title, author)
  - Persist to database
- [ ] Add EPUB import:
  - Integrate open-source EPUB library
  - Extract TOC and chapters
  - Allow user to skip front matter
- [ ] Add PDF import:
  - Integrate open-source PDF library
  - Text extraction with preview
  - Heuristic chapter detection
  - Allow user to skip front matter pages
- [ ] Implement **Starting Point Selection** UI:
  - Paginated text view
  - User can select first page for conversion/playback
- [ ] Status indicators:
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

**Goal**: Allow users to configure TTS provider, generate samples, and see cost/time estimates.

### Tasks
- [ ] Implement Settings & Credentials Context:
  - Provider configuration entity
  - API key management (Keychain integration)
- [ ] Build Provider Settings UI:
  - Provider selection dropdown
  - API key input + validation
  - Test connection button
- [ ] Implement **per-provider settings UI**:
  - Voice selection dropdown (fetch from provider API)
  - Speed/rate slider
  - Format options
  - Provider-specific advanced settings
  - Test synthesis button
- [ ] Implement first TTS provider adapter (e.g., OpenAI):
  - synthesize() operation
  - fetchVoices() operation
  - Usage metrics capture
- [ ] Add second TTS provider adapter (e.g., ElevenLabs)
- [ ] Implement **Text Normalization Service** (inspired by reference project):
  - Strip whitespace, normalize punctuation
  - Handle out-of-dictionary words
  - Quote normalization, hyphenation, reading rules
  - Optional presets: "Narration-friendly", "Literal"
- [ ] Build Sample Generation feature:
  - User selects excerpt location (start/chapter/manual)
  - User selects sample duration (30-60s)
  - User chooses provider + voice + settings
  - Generate sample audio
  - Capture metrics: chars/tokens, duration, latency
- [ ] Implement Sample Player UI:
  - Play/pause controls
  - Optional waveform visualization
  - "Use these settings" CTA button
- [ ] Implement Estimation Service:
  - **Text reading time formula**: `totalSeconds = (characterCount × 0.08) / voiceRate`
  - Audio duration prediction from sample speaking rate
  - **Static cost estimation** (v1) based on provider pricing tables
  - Wall-time prediction from throughput + concurrency
- [ ] Display estimates in Book Detail view:
  - Duration estimate (hh:mm)
  - Cost estimate (static pricing)
  - Time-to-complete estimate (range)

### Deliverables
- Provider configuration and API key management working
- Sample generation and playback functional
- Accurate cost and time estimates displayed
- Multiple TTS providers supported

---

## Milestone 3: Full Generation (Resumable Synthesis)

**Goal**: Enable full audiobook generation with pause/resume capability.

### Tasks
- [ ] Implement **Segmentation Service**:
  - Text normalization (from M2)
  - **Chunking strategy** (inspired by reference project):
    - Normalize text first
    - Split into segments at sentence/paragraph boundaries
    - Hard cap by provider text limit
    - Clean segments for audio stitching (no overlap in v1)
  - Persist segment metadata (order, chapter association, exact text)
- [ ] Implement Synthesis Context:
  - `SynthesisJob`, `SynthesisSegment`, `VoiceSelection` entities
  - Job state machine (draft → ready → running → paused/completed/failed)
  - Segment status tracking (pending → synthesizing → done/failed/skipped)
- [ ] Implement Generation Pipeline (Application Layer):
  - Build segments from normalized text
  - Create job in `ready` state
  - Start job: schedule N concurrent segment tasks
  - Pause: stop scheduling, cancel in-flight tasks safely, persist state
  - Resume: continue from next pending segment
- [ ] Implement **resumability**:
  - Persist job and segment states to database
  - Store audio assets with deterministic naming (jobId/segmentId)
  - Resume = scan segments, enqueue only pending/failed
  - Retry policy for failed segments (backoff, max attempts)
- [ ] Build Generation Progress UI:
  - Global progress bar
  - Chapter/segment breakdown view
  - Pause/Resume buttons
  - Current throughput estimate
  - Estimated remaining time
- [ ] Implement error handling:
  - Segment-level failures don't kill job
  - Display actionable error messages
  - Allow user to: retry failed segments, skip segments, edit settings
- [ ] Audio asset management:
  - Store individual segment audio files
  - Track checksums and durations
  - Prepare for stitching in M4

### Deliverables
- Resumable audiobook generation working
- Robust error handling and retry logic
- Progress tracking with pause/resume
- Segment audio files persisted

---

## Milestone 4: Playback & Export

**Goal**: Enable in-app playback and export to mp3/randr formats.

### Tasks
- [ ] Implement **Audio Stitching** (inspired by reference project):
  - **Reference**: `merge_audio_clips.py` demonstrates concatenation with timestamped JSON
  - Merge individual audio clips into single file (per chapter or per book)
  - Generate timestamped JSON manifest alongside merged audio
  - Handle small silences between segments (optional gap insertion)
- [ ] Implement Playback Context:
  - `PlaybackSession`, `Bookmark` entities
  - `PlaybackPosition` value object (book/chapter/segment/time)
- [ ] Build Player UI:
  - Play/pause, seek controls
  - Chapter navigation
  - Bookmark/continue listening
  - Display current position
- [ ] Update Library UI with playback controls:
  - **Show play/stop buttons only when book is selected**
  - Display approximate playback time
  - Display conversion progress (0-100%)
- [ ] Implement Export Context:
  - `ExportJob`, `ExportArtifact` entities
  - Export to mp3 (concatenated audio)
  - Export to **randr format** (specification TBD by user):
    - Book metadata
    - Chapter list with timestamps
    - Audio assets + manifest (order, checksums, durations)
    - Synthesis profile snapshot
    - Resume/bookmark info (optional)
- [ ] Build Export UI:
  - Format selection (mp3 / randr)
  - Export progress indicator
  - Destination picker (save dialog)

### Deliverables
- In-app playback working
- Export to mp3 and randr formats
- Library view shows playback controls when selected
- Audio stitching with timestamped manifest

---

## Milestone 5: Quality, Hardening & Polish

**Goal**: Improve quality, performance, and user experience for v1 release.

### Tasks
- [ ] EPUB/PDF parsing improvements:
  - Better chapter detection heuristics
  - Improved text extraction for complex layouts
  - Handle edge cases (malformed files, large files)
- [ ] Performance optimization:
  - Optimize database queries
  - Reduce memory footprint for large books
  - Optimize audio processing pipeline
- [ ] Storage management:
  - Display storage usage in Settings
  - Implement cache cleanup (delete temporary segment files after stitching)
  - Allow user to delete generated audio for books
- [ ] Accessibility:
  - VoiceOver support for all UI elements
  - Keyboard navigation
  - High contrast mode support
- [ ] UI polish:
  - Animations and transitions
  - Empty states (no books, no providers configured)
  - Loading states
  - Error states with helpful messages
- [ ] Diagnostics and logging:
  - Implement "Export diagnostic bundle" feature (sanitized logs)
  - Improve error messages and troubleshooting guidance
- [ ] Privacy and security:
  - Clear privacy messaging (text sent to provider, local storage)
  - Secure handling of API keys
  - Audit for data leaks
- [ ] Testing:
  - Unit tests for domain services
  - Integration tests for synthesis pipeline
  - UI tests for critical flows
  - Manual testing with various book formats
- [ ] Documentation:
  - User guide (in-app help)
  - Provider setup guides
  - Troubleshooting FAQ

### Deliverables
- Stable, polished v1 release
- Comprehensive testing coverage
- User documentation
- Diagnostic and troubleshooting tools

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

## Future Enhancements (Post-v2)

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
