# Task 3.6: Delete Book Feature - Implementation Plan

**Milestone:** 3
**Status:** Planned
**Created:** 2026-02-20

## Overview

Add delete functionality to the library allowing users to permanently remove books including all related files (audio, pages, metadata, synthesis jobs, etc.) with a confirmation dialog requiring text input verification.

---

## Implementation Steps

### 1. Create Confirmation Dialog Component
**File:** `Run&Read Studio/UI/Components/DeleteConfirmationDialog.swift`

- SwiftUI sheet/alert component with custom text field
- User must type "delete" (case-insensitive) to enable delete button
- Shows book title and warning about permanent deletion
- Disable button until correct word is entered
- Clean, destructive action styling
- Props: book title, onConfirm callback, onCancel callback

### 2. Update BookCard Component
**File:** `Run&Read Studio/UI/Components/BookCard.swift`

- Add context menu with delete option (Apple standard approach)
- Appears on right-click on the book card
- Trigger delete confirmation dialog
- Pass book and delete callback to parent
- Use SF Symbol: `trash` with red/destructive styling

### 3. Implement LibraryViewModel.deleteBook()
**File:** `Run&Read Studio/UI/ViewModels/LibraryViewModel.swift`

- Accept Book parameter
- **Check if book has active generation job** (status: `.running` or `.synthesizing`)
- **Block deletion if generation is active** - show error message
- Call repository deletion methods
- Remove book from `books` array
- Clear `selectedBook` if it's the deleted book
- Handle errors and show error messages via `errorMessage` property
- Refresh UI after deletion
- Log deletion action

### 4. Extend BookRepository with Complete Deletion
**File:** `Run&Read Studio/Infrastructure/Persistence/BookRepository.swift`

Create method: `deleteAllResources(bookId:)` that:
- Deletes book directory (uses existing `deleteBookDirectory()` from FileSystemManager)
- This automatically removes:
  - All page text files (`pages/` subdirectory)
  - All audio segments (`audio/` subdirectory)
  - Merged audio files (`merged/` subdirectory)
  - Metadata file (`metadata.json`)
  - Status file (`status.json`)
  - TTS config file (`tts-config.json`)
- Add error handling for each deletion step
- Log all deletions for debugging

### 5. Clean Up Synthesis Jobs
**File:** `Run&Read Studio/Infrastructure/Persistence/SynthesisJobRepository.swift`

- Use existing `deleteAllJobs(for bookId:)` method (line 118-125)
- Removes all job JSON files in `jobs/` subdirectory
- Note: Already handles cleanup properly

### 6. Update LibraryView Integration
**File:** `Run&Read Studio/UI/Views/LibraryView.swift`

- Add state variable: `@State private var showingDeleteConfirmation = false`
- Add state variable: `@State private var bookToDelete: Book?`
- Wire up confirmation dialog sheet
- Pass delete action from BookCard through to dialog
- Handle successful deletion with visual feedback (toast/notification - optional)
- Dismiss dialog on cancel or completion

### 7. Add Delete to BookDetailView (Skipped)
**File:** `Run&Read Studio/UI/Views/BookDetailView.swift`

- **SKIPPED**: Delete will only be available from LibraryView for now
- Can be added in future iteration if needed

### 8. Testing & Edge Cases

Test scenarios:
- [ ] Delete book with no audio → Verify only metadata/pages deleted
- [ ] Delete book with partial audio generation → Verify all segments deleted
- [ ] Delete book with completed audio → Verify merged audio deleted
- [ ] **Delete book while generation is in progress → Should block with error message**
- [ ] Delete last remaining book in library → Show empty state
- [ ] Cancel deletion dialog → No changes made
- [ ] Type incorrect text in dialog → Button stays disabled
- [ ] Type "delete" case variations (DELETE, Delete, DeLeTe) → All should work
- [ ] Delete selected book → Selection should clear
- [ ] Delete non-selected book → Selection should remain unchanged
- [ ] Verify all files removed from disk using Finder
- [ ] Verify UI updates correctly (book disappears from list)
- [ ] Test error handling (e.g., file permission errors)
- [ ] Right-click on book card → Verify context menu appears with delete option

---

## Key Files to Create/Modify

### New Files
1. `Run&Read Studio/UI/Components/DeleteConfirmationDialog.swift`

### Modified Files
1. `Run&Read Studio/UI/Components/BookCard.swift` - Add context menu with delete option
2. `Run&Read Studio/UI/ViewModels/LibraryViewModel.swift` - Implement deleteBook() with active job check
3. `Run&Read Studio/UI/Views/LibraryView.swift` - Integrate dialog
4. `Run&Read Studio/Infrastructure/Persistence/BookRepository.swift` - Add deleteAllResources()

---

## Technical Considerations

### File System Cleanup
- Use `FileSystemManager.deleteBookDirectory(for:)` which should handle entire directory removal
- Ensure atomic operations where possible
- Log all file operations for debugging

### Synthesis Job Cleanup
- Use existing `SynthesisJobRepository.deleteAllJobs(for:)` method
- Removes `jobs/` subdirectory under book directory
- Handle temporary audio files in `/tmp/Run&Read Studio/jobs/{jobId}/` (if any)
- **Block deletion if generation is active** to prevent race conditions

### UI/UX Details
- **Context menu on right-click** (Apple standard)
- Confirmation text: "delete" (lowercase, case-insensitive match)
- Button style: `.destructive` for delete action
- Show book title in confirmation message
- Provide feedback after deletion (optional: brief toast)
- Smooth animation when book card disappears

### Error Handling
- Catch file system errors (permissions, disk full, etc.)
- Display user-friendly error messages via `LibraryViewModel.errorMessage`
- Log errors for debugging

### Safety Measures
- Require explicit text confirmation ("delete")
- Clear warning message about permanent deletion
- No undo functionality (consider adding to error message)
- **Block deletion entirely if generation is in progress** (not just warn)

---

## Questions & Decisions

**Resolved:**
1. ✅ **Delete button placement**: Context menu on right-click (Apple standard)
2. ✅ **Active generation handling**: Block deletion entirely until generation completes
3. ✅ **Delete from BookDetailView**: Skip this feature for now
4. ✅ **SynthesisJobRepository**: Already exists with `deleteAllJobs(for:)` method at line 118-125

Ready to proceed with implementation.

---

## Related Documentation

- FileSystemManager structure: `FileSystemManager.swift:18-141`
- BookRepository delete method: `BookRepository.swift:50-53`
- LibraryViewModel structure: `LibraryViewModel.swift:14-119`
- Book entity: `Book.swift:10-33`

---

## Implementation Summary

**Status:** ✅ COMPLETED on 2026-02-20

### What Was Implemented

1. ✅ **DeleteConfirmationDialog Component** (`Run&Read Studio/UI/Components/DeleteConfirmationDialog.swift`)
   - Custom confirmation dialog requiring user to type "delete"
   - Warning icon and clear messaging about permanent deletion
   - Disabled delete button until correct text is entered
   - Cancel and Delete buttons with proper keyboard shortcuts

2. ✅ **BookCard Context Menu** (`Run&Read Studio/UI/Components/BookCard.swift`)
   - Added right-click context menu with "Delete Book" option
   - Destructive styling with trash icon
   - Triggers delete confirmation flow via callback

3. ✅ **LibraryViewModel.deleteBook()** (`Run&Read Studio/UI/ViewModels/LibraryViewModel.swift`)
   - Async deletion method with active job check
   - Blocks deletion if generation is in progress
   - Removes book from array and clears selection if needed
   - Proper error handling and logging

4. ✅ **BookRepository.deleteAllResources()** (`Run&Read Studio/Infrastructure/Persistence/BookRepository.swift`)
   - Comprehensive deletion of all book resources
   - Deletes synthesis jobs first
   - Removes entire book directory (pages, audio, metadata)
   - Error handling with detailed logging

5. ✅ **MainView & LibraryView Integration**
   - Moved delete confirmation dialog to MainView overlay (appears above entire app)
   - State management via bindings from MainView to LibraryView
   - Proper modal presentation with dimmed background
   - Tap outside to dismiss functionality

### Key Design Decisions

- **Modal Placement:** Dialog appears at app level (MainView) rather than library level, ensuring it overlays the entire application
- **Presentation Style:** Used `.overlay` with ZStack instead of `.sheet` for better visual control and macOS native feel
- **Active Job Protection:** Deletion is completely blocked (not just warned) when audio generation is running
- **User Confirmation:** Requires typing "delete" to prevent accidental deletions
- **Context Menu:** Follows Apple HIG with right-click context menu on book cards

### Fixed Issues

1. Fixed DeleteConfirmationDialog not displaying properly (was showing empty rounded panel)
   - Changed from `.sheet` presentation to `.overlay` with custom ZStack
2. Fixed dialog appearing only above library instead of entire app
   - Moved overlay to MainView level with state passed via bindings

### Testing Notes

All core functionality working:
- ✅ Context menu appears on right-click
- ✅ Dialog displays centered with dimmed background
- ✅ Type verification works (delete button enables only when "delete" is typed)
- ✅ Deletion removes book and all resources
- ✅ Tap outside or Cancel dismisses dialog
- ✅ Loading indicator shows while books are loading

### Files Modified

1. `Run&Read Studio/UI/Components/DeleteConfirmationDialog.swift` (NEW)
2. `Run&Read Studio/UI/Components/BookCard.swift`
3. `Run&Read Studio/UI/ViewModels/LibraryViewModel.swift`
4. `Run&Read Studio/UI/Views/LibraryView.swift`
5. `Run&Read Studio/UI/Views/MainView.swift`
6. `Run&Read Studio/Infrastructure/Persistence/BookRepository.swift`
