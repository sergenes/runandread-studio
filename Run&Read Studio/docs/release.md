# Release Process

Step-by-step reminder for publishing a new version to the Mac App Store.

---

## 1. Build & Archive in Xcode

1. Set the version and build number in Xcode target settings.
2. Select **Any Mac (Apple Silicon, Rosetta)** as the destination.
3. **Product → Archive**.
4. In the Organizer window, click **Distribute App → App Store Connect → Upload**.

## 2. Submit for Review

1. Go to [App Store Connect](https://appstoreconnect.apple.com).
2. Select the new build under the app's TestFlight or App Store tab.
3. Fill in "What's New" release notes.
4. Submit for review.

## 3. Tag the Release

After a successful upload and submitting to review, tag the `main` branch to mark the release:

```bash
git tag "x.y.z(build)"
git push origin "x.y.z(build)"
```

**Example** — version 1.0, build 3:

```bash
git tag "1.0(3)"
git push origin "1.0(3)"
```

Tags are visible at: `https://github.com/sergenes/runandread-studio/tags`

---

## Version Numbering Convention

- **Version** (`x.y.z`): semantic version visible to users in the App Store.
- **Build** (`n`): monotonically increasing integer set in Xcode, shown in parentheses in the tag.
- Example: `1.2.0(7)` = version 1.2.0, build 7.
