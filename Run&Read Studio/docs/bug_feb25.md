# Bugfix: Cloud TTS Export Failure (Segment Format/Extension Mismatch)

**Status:** ✅ Fixed
**Date:** February 2026

## Problem
Exporting books generated with cloud TTS fails with:
`Export failed: Failed to export merged audio`

Local (Apple/system) TTS generated books export successfully.

## Root Cause
We were saving cloud-provider audio bytes to disk using a hard-coded job segment path that always ended with `.m4a` (`FileSystemManager.audioSegmentPath(for: jobId, segmentId)`), while cloud providers commonly return MP3 (and may return other formats like AAC/OPUS/FLAC).

This created a mismatch between:
- The filename/extension on disk (e.g. `segment-....m4a`)
- The actual encoded audio bytes (e.g. MP3)

During export, `AudioStitchingService` loads segment files with `AVURLAsset`. When the container/extension does not match the actual bytes, AVFoundation can fail to parse the audio track, leaving the composition empty or unreadable and causing `AudioStitchingError.exportFailed` ("Failed to export merged audio").

## Changes
- Provider-aware segment filenames:
  - Cloud segments are now written with an extension that matches the provider output:
    - OpenAI: uses `settings["response_format"]` (default `mp3`)
    - Other cloud providers: default `mp3`
  - Local Apple TTS continues to use `m4a`.
  - Implementation: `Run&Read Studio/Domain/Services/GenerationPipeline.swift`

- Stop guessing segment paths during stitching:
  - `AudioStitchingService` now locates segment files using the stored `segment.audioAssetPath` filename:
    - Prefer temp job dir (`jobAudioFilePath(for:filename:)`)
    - Fallback to persisted book audio dir (`audioSegmentPath(bookId:filename:)`)
  - Implementation: `Run&Read Studio/Domain/Services/AudioStitchingService.swift`

- More accurate per-page audio status paths:
  - `PageAudioStatusService` now resolves paths using the stored filename with the same job-first, book-fallback logic.
  - Implementation: `Run&Read Studio/Domain/Services/PageAudioStatusService.swift`

- Backwards-compatible robustness for older builds:
  - Added lightweight header sniffing + MIME hint when creating `AVURLAsset`.
  - This helps AVFoundation parse older "misnamed" files (e.g. MP3 bytes saved as `.m4a`) during stitching/export.
  - Implementation: `Run&Read Studio/Domain/Services/AudioStitchingService.swift`

- File system helpers:
  - Added `jobAudioFilePath(for:filename:)` and `audioSegmentPath(for:segmentId:fileExtension:)` helpers.
  - Kept `audioSegmentPath(for:segmentId)` as a backwards-compatible default (`.m4a`).
  - Implementation: `Run&Read Studio/Infrastructure/Persistence/FileSystemManager.swift`

## Testing
- Not run in this environment: `xcodebuild` could not resolve Swift package dependencies due to network restrictions (GitHub host not reachable).
- Recommended manual verification:
  1. Generate a book with Apple TTS, export as audio and as RANDR.
  2. Generate a book with OpenAI TTS (response_format `mp3`), export as audio and as RANDR.
  3. (Optional) Set OpenAI `response_format` to `aac` and confirm export still stitches/exports.

## Notes / Follow-ups
- If we want to fully support OPUS/FLAC exports from OpenAI end-to-end, we should confirm `AVFoundation` can read each format on target macOS versions and adjust `sniffMimeType` mappings if needed.
