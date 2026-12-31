# NovelReader-R — Recreation Process Log

This document records the chronological clean-room recreation process: public research, architectural decisions, implementation phases, verification checks, visual QA fixes, and comparisons against the documented ArcReader behavior.

---

## Clean-Room Methodology

1. **Public specification only:** Features and UX patterns were catalogued strictly from `https://arcreaders.app/` (and its public guides, `/download`, `/support`, `/press`, `/licenses`, `/privacy`, `/terms`), Google Play (`com.notasimplestudio.arcreaders`), and Apple App Store (`id6762717697`) release notes (`v1.0.33`–`v1.2.23`).
2. **No binary reverse engineering:** No APK, Windows installer, AppImage, or `.deb` packages were downloaded, decompiled, or disassembled.
3. **Original implementation:** All architecture, Dart/Flutter source code, design tokens, icons, original sample fiction, and tests were authored from scratch.
4. **Iterative verify-and-compare:** Every feature area was verified with automated unit/widget tests and live headless browser screenshots against the documented specification, including specific edge cases from release notes and community reviews.

---

## Phase 0 — Public Reconnaissance & Environment Setup (2026-12-30)

- Inspected repository `/home/antigravity/SlimeofEnd/NovelReader-R`: initial commit `c539e0e` with `# NovelReader-R` in `README.md`.
- Gathered public documentation from:
  - `https://arcreaders.app/` (home, `#library`, `#listen`, `#reader`, `#pricing`, `#faq`, `#download`)
  - Public guides & blog posts (`how-to-read-web-novels-offline`, `web-novel-to-audiobook`, `best-mtl-novel-reader`, `cbz-cbr-comic-reader`, `m4b-audiobook-player`, `opds-calibre-reader-app`, `translate-web-novels-free`, `web-novel-recap`, `epub-reader-with-tts`, etc.)
  - Legal/support pages (`/terms`, `/privacy`, `/dmca`, `/licenses`, `/press`, `/support`)
  - Google Play Store listing & user reviews (highlighting 100 MB eviction fix, manual glossary multi-select bloat complaint, `12pt` minimum font size, reading lamp toggle)
  - Apple App Store listing (`v1.0.33`–`v1.2.23` version history)
- Discovered key public UI/feature details later reflected in our original design:
  - 5 paper themes on site (`Sage`, `Sepia`, `Light`, `Dark`, `AMOLED`) + `E-ink` mode in app
  - Character aliases sharing one private Character note
  - `Polish` mode alongside translation + glossary `lock`/`ignore`
  - `Welcome Back` ("Previously on...") spoiler-safe card
  - Audio ducking under narration
  - `Week | Month | Year | All` stats period filter + `9 ranks × 9 levels` + `55 badges`
- Verified VM toolchains: `Flutter 3.50.0` / `Dart 3.14.0`, Android SDK 34–36, `google-chrome`, `Node 22`, `Rust 1.100`, `Python 3.12`. (GTK3 dev headers not preinstalled, so native Linux binary wasn't compiled in this VM.)
- User confirmed: **Flutter/Dart**, **Phased Core MVP + adapter specs**, **NovelReader-R original branding**, **automated tests + Flutter Web Chrome verification (+ Android APK check)**.

---

## Phase 1 — Specification & Documentation Scaffolding (2026-12-30)

- Created [SPEC.md](SPEC.md), [FEATURE_PARITY.md](FEATURE_PARITY.md) (60 rows), [RECREATION_LOG.md](RECREATION_LOG.md), and [SKILL.md](../SKILL.md).

---

## Phase 2 — Multi-Platform Flutter Scaffold & Dependencies (2026-12-30)

- Ran `flutter create . --project-name novel_reader_r --org com.slimeofend --platforms=android,ios,linux,windows,web`.
- Added cross-platform pure-Dart-friendly dependencies: `archive 4.8.3`, `xml 7.4.0`, `http 1.7.0`, `shared_preferences 2.5.6`, `file_picker 13.6.3`, `intl 0.20.3`.
- Inspected `file_picker 13.6.3` API (`FilePicker.pickFile` static methods + `xFile.readAsBytes()`) before writing UI code.

---

## Phase 3 — Domain Models, Services & State Layer (2026-12-30)

- Authored 5 model modules (`lib/models/`): `novel.dart`, `annotations.dart`, `settings.dart`, `stats.dart`, `backup.dart`.
- Authored 11 pure-Dart services (`lib/services/`): `storage_service.dart`, `epub_parser.dart`, `txt_parser.dart`, `web_novel_importer.dart`, `term_replacer.dart`, `dictionary_service.dart`, `translation_service.dart`, `recap_service.dart`, `tts_engine.dart`, `backup_service.dart`, `gamification_service.dart`, `extension_adapters.dart`, and `sample_data.dart`.
- Wired central `AppController` (`lib/state/app_controller.dart`) and 8-preset `ReaderThemePalette` (`lib/theme/app_theme.dart`).

---

## Phase 4 — UI Implementation (2026-12-30)

- Built `BookCover` (cloth-bound cover + spine crease + series stack silhouette), `HomeShell` (floating customizable 4–6 tab bar + Resume/Listening pill), and 7 screens: `LibraryScreen`, `NovelDetailScreen`, `ReaderScreen`, `ListeningScreen`, `NotebookVocabScreen`, `StatsScreen`, and `SettingsScreen`.

---

## Phase 5 — Automated Verification, Build & Visual QA Fixes (2026-12-31)

- First `flutter analyze` caught 3 `num` → `int` `.clamp(...)` typing errors (in `listening_screen.dart` and `reader_screen.dart`) plus minor lints (`prefer_initializing_formals`, `use_build_context_synchronously`, `onReorderItem`); fixed immediately.
- First `flutter test`: **18/18 unit tests passed**. Widget test caught a real `1.0 px` overflow on compact `72×104` `BookCover` tiles and a `RichText` finder mismatch on drop-cap paragraphs; fixed both.
- Second `flutter test`: **19/19 passed**.
- First `flutter build web --release`: succeeded in `55.3s` (including WASM dry-run).
- Live headless browser QA across all 6 views (`http://localhost:8090`, zero console errors) caught 6 visual polish issues:
  1. `ChoiceChip` selected text contrast too low in `Sepia` theme → added `secondaryContainer`, `onSecondaryContainer`, `secondaryLabelStyle`, and `checkmarkColor` in `app_theme.dart`.
  2. Tight right padding on `BookCover` (`"Orbital Almanac"` touched inner hairline frame) → widened inner horizontal padding.
  3. Semi-transparent Reader top/bottom overlay bars and floating tab bar showed faint text bleed-through → switched backgrounds to solid `palette.surface`.
  4. Mini-player bar kept FAB right margin on non-Library tabs → switched to `right: activeTab == AppTabId.library ? 88 : 20`.
  5. Floating mini-player overlapped the 3rd saved word row on `Flashcards` → increased bottom scroll padding across `NotebookVocabScreen`, `StatsScreen`, and `SettingsScreen` from `110/120` to `156`.
  6. Italic closing quotation mark protruded slightly past `InkWell` hover tint on paragraph → added inner `Padding(horizontal: 6, vertical: 2)` and subtle `hoverColor` inside `InkWell` (`reader_screen.dart`).
- **Second-pass browser re-QA (`http://localhost:8090`, 0 console errors):** confirmed items 1–5 fixed cleanly (`BookCover` wrapping & margins, opaque Reader overlay bars, `Sepia` chip contrast, symmetric mini-player & bottom scroll clearance on `Flashcards`, opaque floating bottom pill bar on `Stats`/`Settings`).
- **Android debug build:** `flutter build apk --debug` succeeded cleanly (`build/app/outputs/flutter-apk/app-debug.apk`).
- **Final automated checks:** `flutter analyze --no-fatal-infos` (0 errors) and `flutter test` (`19/19` passing).
