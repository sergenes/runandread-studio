# Milestone 4.1: Refactor Combine to Swift Concurrency (Async/Await)

**Milestone:** 4.1
**Status:** Planned (not yet executed)
**Created:** 2026-02-24

> This document describes a planned refactoring to migrate from Combine to Swift Concurrency (async/await + Observation). It was planned after Milestone 4 but has not been implemented yet. The app currently uses a mix of Combine (`ObservableObject`/`@Published`) and Swift Concurrency.

## Overview

Refactor the app to prefer Swift Concurrency (async/await + Tasks + AsyncSequence) and the Observation framework over Combine.

Rationale: As of late 2025 / early 2026, Apple guidance (including Xcode AI assistant prompts) shifted toward preferring Swift Concurrency over Combine for most app-level use cases.

## Non-negotiables

1) **Feature parity:** all existing features must work exactly as they work now (same UX, same persistence behavior, same edge-case behavior).
2) **No silent behavior changes:** if the refactor reveals bugs, discrepancies, or meaningful improvements, the agent must:
   - ask for confirmation first (describe the issue + proposed change),
   - and only then fix/improve it if confirmed.
3) **Remove Combine from app logic:** eliminate `import Combine`, `ObservableObject` + `@Published`, `AnyCancellable`, and Combine pipelines used for UI state/progress where Swift Concurrency + Observation is a better fit.

## Primary refactor targets (current Combine usage)

- `Run&Read Studio/UI/ViewModels/LibraryViewModel.swift`
- `Run&Read Studio/UI/ViewModels/ImportViewModel.swift`
- `Run&Read Studio/UI/ViewModels/GenerationProgressViewModel.swift`
- `Run&Read Studio/UI/ViewModels/PagePlaybackViewModel.swift`
- `Run&Read Studio/UI/ViewModels/PlayerViewModel.swift`
- `Run&Read Studio/UI/ViewModels/SampleGenerationViewModel.swift`
- `Run&Read Studio/UI/ViewModels/ExportViewModel.swift`
- `Run&Read Studio/UI/ViewModels/ProviderSettingsViewModel.swift`
- `Run&Read Studio/UI/Components/AudioPlayerView.swift` (sample audio player helper class)
- `Run&Read Studio/Domain/Services/AudioPlayerService.swift`
- `Run&Read Studio/Domain/Services/GenerationPipeline.swift`
- `Run&Read Studio/Domain/Services/ProviderManager.swift`

## Proposed architecture direction

### UI state + bindings

- Prefer `@Observable` (Observation framework) for view models and long-lived services that currently use `ObservableObject`.
- Views replace `@StateObject`/`@ObservedObject` with `@State` + `@Bindable` (or equivalent Observation-friendly patterns).
- Keep all UI-facing mutation on `@MainActor`.

### Progress + events

- Replace Combine progress publishers/subscriptions with one of:
  - `AsyncStream<GenerationEvent>` (pipeline emits events; UI consumes in a `Task`), or
  - `@Observable` state shared between pipeline + view model, where updates happen on `@MainActor`.
- Prefer explicit event types for anything that used to rely on multiple `@Published` properties changing in lockstep.

### Cancellation / pause / resume

- Prefer structured concurrency cancellation (`Task.cancel()` + cooperative checks) over Combine cancellation.
- Keep pause/resume semantics exactly as-is; if mismatches appear, ask before changing behavior.

### Debouncing + reacting to input

- Replace Combine debouncing (`.debounce(...).sink`) with a `Task`-based debounce:
  - cancel the previous task when input changes,
  - `try await Task.sleep(...)`,
  - apply the update if not cancelled.

## Implementation steps

### 1) Inventory and removal plan
- Enumerate Combine usage patterns (debounce, sinks, published state, objectWillChange calls).
- Decide per file whether to migrate to:
  - `@Observable` (preferred), or
  - plain `@MainActor` classes with explicit callbacks/streams (where appropriate).

### 2) Introduce Observation-based models
- Migrate view models and services off `ObservableObject`/`@Published`.
- Replace `objectWillChange.send()` and `AnyCancellable` storage.
- Ensure all mutable UI state is still updated on the main actor.

### 3) Replace pipeline observation
- Refactor `GenerationPipeline` and `GenerationProgressViewModel` interaction:
  - adopt `AsyncStream`/events or shared observable state,
  - preserve progress/ETA/throughput UI behavior and timing.

### 4) Update views to new binding model
- Replace `@StateObject` / `@ObservedObject` usage and verify:
  - view lifecycle behaviors (onAppear/onDisappear),
  - no regressions in sheets, selection, and navigation.

### 5) Remove Combine from build
- Delete remaining `import Combine` lines.
- Ensure project builds with no Combine dependency in app code paths.

### 6) Verification checklist (must pass)
- Library: load, select, search, sort order persistence, delete book behavior.
- Import: TXT/EPUB/PDF flows (as currently implemented).
- Provider Settings: local provider vs cloud provider behaviors, API key handling, validation.
- Sampling: generate sample, play sample, apply settings.
- Generation: start, pause, resume, cancel, ETA/throughput/progress updates.
- Playback: load, play/pause/seek/jump chapters, bookmarks, persistence across restarts.
- Export: mp3/m4a/randr exports, splitting into parts, progress UI.

## Confirmations needed (agent must ask before proceeding if encountered)

- Any user-visible behavior difference discovered (timing, ordering, UI refresh rate, progress reporting).
- Any concurrency bug/race found that existed previously (fix is likely desirable, but confirm first).
- Any opportunity to simplify architecture that changes public/internal APIs beyond what the refactor requires.

