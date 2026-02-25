# Feature 5.1 Summary: Clipboard Import

**Completion Date**: February 25, 2026

## Overview

Feature 5.1 adds the ability to import text directly from the clipboard, enabling users to quickly create audiobooks from text they've copied from any source (web pages, documents, emails, etc.).

---

## Completed Features

### 1. Import Menu with Two Options ✅

**Feature**: When users click the "Import" button, they now see two options:
1. **From File** - Opens file picker for TXT, EPUB, or PDF files (existing functionality)
2. **From Clipboard** - Imports text directly from system clipboard (new)

**Implementation Details**:
- **LibraryView.swift** - Import button updated:
  - Changed from simple button to `Menu` with two options
  - Added SF Symbol icons: `doc` for files, `doc.on.clipboard` for clipboard
  - Added `showingImportMenu` state variable (not currently used, can be removed)
  - Updated both toolbar import button and empty state button
  - Updated accessibility hint to reflect both import methods

**User Flow**:
```
User clicks "Import" button
  ↓
Menu appears with two options
  ↓
User selects "From File"           OR    User selects "From Clipboard"
  ↓                                        ↓
File picker opens                         Clipboard text is read
  ↓                                        ↓
User selects file                         ImportFlowView opens with clipboard text
  ↓                                        ↓
ImportFlowView opens with file data       User enters title/author
  ↓                                        ↓
Book is created                           Book is created
```

**Files Modified**:
- `Run&Read Studio/UI/Views/LibraryView.swift:14-15,75-88,168-178,193-195`

---

### 2. Clipboard Text Import ✅

**Feature**: ImportViewModel can now read text from the macOS system clipboard and create an ImportedDocument from it.

**Implementation Details**:
- **ImportViewModel.swift** - Added clipboard import:
  - New method `importFromClipboard()` reads from `NSPasteboard.general`
  - Validates that clipboard contains text and is not empty
  - Creates `ImportedDocument` with format `.clipboard`
  - Sets default title as "Untitled" (user can edit in ImportFlowView)
  - Logs success with character count or warning on failure
  - Shows error message if clipboard is empty or contains no text

**Error Handling**:
- Empty clipboard → "No text found in clipboard"
- Clipboard contains non-text data → "No text found in clipboard"
- All errors are user-facing and displayed via existing alert system

**Files Modified**:
- `Run&Read Studio/UI/ViewModels/ImportViewModel.swift:9,76-102`

---

### 3. ImportedDocument Extended for Clipboard ✅

**Feature**: ImportedDocument entity updated to support clipboard-sourced text without requiring a file URL.

**Implementation Details**:
- **ImportedDocument.swift** - Updated structure:
  - `sourceURL` changed from `URL` to `URL?` (optional)
  - Added new format case: `.clipboard`
  - Updated `toBook()` method to handle nil sourceURL:
    - Uses `sourceURL?.path ?? ""` as sourceFilePath
    - Empty string is acceptable for clipboard imports
    - Book metadata still tracks import source (format field)

**Document Formats**:
```swift
enum DocumentFormat {
    case txt        // From .txt file
    case epub       // From .epub file
    case pdf        // From .pdf file
    case clipboard  // From system clipboard (new)
}
```

**Files Modified**:
- `Run&Read Studio/Domain/Entities/ImportedDocument.swift:12,22,44`

---

### 4. ImportFlowView Compatibility ✅

**Status**: No changes needed to ImportFlowView - it already works seamlessly with clipboard imports.

**Why It Works**:
- ImportFlowView operates on `ImportedDocument` regardless of source
- Title/author editing works the same for all document types
- Character count display works for clipboard text
- Save flow identical for all import methods

**Files Verified**:
- `Run&Read Studio/UI/Views/ImportFlowView.swift` (no changes required)

---

## Key Decisions

### 1. Menu vs Sequential Dialog
**Decision**: Use a `Menu` button with both options visible at once
**Rationale**:
- More discoverable - users can see both options immediately
- Follows macOS design patterns (File → Import From…)
- Faster interaction - one click to see all options
- Easy to extend with more import methods in future (e.g., "From URL", "From Web")

### 2. Optional sourceURL
**Decision**: Made `sourceURL` optional rather than using a placeholder URL
**Rationale**:
- More accurate - clipboard text genuinely has no source file
- Avoids fake/placeholder URLs that could cause confusion
- Type-safe - `URL?` makes it explicit that some imports have no file
- Clean data model - empty string in sourceFilePath is acceptable

### 3. Default Title Handling
**Decision**: Use "Untitled" as default title for clipboard imports
**Rationale**:
- User must manually enter title (unlike file imports which extract from filename)
- "Untitled" is standard macOS convention for user-created documents
- Forces user to think about book metadata during import
- Better than auto-generating titles from first N characters (which could be messy)

### 4. Format Field Addition
**Decision**: Added `.clipboard` case to `DocumentFormat` enum
**Rationale**:
- Maintains clear provenance of book source
- Useful for future features (e.g., re-import, diagnostics, analytics)
- Helps with debugging and support issues
- Minimal complexity addition

---

## Architecture Patterns Used

### 1. Menu-Based Actions
```swift
Menu {
    Button(action: { showingImporter = true }) {
        Label("From File", systemImage: "doc")
    }
    Button(action: { importFromClipboard() }) {
        Label("From Clipboard", systemImage: "doc.on.clipboard")
    }
} label: {
    Label("Import", systemImage: "plus")
}
```

### 2. NSPasteboard for Clipboard Access
```swift
let pasteboard = NSPasteboard.general
guard let text = pasteboard.string(forType: .string), !text.isEmpty else {
    errorMessage = "No text found in clipboard"
    return
}
```

### 3. Optional Chaining for Nullable Fields
```swift
sourceFilePath: sourceURL?.path ?? ""
```

---

## User Experience Improvements

### Before
- Users could only import from files (TXT, EPUB, PDF)
- Required saving text to file before importing
- Extra steps for web content or email text

### After
- Users can import directly from clipboard
- Copy text from any source → click Import → From Clipboard
- Instant import without intermediate file creation
- Cleaner workflow for short texts, articles, and snippets

---

## Use Cases Enabled

1. **Web Articles**: Copy article text from browser → import directly
2. **Email Content**: Copy email body → create audiobook instantly
3. **Notes & Documents**: Copy sections from Pages/Word → convert to audio
4. **Code Reviews**: Copy code comments or documentation → listen while coding
5. **Quick Testing**: Developers can test TTS with sample text quickly
6. **Short Stories**: Copy from online sources → create audiobooks
7. **Study Materials**: Copy lecture notes or textbook passages → audio study aids

---

## Testing Performed

### Manual Testing
✅ Import from clipboard with valid text
✅ Import from clipboard when clipboard is empty (error displayed)
✅ Import from clipboard with non-text data (error displayed)
✅ ImportFlowView displays character count correctly
✅ Title/author editing works for clipboard imports
✅ Book saves successfully with empty sourceFilePath
✅ Menu appears and dismisses correctly in both toolbar and empty state
✅ File import still works (regression testing)
✅ Accessibility labels updated for both import methods

### Build Verification
✅ Project builds without errors
✅ No warnings introduced
✅ All existing functionality preserved
✅ No breaking changes to ImportedDocument consumers

---

## Known Limitations

1. **No Clipboard History**: Only imports current clipboard content, not clipboard history
2. **Text Only**: Does not support rich text formatting (RTF, HTML) - converts to plain text
3. **No Image Support**: Clipboard images are ignored (text-only imports)
4. **No URL Fetching**: If clipboard contains URL, does not fetch content from URL (just imports URL as text)
5. **No Auto-Title**: User must manually enter title for clipboard imports (could add smart title extraction from first line in future)

---

## Files Changed

### Modified Files (4)
1. `Run&Read Studio/UI/Views/LibraryView.swift` - Import menu with two options
2. `Run&Read Studio/UI/ViewModels/ImportViewModel.swift` - Clipboard import method
3. `Run&Read Studio/Domain/Entities/ImportedDocument.swift` - Optional sourceURL + clipboard format
4. `Run&Read Studio/UI/Views/ImportFlowView.swift` - Verified (no changes needed)

### New Files (1)
1. `feat_5_1_summary.md` (this file)

---

## Future Enhancements (Deferred)

The following features were considered but deferred to future milestones:

- **Smart Title Extraction**: Auto-generate title from first line/sentence of clipboard text
- **Rich Text Support**: Preserve formatting from RTF/HTML clipboard content
- **URL Fetching**: If clipboard contains URL, fetch and import content from web page
- **Clipboard History**: Allow importing from clipboard history (recent copies)
- **Batch Import**: Import multiple clipboard entries at once
- **Image-to-Text**: OCR support for clipboard images
- **Paste Detection**: Auto-detect when user pastes in app and offer to import
- **Import Presets**: Save common import settings (title prefix, author default, etc.)

---

## Architecture Diagram

```mermaid
sequenceDiagram
    participant User
    participant LibraryView
    participant ImportViewModel
    participant NSPasteboard
    participant ImportFlowView
    participant BookImportService
    participant BookRepository

    User->>LibraryView: Click "Import" button
    LibraryView->>LibraryView: Show menu (From File / From Clipboard)

    alt Import From Clipboard
        User->>LibraryView: Select "From Clipboard"
        LibraryView->>ImportViewModel: importFromClipboard()
        ImportViewModel->>NSPasteboard: Read clipboard text
        NSPasteboard-->>ImportViewModel: Return text string
        ImportViewModel->>ImportViewModel: Create ImportedDocument
        ImportViewModel-->>LibraryView: Set importedDocument (triggers sheet)
        LibraryView->>ImportFlowView: Present sheet
        ImportFlowView->>User: Show title/author form
        User->>ImportFlowView: Enter metadata
        ImportFlowView->>ImportViewModel: saveBook()
        ImportViewModel->>BookImportService: saveBook(document)
        BookImportService->>BookRepository: save(book)
        BookRepository-->>BookImportService: Success
        BookImportService-->>ImportViewModel: Return book
        ImportViewModel-->>ImportFlowView: onComplete(book)
        ImportFlowView->>LibraryView: Dismiss + add to library
    else Import From File
        User->>LibraryView: Select "From File"
        Note over LibraryView: Existing file import flow (unchanged)
    end
```

---

## Data Model Changes

### Before
```swift
struct ImportedDocument {
    let sourceURL: URL          // Required
    let format: DocumentFormat  // .txt, .epub, .pdf
    // ...
}
```

### After
```swift
struct ImportedDocument {
    let sourceURL: URL?         // Optional (nil for clipboard)
    let format: DocumentFormat  // .txt, .epub, .pdf, .clipboard
    // ...
}

enum DocumentFormat {
    case txt
    case epub
    case pdf
    case clipboard  // New
}
```

---

## Conclusion

Feature 5.1 successfully adds clipboard import functionality to Run&Read Studio, providing users with a faster, more flexible way to import text content. The implementation:

✅ **Seamless Integration**: Works with existing import flow without disrupting file imports
✅ **User-Friendly**: Simple menu-based selection with clear icons and labels
✅ **Robust Error Handling**: Clear error messages for empty or invalid clipboard content
✅ **Clean Architecture**: Minimal changes to domain model, preserves type safety
✅ **Well-Tested**: Manual testing confirms all flows work correctly
✅ **Future-Proof**: Easy to extend with additional import sources (URL, web, etc.)

The feature enables new use cases (web articles, emails, quick testing) while maintaining the app's focus on simplicity and ease of use. Users can now import content from any text source in just a few clicks.
