# Changelog

Notable changes to Run&Read Studio, newest first.
Versions are written as `version (build)`, matching the git tags.

## 1.2 (6) - 2026-12-09

### Fixed
- Export works again on macOS 15.
The Export button used a system dialog that had to write a placeholder file before the export could start, and on macOS 15 that write failed with "FileExportOperation.Error error 0".
A save dialog now asks for the folder name and location, and the export creates the folder.
- Exporting into a folder that already exists keeps the files in it and replaces only the exported audiobook files.
Before, the folder and everything in it was deleted.
- A finished book plays in the built-in player without being exported first.
The player builds the full-book audio from the generated segments when it is missing or out of date, and shows progress while it does.
Before, Play failed with "Audio manifest not found" until a successful export.

## 1.1 (5) - 2026-11-30

### Generation
- Generated audio is stored with the book instead of the temporary folder, where it could be lost while the job still showed as done.
Audio from older builds is still found, and done segments whose file is gone go back to pending.
- Continue and Resume reuse the existing job.
They used to create a new one, which discarded progress and billed cloud usage again.
- Pause and cancel are no longer overwritten back to running.
At launch, an interrupted job is shown as paused, and books with a stale job can be deleted.
- Apple voices no longer cut long passages short, and a stalled synthesis is stopped by a watchdog.
- Segments with no letters or digits are skipped instead of failing the job.
- Sentence splitting keeps the terminal punctuation.
- Cloud requests are retried on timeouts, rate limits and server errors, and stop at once on authentication errors.
The provider's own error text is shown.
- The Mac stays awake during generation and export.

### Export and playback
- Stitched files are reused only when they match the current job, and a missing segment fails the export instead of leaving a gap.
- Export can no longer hang.
- The player saves the playback position on stop and every few seconds.

### Providers
- ElevenLabs defaults to the `eleven_multilingual_v2` model.
- Deepgram always requests MP3, and the encoding, sample rate and bitrate pickers that produced unreadable files are removed.
- API keys are trimmed before saving.

### Voices
- Pick a language first, then a voice in that language.
- Apple voices show their real quality, novelty voices are hidden, and newly downloaded system voices appear without a relaunch.
- A hint explains how to download Enhanced and Premium voices, with a button that opens Accessibility settings.
- Voice, sliders and provider settings are remembered per provider, and the sample sheet opens with the book's own settings.

### Other
- EPUB books no longer lose chapters whose file name looks like front matter, such as `Section0001.xhtml`.
- About lists acknowledgements, including LAME under LGPL 2.1.
- SwiftLAME is vendored without unsafe build flags, so the project builds with Xcode 27.

## 1.0 (4) - 2026-02-28

### Added
- Deepgram as the fourth TTS provider.
- Page text can be edited before generation.
- Every voice sample is kept in the sample dialog, so voices can be compared side by side.
- Voice details are shown in the voice picker.

### Fixed
- The book status now updates when generation completes.
- The progress bar no longer freezes during export.

## 1.0 (3) - 2026-02-26

First App Store build.

### Added
- Import EPUB, PDF and TXT books, choose the starting page, and delete books.
- Generate audio with Apple voices on the device, or with OpenAI and ElevenLabs in the cloud.
- A system prompt for OpenAI voices, to guide tone and delivery.
- Voice samples, time and cost estimates, and resumable generation with progress per book and per page.
- Built-in player for page audio and the whole book.
- Export to M4A, MP3 and the `.randr` format for the Run&Read mobile apps, as one file or split into parts.
- Help and About screens.

### Fixed
- Export of books generated with cloud voices.
- Dialogs growing too tall on long lists.
