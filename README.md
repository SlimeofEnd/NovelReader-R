# NovelReader-R

A clean-room, offline-first, cross-platform novel, ebook, and read-aloud reader built with **Flutter / Dart** for **Android, iOS, Windows, Linux, and Web**.

> **Clean-Room Notice:** `NovelReader-R` is an original implementation written entirely from scratch based solely on **publicly documented product specifications** (such as `https://arcreaders.app/`, public Google Play and Apple App Store listings, and release notes `v1.0.33`–`v1.2.23`). No proprietary binaries were downloaded, decompiled, or disassembled, and no third-party code, trademarks, ads, telemetry, or copyrighted assets are reused.

---

## Key Features Implemented

- **Unified Library & Organization:** Editorial `Continue reading` serif/italic header, top utility circles (`Lamp`, `Search`, `Notifications` with update badge), scope switcher + category pills with dot & count, hero `PICKING UP WHERE YOU LEFT OFF` card, `YOUR SHELF` toolbar (`Pick for me`, `Arrange`, `Multi-select`, `Find series`), **`Grid | List | Compact`** switcher, cloth-bound fallback covers (with monogram mini thumbnails), series stacking (`2 VOL`), soft-remove Reading History with restore, and expanded-pill floating dock + circular `+` FAB + circular-cover mini-player.
- **Discover Sources Directory:** `Top picks` section with count badge, search across sources, colored emblem source cards with globe domains, `CUSTOM` tags, star toggles, and `Edit` mode to add/remove custom sources (persisted in backups).
- **Offline-First Importers:**
  - Pure-Dart **EPUB** importer (ZIP + `container.xml` + OPF metadata + NCX TOC + XHTML sanitization + automatic Arabic/Hebrew RTL detection).
  - **TXT** importer (heading-based chapter splitter + fallback chunking).
  - Pluggable **Web Novel URL Importer** (`SourceAdapter` registry with Royal Road, Generic HTML, and offline `demo://` feed), plus update merging that never resets your position on completed novels.
  - Persistent local storage with **no automatic cache eviction**.
- **Distraction-Free Reader:**
  - **8 Paper Themes:** `Light`, `Sage`, `Sepia`, `Dark`, `True Black (AMOLED)`, `E-ink`, `System`, and `Custom` colors + 6 accent swatches.
  - **Typography & Layout:** 4 font styles, `12–36 pt` size, line height, horizontal & vertical margins, drop cap, italic dialogue, RTL directionality, clock/minutes-left status strip.
  - **4 Reading Modes:** `Scroll`, `Pages`, `Paper Curl`, and wide-screen `Dual Page`, preserving paragraph position when switching modes, plus auto-turn pacing and **Speed Read (RSVP)** word-by-word dialog.
  - In-book search, chapter list (groups of 100, reverse order), draggable progress scrubber, and chapter notes.
- **Audio / Read-Aloud & Ambience:**
  - Cover-tinted Listening player with live word-by-word & paragraph highlighting, `0.75×–2.0×` speed slider, `0–1500 ms` paragraph pause control, voice picker (language/gender filters), **per-character voice mapping by alias** + "Same voice for everyone" toggle.
  - Sleep timer (up to 12 hours, pausing automatically when paused; or `1–5` chapters).
  - Ambient soundscape mixer (`Rain`, `Fireplace`, `Soft Piano` + audio ducking toggle).
- **Annotations, Dictionary, Translation & Spoiler-Free Recap:**
  - 4-color highlights (`Amber`, `Mint`, `Sky`, `Rose`) + notes, named bookmarks, per-book Markdown Notebook export.
  - Offline starter dictionary with recursive tap-a-word lookup + Vocabulary flashcards & multiple-choice quiz mini-game.
  - Per-novel **Term Replacement** engine applied to both display and TTS, with `.txt` (`word=replacement`) import/export.
  - Pluggable **BYOK Translation** (OpenAI-compatible, Gemini, DeepSeek, Groq, plus offline demo), **Polish** mode, **Bilingual** stacked view, translated title/synopsis toggle, and **manual-only glossary** with locking and multi-select delete.
  - Strictly spoiler-free **Story so far** recap, Welcome Back card, People & Places tracker, and Q&A grounded exclusively at `<= currentChapterIndex`.
- **Stats, Gamification & Data Safety:**
  - Daily goal, streaks, period summary sentences (`Week`, `Month`, `Year`, `All`), daily minutes bar chart, **9 Ranks × 9 Levels**, **55 Achievement Badges**, and **Year in Reading** summary card. Hidden categories are excluded from stats.
  - Single-file **JSON Backup & Restore** (`Merge` and scope-safe `Replace` — a books-only backup never clears web novels, and API keys are excluded from backups).
- **Adapter Hub:** Clean interfaces for future native/codec and self-hosted extensions (`PDF/MOBI/DOCX`, `CBZ/CBR/CBT` comics, `M4B/MP3` audiobooks, `OPDS/Calibre/Komga/Kavita` with HTTPS-for-remote validation, `Project Gutenberg`, and `KOReader`/cloud sync).

---

## Documentation & Process Records

- [docs/SPEC.md](docs/SPEC.md) — Clean-room functional specification
- [docs/FEATURE_PARITY.md](docs/FEATURE_PARITY.md) — 60-item parity matrix with verification status
- [docs/RECREATION_LOG.md](docs/RECREATION_LOG.md) — Chronological log of research, implementation, verification, and visual QA fixes
- [SKILL.md](SKILL.md) — Repository architecture, clean-room rules, and feature workflow

---

## Getting Started

```bash
# Fetch dependencies
flutter pub get

# Run static analysis & automated tests
flutter analyze --no-fatal-infos
flutter test

# Build for Web (verified) or Android / iOS / Windows / Linux
flutter build web --release
flutter build apk --debug
```

## Downloads & Installers (GitHub Actions)

Prebuilt installers are compiled automatically via [.github/workflows/build-installers.yml](.github/workflows/build-installers.yml) on every `v*` tag push (or manual `workflow_dispatch`) and published to [GitHub Releases](https://github.com/SlimeofEnd/NovelReader-R/releases):

| Platform | Artifacts | Notes |
| --- | --- | --- |
| **Android** | `android-universal.apk`, `android-arm64-v8a.apk`, `armeabi-v7a`, `x86_64`, `android.aab` | Debug-signed by default unless `ANDROID_KEYSTORE_*` secrets are configured |
| **Windows (x64)** | `windows-x64-setup.exe`, `windows-x64-portable.zip` | Inno Setup installer (per-user by default, no admin required) |
| **Linux (x86_64)** | `linux-x86_64.AppImage`, `linux-amd64.deb`, `linux-x64.tar.gz` | Packaged via `packaging/linux/build-appimage.sh` and `build-deb.sh` |
| **iOS** | `ios-unsigned.ipa` | Unsigned release bundle for sideloading (AltStore / SideStore / Sideloadly / TrollStore) |
| **Web** | `web.zip` | Static Flutter Web release bundle |

Every release also includes `SHA256SUMS.txt`.

### Project Layout

```text
.github/workflows/
  build-installers.yml        # Multi-platform CI/CD & GitHub Release pipeline
packaging/
  assets/generate_icons.py    # Original clean-room icon generator
  linux/build-deb.sh          # Debian .deb packager
  linux/build-appimage.sh     # AppImage packager
  windows/installer.iss       # Inno Setup 6 Windows installer script
lib/
  main.dart                   # Entry point & dynamic Material 3 theme wiring
  models/                     # Novel, annotations, settings, stats, backup models
  services/                   # Pure-Dart parsers, importer, TTS, translation, recap, backup, gamification
  state/app_controller.dart   # Central ChangeNotifier state orchestration
  theme/app_theme.dart        # 8 paper themes & accent swatches
  ui/
    home_shell.dart           # Customizable floating dock, + FAB, & circular-cover mini-player
    screens/                  # Library, Discover, Detail, Reader, Listening, Notebook/Vocab, Stats, Achievements, Settings
    widgets/                  # BookCover renderer & shared ImportSheet
test/
  services_test.dart          # 18 unit tests covering services & documented edge cases
  widget_test.dart            # Integration test traversing core UI flows
```

---

## Verification Summary

- **Automated tests:** `19/19` passing (unit tests for EPUB/TXT/URL import, update merge safety, term replacement, dictionary, glossary/polish, spoiler-free horizon guarantee, character voice resolution, sleep timer, books-only backup safety, 9×9 ranks, 55 badges, hidden categories, `12pt` font minimum, OPDS security, plus end-to-end widget test at `412×915`).
- **Web build:** `flutter build web --release` (including WASM dry-run) succeeded.
- **Android build:** `flutter build apk --debug` succeeded (`build/app/outputs/flutter-apk/app-debug.apk`).
- **Visual QA:** Verified desktop (`1280×712`) and mobile (`412×880`) layouts in headless Chrome via Flutter Web with zero console errors.
- **CI Installers:** Built on GitHub Actions across `ubuntu-latest`, `windows-latest`, and `macos-latest` (Android APKs/AAB, Windows Setup `.exe`/portable `.zip`, Linux `AppImage`/`.deb`/`.tar.gz`, iOS unsigned `.ipa`, Web `.zip`).