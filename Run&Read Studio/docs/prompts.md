# Run&Read Studio — Development Prompts

This file contains the actual prompts used to drive AI-assisted development of Run&Read Studio using Claude. Each prompt was sent to Claude Code at the start of a milestone or feature, paired with the relevant spec and milestone plan documents.

These prompts are shared as a reference for developers interested in adopting a structured AI-assisted workflow for SwiftUI app development.

**How to read this:**
- Each section corresponds to a milestone or feature
- The prompt references the spec/milestone docs to give the AI full context
- Follow-up prompts are shown inline where the spec was updated mid-milestone
- See the corresponding `milestone_N_summary.md` files for what was actually built

---

## Milestone 0

Use existing XCode project as a base and implement all tasks from Milestone 0. If you don't know something or need clarification ask me questions!


## Milestone 1


You are an expert SwiftUI developer building a macOS audiobook creation app using MVVM + Combine.

Implement **all tasks** defined in **Milestone 1** (if anything is unclear or missing, stop and ask me specific clarifying questions before proceeding — do not guess or improvise critical parts).

Follow these guidelines strictly throughout:

- **UI philosophy**: Approach every screen and component as a minimalist Apple designer would — clean, spacious, focused on content, with generous whitespace, subtle hierarchy, and high legibility. Prioritize native macOS/macOS-feeling controls over custom heavy designs.
- **Color usage**: Stick exclusively to the existing semantic colors already defined in the app: Primary, Secondary, Accent, Surface (and any system variants like .primary.opacity(0.8) when needed). Do not introduce new custom colors unless I explicitly approve.
- **Component strategy**: Before building full views, create and extract reusable common UI components first (in a Components folder or similar). Examples include:
    - Standard action buttons (e.g. primary filled, secondary outlined, destructive)
    - Card-style list items (e.g. BookCard, ChapterCard with consistent padding, corner radius, shadow)
    - Progress indicators, labels, toggles, or loaders as needed
      Reuse these components everywhere possible to ensure consistency and reduce duplication.
- **Icons**: Use only standard SF Symbols where appropriate (e.g. play.circle, book, gearshape). Apply .symbolVariant(.fill) or .symbolRenderingMode(.hierarchical) thoughtfully for visual polish. Avoid third-party icons unless specified.

After completing **all** Milestone 1 implementation (code, views, logic, tests if applicable), create a new file called `milestone_1_summary.md` in the project root


## Milestone 2


You are an expert SwiftUI developer building a macOS audiobook creation app using MVVM + Combine.

Implement **all tasks** defined in **Milestone 2** (if anything is unclear or missing, stop and ask me specific clarifying questions before proceeding — do not guess or improvise critical parts).

Follow these guidelines strictly throughout:

- **UI philosophy**: Approach every screen and component as a minimalist Apple designer would — clean, spacious, focused on content, with generous whitespace, subtle hierarchy, and high legibility. Prioritize native macOS/macOS-feeling controls over custom heavy designs.
- **Color usage**: Stick exclusively to the existing semantic colors already defined in the app: Primary, Secondary, Accent, Surface (and any system variants like .primary.opacity(0.8) when needed). Do not introduce new custom colors unless I explicitly approve.
- **Component strategy**: Before building full views, create and extract reusable common UI components, but first check if there already available components(in a Components folder or similar). Examples include:
    - Standard action buttons (e.g. primary filled, secondary outlined, destructive)
    - Card-style list items (e.g. BookCard, ChapterCard with consistent padding, corner radius, shadow)
    - Progress indicators, labels, toggles, or loaders as needed
      Reuse these components everywhere possible to ensure consistency and reduce duplication.
- **Icons**: Use only standard SF Symbols where appropriate (e.g. play.circle, book, gearshape). Apply .symbolVariant(.fill) or .symbolRenderingMode(.hierarchical) thoughtfully for visual polish. Avoid third-party icons unless specified.

After completing **all** Milestone 2 implementation (code, views, logic, tests if applicable), create a new file called `milestone_2_summary.md` in the project root

--

a follow-up to Milestone 2. 

1. **Update the overall spec and milestones**  
   Starting from **Milestone 2** (and any later ones as needed), incorporate **local/offline TTS** using Apple's built-in `AVSpeechSynthesizer` (from AVFoundation) as a core feature.
    - Make it the **free default TTS provider** — available immediately, fully offline (no API keys or internet required), using system voices (enhanced/neural where possible).
    - Think forward, as in the future we will add additonal local/ope-source llm, but not in v1. - just keep in mind.
    - Position paid cloud providers (OpenAI TTS, ElevenLabs, etc.) as **premium/alternative options** that users can configure with their own API keys.
    - Include basic support for: voice selection (from available system voices), rate/pitch/volume adjustments, and saving generated audio to files (using `write(_:toBufferCallback:)` or reliable fallback if needed on macOS).
    - Update any relevant non-goals, architecture notes, or provider abstraction layers to reflect this dual approach (local default + configurable cloud).

2. **Review and update Milestone 2 specifically**
    - Go through the existing Milestone 2 tasks one by one.
    - Add, modify, or expand tasks as necessary to deliver functional **local TTS generation** at this stage (including text import → chapter splitting → offline synthesis → audio file output → basic playback/preview).
    - Ensure resumable generation, cost/time estimation (free for local), progress tracking, and error handling work with the local provider.
    - If any parts of Milestone 2 need re-prioritization or splitting due to this addition, propose clear changes.

After completing the spec/milestone updates:

- Output the **revised full spec summary** (key changes only) and the **updated Milestone 2** (full list of tasks, with additions/changes clearly marked, e.g., using **bold** for new/updated items).
- Create a new file called `milestone_2_updated.md` (or append/update in docs/) with the revised Milestone 2 details.
- If anything is unclear (e.g., specific voices to prioritize, file format preferences for local output like .m4a/.caf, handling long texts/chapters, macOS-specific quirks with AVSpeechSynthesizer buffer writing), stop and ask me targeted questions before proceeding.

Follow the same UI guidelines as Milestone 2: minimalist Apple-style design, reuse components (buttons, cards, etc.), SF Symbols, semantic colors only.

Once ready, confirm the updates and ask if I want to proceed with implementing the revised Milestone 2 step-by-step.

## Milestone 3

You are an expert SwiftUI developer building a macOS audiobook creation app using MVVM + Combine.

**Before starting any coding:**
1. Create a new branch called `milestone_3` based on the current `main` branch.

**Implementation rules — follow strictly:**
- Implement **all** tasks listed in **Milestone 3**.  
  If anything is unclear, ambiguous, missing, or potentially conflicting, **stop immediately** and ask me specific clarifying questions. Do **not** guess, assume, or improvise on critical logic, architecture, file structure, naming, or behavior.

**UI philosophy**
- Design every screen and component as a minimalist Apple designer would: clean, spacious, content-focused, with generous whitespace, subtle visual hierarchy, and excellent legibility.
- Prefer native macOS controls and patterns (e.g. standard buttons, DisclosureGroup, Table, Inspector-style sidebars) over heavy custom designs.
- Ensure there is always **only one clear, obvious way** for the user to perform each action — avoid multiple redundant paths or hidden gestures.

**Color usage**
- Use **only** the existing semantic colors already defined in the app: `Primary`, `Secondary`, `Accent`, `Surface` (and system modifiers like `.primary.opacity(0.8)`, `.secondary`, etc. when appropriate).
- **Do not** introduce new custom colors, Color assets, or hard-coded RGB/HSB values unless I explicitly approve it in advance.

**Component strategy**
- Before building full views, check the existing `Components` folder (or equivalent) for reusable pieces.
- Prioritize reuse of common UI components already available, for example:
    - Standard action buttons (primary filled, secondary outlined, destructive/danger)
    - Card-style list items (e.g. `BookCard`, `ChapterCard` with consistent padding, corner radius, subtle shadow)
    - Progress indicators, status labels, toggles, loaders, etc.
- If a suitable component does not exist, create a new small, reusable one first (with previews) before embedding the UI directly in a larger view. This ensures consistency and reduces duplication.

**Icons**
- Use **only** standard SF Symbols (e.g. `play.circle`, `book`, `gearshape`, `plus.circle`, etc.).
- Apply `.symbolVariant(.fill)`, `.symbolRenderingMode(.hierarchical)`, `.symbolRenderingMode(.palette)`, or `.symbolEffect(.pulse)` thoughtfully for polish — but only when it improves clarity or hierarchy.
- Do **not** use third-party icon sets unless I explicitly instruct you to.

**After completing the entire Milestone 3**
- Make sure **all** tasks are fully implemented (views, models, view models, business logic, Combine publishers/subscribers, error handling, accessibility labels where appropriate, etc.).
- If the milestone includes tests, implement them.
- Create a new file in the project root called `milestone_3_summary.md` similar to milestone summary 0,1,2.
- In that file, briefly list:
    - Completed features / views
    - Key decisions made
    - Any open questions or known limitations
    - mermaid schemas if helpful
- Commit everything, then create a well-described pull request from `milestone_3` → `main` (include the summary content or link to the md file in the PR description).

Begin only after confirming you understand the Milestone 3 tasks. 

---

## Milestone 4

You are an expert SwiftUI developer building a macOS audiobook creation app using MVVM + Swift Concurrency (async/await) + Observation.

**Implementation rules — follow strictly:**
- Implement **all** tasks listed in **Milestone 4**.  
  If anything is unclear, ambiguous, missing, or potentially conflicting, **stop immediately** and ask me specific clarifying questions. Do **not** guess, assume, or improvise on critical logic, architecture, file structure, naming, or behavior.

**UI philosophy**
- Design every screen and component as a minimalist Apple designer would: clean, spacious, content-focused, with generous whitespace, subtle visual hierarchy, and excellent legibility.
- Prefer native macOS controls and patterns (e.g. standard buttons, DisclosureGroup, Table, Inspector-style sidebars) over heavy custom designs.
- Ensure there is always **only one clear, obvious way** for the user to perform each action — avoid multiple redundant paths or hidden gestures.

**Color usage**
- Use **only** the existing semantic colors already defined in the app: `Primary`, `Secondary`, `Accent`, `Surface` (and system modifiers like `.primary.opacity(0.8)`, `.secondary`, etc. when appropriate).
- **Do not** introduce new custom colors, Color assets, or hard-coded RGB/HSB values unless I explicitly approve it in advance.

**Component strategy**
- Before building full views, check the existing `Components` folder (or equivalent) for reusable pieces.
- Prioritize reuse of common UI components already available, for example:
    - Standard action buttons (primary filled, secondary outlined, destructive/danger)
    - Card-style list items (e.g. `BookCard`, `ChapterCard` with consistent padding, corner radius, subtle shadow)
    - Progress indicators, status labels, toggles, loaders, etc.
- If a suitable component does not exist, create a new small, reusable one first (with previews) before embedding the UI directly in a larger view. This ensures consistency and reduces duplication.

**Icons**
- Use **only** standard SF Symbols (e.g. `play.circle`, `book`, `gearshape`, `plus.circle`, etc.).
- Apply `.symbolVariant(.fill)`, `.symbolRenderingMode(.hierarchical)`, `.symbolRenderingMode(.palette)`, or `.symbolEffect(.pulse)` thoughtfully for polish — but only when it improves clarity or hierarchy.
- Do **not** use third-party icon sets unless I explicitly instruct you to.

**After completing the entire Milestone 4**
- Make sure **all** tasks are fully implemented (views, models, view models, business logic, Combine publishers/subscribers, error handling, accessibility labels where appropriate, etc.).
- If the milestone includes tests, implement them.
- Create a new file in the project root called `milestone_4_summary.md` similar to milestone summary 0,1,2,3.
- In that file, briefly list:
    - Completed features / views
    - Key decisions made
    - Any open questions or known limitations
    - mermaid schemas if helpful

Begin only after confirming you understand the Milestone 4 tasks. 

---

## Milestone 5

obey the rules from @rules.txt

**Implementation rules — follow strictly:**
- Implement **all** tasks listed in **Milestone 5**.  
  If anything is unclear, ambiguous, missing, or potentially conflicting, **stop immediately** and ask me specific clarifying questions. Do **not** guess, assume, or improvise on critical logic, architecture, file structure, naming, or behavior.

**After completing the entire Milestone 5**
- Make sure **all** tasks are fully implemented (views, models, view models, business logic, error handling, accessibility labels where appropriate, etc.).
- If the milestone includes tests, implement them.
- Create a new file in the project root called `milestone_5_summary.md` similar to milestone summary 0,1,2,3,4.
- In that file, briefly list:
    - Completed features / views
    - Key decisions made
    - Any open questions or known limitations
    - mermaid schemas if helpful

Begin only after confirming you understand the Milestone 5 tasks. 

--

Task 5.1

## Feat: 5.1

Obey the rules from @rules.txt and implement the following:
Add an option of the import/ import text from clipboard.
When the user clicks existing import, show two options 1. From File (existing); 2. From Clipboard (new)
When the user selects 2. From Clipboard, take text from the clipboard and open an Import Book dialog to let the user input title/author.

- Create a new file in the project root called `feat_5_1_summary.md` similar to milestone summary 5.
- In that file, briefly list:
    - Completed features / views
    - Key decisions made
    - Any open questions or known limitations
    - mermaid schemas if helpful

Begin only after confirming you understand the tasks.
