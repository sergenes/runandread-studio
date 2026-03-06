# Milestone 3: Testing Scenarios & Acceptance Criteria

**Status:** ✅ All acceptance criteria verified
**Milestone:** M3 — Full Generation (Resumable Synthesis)

## Test Scenario: First-Time Generation (Happy Path)

### Objective
Verify that a user can successfully generate a complete audiobook from start to finish without interruption.

### Prerequisites
- Book imported and visible in Library
- TTS settings configured (either Apple TTS or cloud provider)
- Estimates displayed in BookDetailView

### Test Steps

1. **Start Generation**
   - Navigate to BookDetailView for imported book
   - Verify "Generate Audiobook" button is visible and enabled
   - Click "Generate Audiobook" button

2. **Monitor Progress Modal**
   - Verify GenerationProgressView appears as full-screen modal
   - Verify header shows: "Generating Audiobook" and book title
   - Verify progress bar displays correctly (0% initially)
   - Verify segment count shows "0 / N" initially
   - Verify stats section appears with time estimate

3. **Watch Real-Time Updates**
   - Wait for first segment to complete
   - Verify progress bar updates (increases from 0%)
   - Verify segment count updates (e.g., "1 / 120")
   - Verify status text shows "Processing segment X of Y"
   - Verify segment list updates with green checkmarks for completed segments
   - Verify blue spinner shows on currently synthesizing segment
   - Verify throughput stat appears after first segment (e.g., "450 chars/sec")
   - Verify remaining time updates dynamically

4. **Wait for Completion**
   - Allow generation to complete fully
   - Verify progress reaches 100%
   - Verify all segments show green checkmarks
   - Verify status text changes to "Completed"
   - Verify "Done" button appears

5. **Exit Modal**
   - Click "Done" button
   - Verify modal dismisses cleanly
   - Verify returned to BookDetailView

### Acceptance Criteria

✅ **AC1**: Generate button triggers full-screen modal
✅ **AC2**: Progress bar updates in real-time (smooth animation)
✅ **AC3**: Segment count increments correctly (1/N, 2/N, ..., N/N)
✅ **AC4**: Status text reflects current segment being processed
✅ **AC5**: Throughput calculation appears and updates (chars/sec)
✅ **AC6**: Remaining time estimate appears and decreases
✅ **AC7**: Segment list shows color-coded status for each segment
✅ **AC8**: Green checkmarks appear for completed segments
✅ **AC9**: Blue spinner shows for currently synthesizing segment
✅ **AC10**: Job reaches 100% completion without errors
✅ **AC11**: "Completed" status displayed at finish
✅ **AC12**: Modal dismisses cleanly on "Done" click

### Expected Duration
- **Small book** (~10 chapters, ~50K chars): 5-15 minutes with Apple TTS
- **Medium book** (~30 chapters, ~200K chars): 20-60 minutes with Apple TTS
- **Large book** (~50 chapters, ~500K chars): 1-3 hours with Apple TTS

### Performance Expectations
- **Apple TTS**: ~1-2x real-time (2 hour audiobook takes 2-4 hours to generate)
- **OpenAI**: ~5-15 minutes for 100K characters (with concurrency)
- **Memory usage**: Should remain stable (<500 MB throughout)
- **UI responsiveness**: App should remain responsive during generation

### Data Verification
After completion, verify:
- Job JSON file exists in `Books/<book-id>/jobs/job-<uuid>.json`
- All segment audio files exist in temp directory
- Job status field equals `"completed"`
- Segment count matches audio file count

---

## Quick Validation Checklist (5 Minutes)

For rapid verification during development:

1. ✅ Import small book (10 chapters)
2. ✅ Configure Apple TTS (default)
3. ✅ Click "Generate Audiobook"
4. ✅ Verify progress modal appears
5. ✅ Watch first 3-5 segments complete with green checkmarks
6. ✅ Verify progress bar and stats update correctly
7. ✅ (Optional) Wait for full completion or pause for later

If first 5 segments complete successfully with proper UI updates → **Core functionality verified**

---

## Notes

- **Pause/Resume testing**: Can be added in future test runs
- **Error handling testing**: Requires network manipulation
- **Concurrency testing**: Requires multiple provider configurations
- **Large book testing**: Time-intensive, run periodically

This happy path test covers the essential success case and validates all major UI components and generation logic.
