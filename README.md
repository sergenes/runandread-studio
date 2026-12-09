# Run&Read Studio

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Platform: macOS](https://img.shields.io/badge/platform-macOS-lightgrey.svg)](https://developer.apple.com/macos/)
[![Swift: 5.9+](https://img.shields.io/badge/Swift-5.9+-F05138.svg)](https://swift.org)
[![Mac App Store](https://img.shields.io/itunes/v/6759672375?label=Mac%20App%20Store&logo=apple)](https://apps.apple.com/app/run-read-studio/id6759672375)

**Related Projects:** [iOS Version](https://github.com/answersolutionsapps/runandread-ios) | [Android Version](https://github.com/answersolutionsapps/runandread-android) | [Audiobook Pipeline](https://github.com/sergenes/runandread-audiobook)

Run&Read Studio is a professional macOS application designed for generating high-quality audiobooks from digital documents. It provides a comprehensive workflow for converting EPUB, PDF, and TXT files into audiobooks using both local and cloud-based Text-to-Speech (TTS) engines.

## Status: Alpha

Run&Read Studio is currently in **alpha**. It may include bugs, incomplete features, and breaking changes, but it is under active development.

The app passes the complete **happy flow** and does what it is intended to do: **generate audiobooks**.

## Download (macOS)

- Mac App Store: [Download Run And Read Studio](https://apps.apple.com/app/run-read-studio/id6759672375)
- TestFlight: [Join the beta](#) (coming soon)
- What's new: [Changelog](CHANGELOG.md)

<div align="center">
  <img src="./assets/screenshot.png" width="600" alt="Run&Read Studio Screenshot Placeholder">
  <p><em>[Screenshot: Main Library and Synthesis Interface]</em></p>
</div>

## Mobile Companion Apps

Run&Read Studio exports audiobooks in the custom `.randr` format, optimized for the Run&Read mobile players. Download the player for your device:

**App Store**: [Run & Read for iOS/iPadOS](https://apps.apple.com/us/app/run-read-listen-on-the-go/id6741396289)  
**Google Play**: [Run & Read for Android](https://play.google.com/store/apps/details?id=com.answersolutions.runandread)

**Scan QR codes to download**

<div align="center">
  <img src="./assets/apple_runandread_qr_code.png" width="150" alt="App Store QR code">&nbsp;&nbsp;&nbsp;
  <img src="./assets/google_runandread_qr_code.png" width="150" alt="Google Play QR code">
</div>

---

## Why Run&Read Studio?

We believe that great literature and valuable information should be accessible to everyone. Run&Read Studio was created to make high-quality audiobook generation available to more people at home, especially those who may not know how to run Python scripts or complex command-line pipelines. By providing a professional, easy-to-use macOS interface, we're bringing the power of advanced Text-to-Speech technology to your personal library, allowing you to listen to your digital content while you're on the go, whether you're exercising, commuting, or simply relaxing.

## Key Features

- **Document Import**: Support for EPUB, PDF, and plain text files.
- **Local & Cloud TTS**:
  - **Apple TTS**: Built-in, free, and offline-capable using system voices.
  - **Cloud Providers**: Integration with OpenAI, ElevenLabs and Deepgram for premium voice quality.

- **Workflow Management**:
  - **Starting Point Selection**: Choose exactly where to begin conversion (skip front matter).
  - **Sampling**: Generate short audio previews to verify voice and settings.
  - **Estimation**: Accurate time and cost estimates before starting full generation.
  - **Resumable Processing**: Pause and resume generation at any time without losing progress.
- **Built-in Player**: Listen to the whole finished book in the app, with bookmarks and page navigation.
- **Export Options**: Export to M4A or MP3, or to the optimized `.randr` archive for mobile playback, as one file or split into parts.

---

### Examples (ElevenLabs TTS)

Experience the high-quality synthesis of O. Henry's "The Ransom of Red Chief," generated using the ElevenLabs model.

  [Download Audio Part 5](./assets/The_Ransom_of_Red_Chief_part5.mp3)

  [Download Audio Part 8](./assets/The_Ransom_of_Red_Chief_part8.mp3)

Download the complete `.randr` packed book for mobile playback:  
  [The Ransom of Red Chief.randr](./assets/The_Ransom_of_Red_Chief.randr)

---

## Development Process

Run&Read Studio is built using modern macOS development practices, focusing on a clean, maintainable architecture.

### Architecture
The project follows **Domain-Driven Design (DDD)** principles and a **"Functional Core, Imperative Shell"** approach. It is implemented using SwiftUI with an MVVM pattern and utilizes Swift Concurrency (`async/await`) for long-running synthesis tasks.

For a detailed technical overview, see the [Architecture Specification](./Run&Read%20Studio/docs/spec.md).

### Roadmap & Milestones
The development is structured into clear milestones, from foundational architecture to advanced export features.
- **Milestone 0**: Foundations, Domain Model, and Persistence Setup. ✅
- **Milestone 1**: Document Ingestion (EPUB/PDF/TXT) and Library Management. ✅
- **Milestone 2**: TTS Integration (Apple Local, OpenAI, ElevenLabs) and Sampling. ✅
- **Milestone 3**: Synthesis Pipeline, Progress Tracking, and Resumption. ✅
- **Milestone 4**: Integrated Audio Player and Export (MP3/RANDR). ✅
- **Milestone 5**: Polish, Quality Hardening, and Storage Management. ✅ (high-priority items complete)
- **Milestone 6**: Support for local open-source TTS models (MLX, Kokoro-82M, etc.). Planned.

Detailed progress can be tracked in the [Milestones Document](./Run&Read%20Studio/docs/milestones.md) and individual [Summary Reports](./Run&Read%20Studio/docs/).

## Requirements

- **macOS**: 15.6 or later.
- **Xcode**: 26.2 or later (to build from source).
- **Swift**: 5 language mode.

## Installation & Build

1. Clone the repository:
   ```bash
   git clone https://github.com/sergenes/runandread-studio.git
   ```
2. Open `Run&Read Studio/Run&Read Studio.xcodeproj` in Xcode.
3. Ensure you have a valid development team selected for code signing.
4. Build and run the `Run&Read Studio` scheme.

## API Keys Setup

To use cloud-based TTS providers, you'll need to obtain API keys from the respective services. Keys are entered in the app's Settings and stored securely in the macOS Keychain.

### OpenAI

1. Go to [platform.openai.com](https://platform.openai.com/) and sign in or create an account.
2. Navigate to **API Keys** in the left sidebar (or go to [platform.openai.com/api-keys](https://platform.openai.com/api-keys)).
3. Click **Create new secret key**, give it a name, and copy the key.
4. Make sure your account has a positive credit balance under **Billing**.

### ElevenLabs

1. Go to [elevenlabs.io](https://elevenlabs.io/) and sign in or create an account.
2. Click your profile icon in the bottom-left corner and select **Profile + API key**.
3. Copy your API key from the **API Key** section.
4. Free accounts include a monthly character quota; paid plans offer higher limits and premium voices.

### Deepgram

1. Go to [console.deepgram.com](https://console.deepgram.com/) and sign in or create an account.
2. In the left sidebar, navigate to **API Keys**.
3. Click **Create a New API Key**, set a name and permissions, then copy the generated key.
4. New accounts receive free credits to get started.

---

## Privacy & Security

Run&Read Studio is designed with privacy in mind. Local synthesis using Apple TTS remains entirely on your device. For cloud providers (OpenAI, ElevenLabs, Deepgram), only the text segments required for synthesis are transmitted. API keys are stored securely in the macOS Keychain.

## Legal & Copyright Notice

Run&Read Studio is committed to respecting intellectual property rights. Please use this application only for your personally purchased digital content or for works that are in the public domain. For preloaded books from Project Gutenberg and other sources, we adhere strictly to their guidelines and terms of use.

## Disclaimer

Run&Read Studio is alpha software. Use it at your own risk. If you run into bugs or issues, please report them so we can improve the app.

Thank you for choosing Run&Read. We hope our app enriches your daily routine by making reading more accessible and enjoyable!

## Contributing

Contributions are welcome. Before submitting a pull request, please review:
- [Architecture Specification](./Run&Read%20Studio/docs/spec.md): system design, domain model, and architectural decisions
- [Documentation Index](./Run&Read%20Studio/docs/README.md): all project docs including milestone summaries and development process

## Contact

- **[Sergey N](https://www.linkedin.com/in/sergey-neskoromny/)**

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
