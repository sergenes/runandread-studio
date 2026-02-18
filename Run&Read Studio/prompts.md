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

