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

